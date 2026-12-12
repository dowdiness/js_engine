///|
fn[T] catch_engine_error(
  action : () -> T raise Error,
) -> Result[T, @js_engine.Diagnostic] raise Error {
  Ok(action()) catch {
    @js_engine.EngineError::ParseFailed(diagnostic)
    | @js_engine.EngineError::Thrown(_, diagnostic)
    | @js_engine.EngineError::Terminated(_, diagnostic)
    | @js_engine.EngineError::HostFailed(_, diagnostic)
    | @js_engine.EngineError::InvalidState(_, diagnostic)
    | @js_engine.EngineError::ConversionFailed(diagnostic)
    | @js_engine.EngineError::GlobalConflict(diagnostic) => Err(diagnostic)
    err => raise err
  }
}

///|
const DIRECT_RECURSION_SOURCE =
  #|function f(n){if(n===0)return 0;return 1+f(n-1);}
  #|f(256);

///|
const FINITE_RECURSION_SOURCE =
  #|function f(n){if(n===0)return 0;return 1+f(n-1);}
  #|globalThis.answer = f(256);

///|
const BOUNDED_GETTER_REENTRY_SOURCE =
  #|let n=256;
  #|let o={get x(){if(n===0)return 0;n=n-1;return 1+o.x;}};
  #|o.x;

///|
const PROTECTED_RECURSION_SOURCE =
  #|function f(n){if(n===0)return 0;return 1+f(n-1);}
  #|try{throw f(256);}catch(e){e;}

///|
fn policy(
  step_budget : Int64,
  stack_depth_limit : Int64,
  interruption : @js_engine.InterruptionHandle,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget, stack_depth_limit, interruption,
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
}

///|
fn expect_guardrail(
  result : Result[Unit, @js_engine.Diagnostic],
  kind : String,
  source_id : String,
) -> @js_engine.Diagnostic raise Error {
  match result {
    Ok(_) => fail("expected bounded evaluation to reject")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content=kind)
      inspect(diagnostic.operation, content="evaluate-script")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.source_name == Some(source_id))
      assert_true(
        diagnostic.retained_effects is @js_engine.RetainedEffects::MayRemain,
      )
      assert_true(diagnostic.integrity is @js_engine.EngineIntegrity::Unknown)
      diagnostic
    }
  }
}

///|
test "external consumer can call the bounded eval facade" {
  let interruption = @js_engine.InterruptionHandle()
  let policy = policy(256L, 1L, interruption)
  let engine = TestHost::new()
  assert_true(
    catch_engine_error(() => {
      engine.eval("1;", policy~, source_name="bounded.js")
    })
    is Ok(_),
  )
}

///|
test "bounded eval preserves parser source ranges" {
  let engine = TestHost::new()
  let result = catch_engine_error(() => {
    engine.eval(
      "let =",
      policy=policy(256L, 8L, @js_engine.InterruptionHandle()),
      source_name="bounded-parse.js",
    )
  })
  match result {
    Ok(_) => fail("expected bounded parse failure")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="parse-error")
      inspect(diagnostic.phase, content="parse")
      guard diagnostic.location is Some(location) else {
        fail("expected bounded parser source location")
      }
      let start = location.start
      json_inspect([start.line, start.column, start.offset], content=[1, 5, 4])
      guard location.end is Some(end) else {
        fail("expected bounded parser source range end")
      }
      json_inspect([end.line, end.column, end.offset], content=[1, 6, 5])
    }
  }
}

///|
test "bounded eval preserves a finite exact result below the depth limit" {
  let engine = TestHost::new()
  let interruption = @js_engine.InterruptionHandle()
  assert_true(
    catch_engine_error(() => {
      engine.eval(
        FINITE_RECURSION_SOURCE,
        policy=policy(100000L, 257L, interruption),
        source_name="finite.js",
      )
    })
    is Ok(_),
  )
  engine.eval("function readAnswer(){return globalThis.answer;}")
  json_inspect(engine.call_json("readAnswer", []), content=256)
}

///|
test "bounded eval reports direct depth exhaustion with source identity" {
  let engine = TestHost::new()
  let diagnostic = expect_guardrail(
    catch_engine_error(() => {
      engine.eval(
        DIRECT_RECURSION_SOURCE,
        policy=policy(100000L, 1L, @js_engine.InterruptionHandle()),
        source_name="direct.js",
      )
    }),
    "stack-depth-limit",
    "direct.js",
  )
  inspect(diagnostic.message, content="Maximum call stack size exceeded")
}

///|
test "bounded getter rejection leaves the child body unstarted" {
  let engine = TestHost::new()
  let diagnostic = expect_guardrail(
    catch_engine_error(() => {
      engine.eval(
        BOUNDED_GETTER_REENTRY_SOURCE,
        policy=policy(100000L, 1L, @js_engine.InterruptionHandle()),
        source_name="getter.js",
      )
    }),
    "stack-depth-limit",
    "getter.js",
  )
  inspect(diagnostic.message, content="Maximum call stack size exceeded")
  engine.eval("function readN(){return n;}")
  json_inspect(engine.call_json("readN", []), content=255)
}

///|
test "zero budget rejects before the first guest effect" {
  let engine = TestHost::new()
  engine.eval("let touched=0;function readTouched(){return touched;}")
  let diagnostic = expect_guardrail(
    catch_engine_error(() => {
      engine.eval(
        "touched=1;",
        policy=policy(0L, 10L, @js_engine.InterruptionHandle()),
        source_name="budget.js",
      )
    }),
    "execution-limit",
    "budget.js",
  )
  json_inspect(engine.call_json("readTouched", []), content=0)
  engine.eval("touched=2;")
  json_inspect(engine.call_json("readTouched", []), content=2)
  ignore(diagnostic)
}

///|
test "pre-requested interruption wins over budget and depth" {
  let engine = TestHost::new()
  engine.eval("let touched=0;function readTouched(){return touched;}")
  let interruption = @js_engine.InterruptionHandle()
  interruption.request()
  ignore(
    expect_guardrail(
      catch_engine_error(() => {
        engine.eval(
          "touched=1;",
          policy=policy(0L, 0L, interruption),
          source_name="interrupt.js",
        )
      }),
      "interrupted",
      "interrupt.js",
    ),
  )
  json_inspect(engine.call_json("readTouched", []), content=0)
}

///|
test "bounded rejection preserves pending jobs in its diagnostic" {
  let engine = TestHost::new()
  engine.eval("queueMicrotask(() => {});")
  let diagnostic = expect_guardrail(
    catch_engine_error(() => {
      engine.eval(
        "globalThis.touched=1;",
        policy=policy(0L, 10L, @js_engine.InterruptionHandle()),
        source_name="pending.js",
      )
    }),
    "execution-limit",
    "pending.js",
  )
  assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::Present)
}

///|
test "guest lookalike remains a JavaScript exception while caught depth succeeds" {
  let engine = TestHost::new()
  match
    catch_engine_error(() => {
      engine.eval(
        "throw new RangeError(\"Maximum call stack size exceeded\");",
        policy=policy(1000L, 10L, @js_engine.InterruptionHandle()),
        source_name="lookalike.js",
      )
    }) {
    Ok(_) => fail("guest RangeError must remain a JavaScript exception")
    Err(lookalike) => {
      inspect(lookalike.kind, content="javascript-exception")
      assert_true(lookalike.source_name == Some("lookalike.js"))
      assert_true(lookalike.message.length() > 0)
    }
  }
  assert_true(
    catch_engine_error(() => {
      engine.eval(
        PROTECTED_RECURSION_SOURCE,
        policy=policy(100000L, 1L, @js_engine.InterruptionHandle()),
        source_name="caught.js",
      )
    })
    is Ok(_),
  )
}

///|
test "invalid policy values fail before source execution" {
  let handle = @js_engine.InterruptionHandle()
  match @js_engine.ExecutionPolicy::new(-1L, 1L, handle) {
    Ok(_) => fail("negative step budget must be rejected")
    Err(error) => {
      inspect(error.parameter_code(), content="step-budget")
      assert_true(error.message().length() > 0)
    }
  }
  match @js_engine.ExecutionPolicy::new(2147483648L, 1L, handle) {
    Ok(_) => fail("oversized step budget must be rejected")
    Err(error) => {
      inspect(error.parameter_code(), content="step-budget")
      assert_true(error.message().length() > 0)
    }
  }
  match @js_engine.ExecutionPolicy::new(1L, -1L, handle) {
    Ok(_) => fail("negative stack depth must be rejected")
    Err(error) => {
      inspect(error.parameter_code(), content="stack-depth")
      assert_true(error.message().length() > 0)
    }
  }
  match @js_engine.ExecutionPolicy::new(1L, 2147483648L, handle) {
    Ok(_) => fail("oversized stack depth must be rejected")
    Err(error) => {
      inspect(error.parameter_code(), content="stack-depth")
      assert_true(error.message().length() > 0)
    }
  }
}
