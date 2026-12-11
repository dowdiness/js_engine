///|
using @js_engine {type HostedSession, type HostedError, type CallbackContext}

///|
fn hosted_policy(
  step_budget : Int64,
  stack_depth_limit : Int64,
) -> @runtime.ExecutionPolicy raise {
  let interruption = @runtime.InterruptionHandle()
  match
    @runtime.ExecutionPolicy::new(step_budget, stack_depth_limit, interruption) {
    Ok(policy) => policy
    Err(error) => fail(error.message())
  }
}

///|
test "hosted terminal remains terminal after host catches it" {
  let interruption = @runtime.InterruptionHandle()
  let policy = match @runtime.ExecutionPolicy::new(64L, 32L, interruption) {
    Ok(policy) => policy
    Err(error) => fail(error.message())
  }
  let probe = HostedSession(policy)
  probe.define_function("stop", (call, args) => {
    interruption.request()
    let _ = call.record_effect() catch { _ => () }
    args[0]
  })
  let result = try {
    ignore(probe.eval("stop(1)"))
    None
  } catch {
    error => Some(error)
  }
  match result {
    Some(HostedError::Terminated(_)) => ()
    Some(_) => fail("expected Terminated")
    None => fail("interruption was swallowed")
  }
  assert_eq(probe.state(), @js_engine.SessionState::Faulted)
  assert_eq(probe.effect_count(), 0)
}

///|
test "hosted nested JavaScript shares finite execution budget" {
  let probe = HostedSession(hosted_policy(16L, 64L))
  probe.define_function("invoke", (call, args) => call.call(args[0], []))
  let result = try {
    ignore(probe.eval("invoke(function f() { return f(); })"))
    None
  } catch {
    error => Some(error)
  }
  match result {
    Some(HostedError::Terminated(_)) => ()
    Some(_) => fail("expected nested terminal")
    None => fail("nested recursive execution returned")
  }
  assert_eq(probe.state(), @js_engine.SessionState::Faulted)
}

///|
test "ancestor host call is rejected before nested getter" {
  let probe = HostedSession(hosted_policy(256L, 64L))
  let saved : Ref[CallbackContext?] = Ref(None)
  probe.define_function("inner", (_call, args) => {
    match saved.val {
      Some(parent) => parent.get(args[0], "x")
      None => fail("missing ancestor token")
    }
  })
  probe.define_function("outer", (call, args) => {
    saved.val = Some(call)
    call.call(args[0], [])
  })
  let result = try {
    ignore(
      probe.eval(
        "outer(() => inner({ get x() { throw new Error('getter ran') } }))",
      ),
    )
    None
  } catch {
    error => Some(error)
  }
  match result {
    Some(HostedError::HostFailed(_)) => ()
    Some(_) => fail("expected HostFailed")
    None => fail("ancestor token unexpectedly authorized getter")
  }
  assert_eq(probe.effect_count(), 0)
  assert_eq(probe.state(), @js_engine.SessionState::Faulted)
}

///|
test "body guest throw remains primary over checkpoint guest throw" {
  let probe = HostedSession(hosted_policy(256L, 64L))
  let result = try {
    ignore(
      probe.eval(
        "queueMicrotask(() => { throw { kind: 'job' } }); throw { kind: 'body' }",
      ),
    )
    None
  } catch {
    error => Some(error)
  }
  match result {
    Some(
      HostedError::ThrownWithSecondary(
        primary~,
        secondary~,
        primary_diagnostic~,
        secondary_diagnostic~,
      ),
    ) => {
      assert_eq(primary_diagnostic.phase, @js_engine.Phase::Body)
      assert_eq(secondary_diagnostic.phase, @js_engine.Phase::Checkpoint)
      assert_eq(primary.get("kind").as_string(), "body")
      assert_eq(secondary.get("kind").as_string(), "job")
    }
    Some(_) => fail("expected dual guest throw")
    None => fail("guest throw unexpectedly returned")
  }
  assert_eq(probe.state(), @js_engine.SessionState::Available)
}

///|
test "host callback authority restores and expires" {
  let probe = HostedSession(hosted_policy(256L, 64L))
  let saved : Ref[CallbackContext?] = Ref(None)
  probe.define_function("inner", (call, args) => {
    saved.val = Some(call)
    call.record_effect()
    args[0]
  })
  probe.define_function("outer", (call, args) => {
    let result = call.call(args[0], [])
    call.record_effect()
    result
  })
  let value = probe.eval("outer(() => inner(7))")
  assert_eq(value.as_number(), 7.0)
  assert_eq(probe.effect_count(), 2)
  let expired = try {
    ignore(saved.val.unwrap().get(value, "x"))
    None
  } catch {
    error => Some(error)
  }
  match expired {
    Some(HostedError::ExpiredCallback) => ()
    Some(_) => fail("expected expired callback authority")
    None => fail("callback authority survived callback return")
  }
  probe.define_function("busy", (_call, args) => {
    let nested = try {
      ignore(probe.global("Math"))
      None
    } catch {
      error => Some(error)
    }
    match nested {
      Some(HostedError::SessionBusy) => args[0]
      Some(_) => fail("expected busy entry rejection")
      None => fail("public entry reentered while callback was running")
    }
  })
  assert_eq(probe.eval("busy(9)").as_number(), 9.0)
}

///|
test "hosted configured depth terminates nested calls independently of steps" {
  let probe = HostedSession(hosted_policy(100000L, 1L))
  probe.define_function("invoke", (call, args) => call.call(args[0], []))
  let stopped = try {
    ignore(
      probe.eval("invoke(function() { return (function() { return 42; })(); })"),
    )
    false
  } catch {
    HostedError::Terminated(cause, _, _) => {
      assert_eq(
        @runtime.execution_control_failure_code(cause),
        Some("stack-depth-limit"),
      )
      true
    }
    error => raise error
  }
  assert_true(stopped, msg="nested guest calls bypassed configured depth")
  assert_eq(probe.state(), @js_engine.SessionState::Faulted)
  let rejected = try {
    ignore(probe.eval("42"))
    false
  } catch {
    HostedError::SessionFaulted => true
    error => raise error
  }
  assert_true(rejected)
}

///|
fn expect_hosted_depth_failure(action : () -> Unit raise Error) -> Unit raise {
  let stopped = try {
    action()
    false
  } catch {
    HostedError::Terminated(cause, _, _) => {
      assert_eq(
        @runtime.execution_control_failure_code(cause),
        Some("stack-depth-limit"),
      )
      true
    }
    error => raise error
  }
  assert_true(stopped, msg="expected configured depth termination")
}

///|
test "hosted depth retains outer activation across host and releases siblings" {
  // Anonymous candidate bytecode and named tree functions take distinct entries.
  for
    source in [
      "(function() { return invoke(() => 42); })", "(function outer() { return invoke(() => 42); })",
    ] {
    let allowed = HostedSession(hosted_policy(100000L, 3L))
    allowed.define_function("invoke", (call, args) => {
      ignore(call.call(args[0], []))
      let result = call.call(args[0], [])
      call.record_effect()
      result
    })
    let outer = allowed.eval(source)
    assert_eq(outer.call([]).as_number(), 42.0)
    assert_eq(outer.call([]).as_number(), 42.0)
    assert_eq(allowed.effect_count(), 2)
    assert_eq(allowed.state(), @js_engine.SessionState::Available)
    let limited = HostedSession(hosted_policy(100000L, 1L))
    limited.define_function("invoke", (call, args) => call.call(args[0], []))
    let outer = limited.eval(source)
    expect_hosted_depth_failure(() => ignore(outer.call([])))
    assert_eq(limited.state(), @js_engine.SessionState::Faulted)
  }
}

///|
test "hosted guest throw releases depth and restores parent authority" {
  let probe = HostedSession(hosted_policy(100000L, 3L))
  probe.define_function("recover", (call, args) => {
    let caught = try {
      ignore(call.call(args[0], []))
      false
    } catch {
      HostedError::Thrown(value, diagnostic) => {
        assert_eq(value.as_number(), 7.0)
        assert_eq(diagnostic.phase, @js_engine.Phase::Nested)
        true
      }
      error => raise error
    }
    assert_true(caught)
    call.record_effect()
    call.call(args[1], [])
  })
  let outer = probe.eval(
    "(function outer() { return recover(function failer() { throw 7; }, () => 42); })",
  )
  assert_eq(outer.call([]).as_number(), 42.0)
  assert_eq(probe.effect_count(), 1)
  assert_eq(probe.state(), @js_engine.SessionState::Available)
}

///|
test "hosted recursion hits configured depth before backend stack exhaustion" {
  for
    source in [
      "invoke(function f() { return f(); })", "invoke(function f() { return invoke(f); })",
    ] {
    let probe = HostedSession(hosted_policy(100000L, 16L))
    probe.define_function("invoke", (call, args) => call.call(args[0], []))
    expect_hosted_depth_failure(() => ignore(probe.eval(source)))
    assert_eq(probe.state(), @js_engine.SessionState::Faulted)
  }
}

///|
test "host caught depth termination stays primary and blocks further effects" {
  let probe = HostedSession(hosted_policy(100000L, 2L))
  probe.define_function("recover", (call, args) => {
    let caught = try {
      ignore(call.call(args[0], []))
      false
    } catch {
      HostedError::Terminated(cause, _, _) => {
        assert_eq(
          @runtime.execution_control_failure_code(cause),
          Some("stack-depth-limit"),
        )
        true
      }
      error => raise error
    }
    assert_true(caught)
    let blocked = try {
      call.record_effect()
      false
    } catch {
      HostedError::Terminated(cause, _, _) => {
        assert_eq(
          @runtime.execution_control_failure_code(cause),
          Some("stack-depth-limit"),
        )
        true
      }
      error => raise error
    }
    assert_true(blocked)
    args[0]
  })
  let outer = probe.eval(
    "(function outer() { return recover(function inner() { return (() => 42)(); }); })",
  )
  expect_hosted_depth_failure(() => ignore(outer.call([])))
  assert_eq(probe.effect_count(), 0)
  assert_eq(probe.state(), @js_engine.SessionState::Faulted)
}

///|
test "R1 foreign property arguments reject before getters or pending jobs" {
  let donor = HostedSession(hosted_policy(100000L, 64L))
  for
    source in [
      "7", "true", "'foreign'", "({})", "new Map()", "new Set()", "Promise.resolve(7)",
    ] {
    let foreign = donor.eval(source)
    let probe = HostedSession(hosted_policy(100000L, 64L))
    let events : Array[String] = []
    probe.define_function("mark", (_call, args) => {
      events.push(args[0].as_string())
      args[0]
    })
    probe.define_function("invoke", (call, args) => {
      let rejected = try {
        ignore(call.call_method(args[0], "method", [args[1], foreign]))
        false
      } catch {
        HostedError::ForeignValue => true
        error => raise error
      }
      assert_true(rejected, msg=source)
      events.push("rejected")
      assert_eq(probe.state(), @js_engine.SessionState::Running)
      call.record_effect()
      call.call_method(args[0], "method", [args[1]])
    })
    let script =
      #|queueMicrotask(() => mark('job'));
      #|invoke({
      #|  base: 2,
      #|  get method() {
      #|    mark('getter');
      #|    return function(x) { mark('callee'); return this.base + x; };
      #|  }
      #|}, 40);
    assert_eq(probe.eval(script).as_number(), 42.0)
    json_inspect(events, content=["rejected", "getter", "callee", "job"])
    assert_eq(probe.effect_count(), 1)
    assert_eq(probe.state(), @js_engine.SessionState::Available)
  }
}

///|
test "R1 foreign property receiver rejects without entering its getter" {
  let donor = HostedSession(hosted_policy(100000L, 64L))
  let getter_calls = Ref(0)
  donor.define_function("mark", (_call, args) => {
    getter_calls.val += 1
    args[0]
  })
  let foreign = donor.eval(
    "({ get method() { mark(1); return function(x) { return x; }; } })",
  )
  let probe = HostedSession(hosted_policy(100000L, 64L))
  probe.define_function("invoke", (call, args) => {
    let rejected = try {
      ignore(call.call_method(foreign, "method", [args[0]]))
      false
    } catch {
      HostedError::ForeignValue => true
      error => raise error
    }
    assert_true(rejected)
    call.record_effect()
    args[0]
  })
  assert_eq(probe.eval("invoke(42)").as_number(), 42.0)
  assert_eq(getter_calls.val, 0)
  assert_eq(probe.effect_count(), 1)
  assert_eq(probe.state(), @js_engine.SessionState::Available)
  assert_eq(donor.state(), @js_engine.SessionState::Available)
}

///|
test "R1 pure extraction rejects closed and faulted retained primitives" {
  let outcomes : Array[String] = []
  for close in [true, false] {
    let probe = HostedSession(hosted_policy(100000L, 64L))
    let number = probe.number(42)
    let boolean = probe.bool(true)
    let string = probe.string("retained")
    let jobs = Ref(0)
    probe.define_function("job", (_call, args) => {
      jobs.val += 1
      args[0]
    })
    if close {
      probe.close()
    } else {
      probe.define_function("explode", (_call, _args) => fail("host failure"))
      let faulted = try {
        ignore(probe.eval("queueMicrotask(() => job(1)); explode();"))
        false
      } catch {
        HostedError::HostFailed(_) => true
        error => raise error
      }
      assert_true(faulted)
    }
    let extractions : Array[() -> Unit raise HostedError] = [
      () => ignore(number.as_number()),
      () => ignore(boolean.as_bool()),
      () => ignore(string.as_string()),
    ]
    for extract in extractions {
      outcomes.push(
        try {
          extract()
          "accepted"
        } catch {
          HostedError::SessionClosed => "closed"
          HostedError::SessionFaulted => "faulted"
          error => raise error
        },
      )
    }
    assert_eq(
      probe.state(),
      if close {
        @js_engine.SessionState::Closed
      } else {
        @js_engine.SessionState::Faulted
      },
    )
    assert_eq(jobs.val, 0)
  }
  json_inspect(outcomes, content=[
    "closed", "closed", "closed", "faulted", "faulted", "faulted",
  ])
}

///|
test "R1 live pure extraction and conversion rejection preserve pending jobs" {
  let probe = HostedSession(hosted_policy(100000L, 64L))
  let number = probe.number(42)
  let boolean = probe.bool(true)
  let string = probe.string("retained")
  assert_eq(number.as_number(), 42.0)
  assert_true(boolean.as_bool())
  assert_eq(string.as_string(), "retained")
  let events : Array[String] = []
  probe.define_function("mark", (_call, args) => {
    events.push(args[0].as_string())
    args[0]
  })
  probe.define_function("inspectValues", (_call, args) => {
    assert_eq(probe.state(), @js_engine.SessionState::Running)
    assert_eq(number.as_number(), 42.0)
    assert_true(boolean.as_bool())
    assert_eq(string.as_string(), "retained")
    let extractions : Array[() -> Unit raise HostedError] = [
      () => ignore(args[0].as_number()),
      () => ignore(args[0].as_bool()),
      () => ignore(args[0].as_string()),
    ]
    let outcomes = extractions.map(extract => {
      try {
        extract()
        "accepted"
      } catch {
        HostedError::ExpectedNumber => "number"
        HostedError::ExpectedBool => "bool"
        HostedError::ExpectedString => "string"
        error => raise error
      }
    })
    json_inspect(outcomes, content=["number", "bool", "string"])
    json_inspect(events, content=[])
    assert_eq(probe.state(), @js_engine.SessionState::Running)
    number
  })
  let script =
    #|queueMicrotask(() => mark('job'));
    #|inspectValues({
    #|  valueOf() { mark('coercion'); return 42; },
    #|  toString() { mark('coercion'); return 'retained'; }
    #|});
  assert_eq(probe.eval(script).as_number(), 42.0)
  json_inspect(events, content=["job"])
  assert_eq(probe.state(), @js_engine.SessionState::Available)
}

///|
test "R1 public property call rejects arguments replaced by its getter" {
  let donor = HostedSession(hosted_policy(100000L, 64L))
  let foreign = donor.eval("({ secret: 42 })")
  donor.close()
  let probe = HostedSession(hosted_policy(100000L, 64L))
  let args = [probe.number(1)]
  let events : Array[String] = []
  probe.define_function("swap", (_call, inputs) => {
    events.push("getter")
    args[0] = foreign
    inputs[0]
  })
  probe.define_function("mark", (_call, inputs) => {
    events.push("callee")
    inputs[0]
  })
  let target = probe.eval(
    "({ get method() { swap(0); return function(x) { mark(0); return x.secret; }; } })",
  )
  let rejected = try {
    ignore(target.call_method("method", args))
    false
  } catch {
    HostedError::ForeignValue => true
    error => raise error
  }
  assert_true(
    rejected,
    msg="getter passed a closed foreign value to the callee",
  )
  json_inspect(events, content=["getter"])
  assert_eq(probe.state(), @js_engine.SessionState::Available)
  assert_eq(probe.eval("42").as_number(), 42.0)
}

///|
test "hosted evaluate counts function depth without counting script roots" {
  for source in ["(function f() { return 42; })()", "(() => 42)()"] {
    let probe = HostedSession(hosted_policy(100000L, 1L))
    assert_eq(probe.eval(source).as_number(), 42.0)
    assert_eq(probe.state(), @js_engine.SessionState::Available)
    let limited = HostedSession(hosted_policy(100000L, 0L))
    expect_hosted_depth_failure(() => ignore(limited.eval(source)))
    assert_eq(limited.state(), @js_engine.SessionState::Faulted)
  }
  let root_only = HostedSession(hosted_policy(100000L, 0L))
  let function = root_only.eval("(function f() { return 42; })")
  assert_eq(root_only.state(), @js_engine.SessionState::Available)
  expect_hosted_depth_failure(() => ignore(function.call([])))
  assert_eq(root_only.state(), @js_engine.SessionState::Faulted)
}

///|
test "hosted synchronous generators consume depth on call and resume" {
  for
    source in ["(function*(){ yield 1 })()", "(function*(x = 1){ yield x })()"] {
    let limited = HostedSession(hosted_policy(100000L, 0L))
    expect_hosted_depth_failure(() => ignore(limited.eval(source)))
    assert_eq(limited.state(), @js_engine.SessionState::Faulted)
  }
  let limited = HostedSession(hosted_policy(100000L, 1L))
  ignore(limited.eval("var g = (function*(){ yield 42 })();"))
  expect_hosted_depth_failure(() => {
    ignore(limited.eval("(function outer(){ return g.next(); })()"))
  })
  assert_eq(limited.state(), @js_engine.SessionState::Faulted)
}

///|
test "hosted synchronous generator depth releases on yield and guest unwind" {
  let probe = HostedSession(hosted_policy(100000L, 1L))
  assert_eq(
    probe
    .eval(
      "var g = (function*(){ yield 1; yield 42; })(); g.next(); g.next().value",
    )
    .as_number(),
    42.0,
  )
  assert_eq(
    probe
    .eval(
      "var h = (function*(){ yield 1; throw 7; })(); h.next(); try { h.next(); } catch(e) {} (function*(){ return 42; })().next().value",
    )
    .as_number(),
    42.0,
  )
  assert_eq(probe.state(), @js_engine.SessionState::Available)
  for depth in [1L, 2L] {
    let delegated = HostedSession(hosted_policy(100000L, depth))
    // Precreate both instances: only delegated body resumption can exceed depth.
    ignore(
      delegated.eval(
        "var inner = (function*(){ yield 1; yield 42; })(); var outer = (function*(){ yield* inner; })();",
      ),
    )
    if depth == 1L {
      expect_hosted_depth_failure(() => ignore(delegated.eval("outer.next()")))
      assert_eq(delegated.state(), @js_engine.SessionState::Faulted)
    } else {
      assert_eq(delegated.eval("outer.next().value").as_number(), 1.0)
      assert_eq(delegated.eval("outer.next().value").as_number(), 42.0)
      assert_eq(delegated.state(), @js_engine.SessionState::Available)
    }
  }
}

///|
test "R2 public guest operations checkpoint normal and guest throw outcomes" {
  for entry in ["get", "call", "property"] {
    for throws in [false, true] {
      let probe = HostedSession(hosted_policy(100000L, 64L))
      let events : Array[String] = []
      probe.define_function("mark", (call, args) => {
        assert_eq(probe.state(), @js_engine.SessionState::Running)
        call.record_effect()
        events.push(args[0].as_string())
        args[0]
      })
      let finish = if throws {
        "throw 7;"
      } else if entry == "property" {
        "return this.base;"
      } else {
        "return 42;"
      }
      let body = "mark('body'); queueMicrotask(() => { mark('job-1'); queueMicrotask(() => mark('job-3')); }); queueMicrotask(() => mark('job-2')); " +
        finish
      let source = match entry {
        "get" => "({ get x() { " + body + " } })"
        "call" => "(function() { " + body + " })"
        _ => "({ base: 42, method() { " + body + " } })"
      }
      let target = probe.eval(source)
      let outcome = try {
        let result = match entry {
          "get" => target.get("x")
          "call" => target.call([])
          _ => target.call_method("method", [])
        }
        assert_eq(result.as_number(), 42.0)
        "normal"
      } catch {
        HostedError::Thrown(value, diagnostic) => {
          assert_eq(diagnostic.phase, @js_engine.Phase::Body)
          assert_eq(value.as_number(), 7.0)
          "guest"
        }
        error => raise error
      }
      assert_eq(outcome, if throws { "guest" } else { "normal" })
      json_inspect(events, content=["body", "job-1", "job-2", "job-3"])
      assert_eq(probe.effect_count(), 4)
      assert_eq(probe.state(), @js_engine.SessionState::Available)
    }
  }
}

///|
test "R2 public completion preserves throws and retains unselected jobs" {
  for entry in ["get", "call", "property"] {
    for body_throws in [false, true] {
      let probe = HostedSession(hosted_policy(100000L, 64L))
      let events : Array[String] = []
      probe.define_function("mark", (_call, args) => {
        events.push(args[0].as_string())
        args[0]
      })
      let finish = if body_throws { "throw 7;" } else { "return 1;" }
      let body = "mark('body'); queueMicrotask(() => { mark('failing'); throw 42; }); queueMicrotask(() => mark('retained')); " +
        finish
      let source = match entry {
        "get" => "({ get x() { " + body + " } })"
        "call" => "(function() { " + body + " })"
        _ => "({ method() { " + body + " } })"
      }
      let target = probe.eval(source)
      let outcome = try {
        ignore(
          match entry {
            "get" => target.get("x")
            "call" => target.call([])
            _ => target.call_method("method", [])
          },
        )
        "accepted"
      } catch {
        HostedError::Thrown(value, diagnostic) => {
          assert_eq(diagnostic.phase, @js_engine.Phase::Checkpoint)
          assert_eq(value.as_number(), 42.0)
          "checkpoint"
        }
        HostedError::ThrownWithSecondary(
          primary~,
          secondary~,
          primary_diagnostic~,
          secondary_diagnostic~,
        ) => {
          assert_eq(primary_diagnostic.phase, @js_engine.Phase::Body)
          assert_eq(secondary_diagnostic.phase, @js_engine.Phase::Checkpoint)
          assert_eq(primary.as_number(), 7.0)
          assert_eq(secondary.as_number(), 42.0)
          "both"
        }
        error => raise error
      }
      assert_eq(outcome, if body_throws { "both" } else { "checkpoint" })
      json_inspect(events, content=["body", "failing"])
      assert_eq(probe.state(), @js_engine.SessionState::Available)
      assert_eq(probe.eval("1").as_number(), 1.0)
      json_inspect(events, content=["body", "failing", "retained"])
    }
  }
}

///|
test "R2 nested returns never recursively checkpoint including checkpoint Host calls" {
  let probe = HostedSession(hosted_policy(100000L, 64L))
  let events : Array[String] = []
  probe.define_function("mark", (_call, args) => {
    events.push(args[0].as_string())
    args[0]
  })
  probe.define_function("invoke", (call, args) => {
    let value = call.call(args[0], [])
    json_inspect(events, content=["nested"])
    events.push("host-return")
    value
  })
  probe.define_function("checkpointInvoke", (call, args) => {
    let value = call.call(args[0], [])
    json_inspect(events, content=[
      "nested", "host-return", "outer", "job", "checkpoint-nested",
    ])
    call.record_effect()
    events.push("checkpoint-return")
    value
  })
  let outer = probe.eval(
    "(function(callback) { invoke(callback); mark('outer'); return 42; })",
  )
  let callback = probe.eval(
    "(function() { mark('nested'); queueMicrotask(() => { mark('job'); checkpointInvoke(() => { mark('checkpoint-nested'); queueMicrotask(() => mark('new-job')); }); }); return 7; })",
  )
  assert_eq(outer.call([callback]).as_number(), 42.0)
  json_inspect(events, content=[
    "nested", "host-return", "outer", "job", "checkpoint-nested", "checkpoint-return",
    "new-job",
  ])
  assert_eq(probe.effect_count(), 1)
  assert_eq(probe.state(), @js_engine.SessionState::Available)
}

///|
test "R2 retained jobs wait through pure inspection parse failure and rejection" {
  let probe = HostedSession(hosted_policy(100000L, 64L))
  let events : Array[String] = []
  probe.define_function("mark", (_call, args) => {
    events.push(args[0].as_string())
    args[0]
  })
  let target = probe.eval(
    "({ get x() { mark('getter'); return 42; }, method(x) { mark('callee'); return x; } })",
  )
  let value = probe.number(7)
  let queued_failure = try {
    ignore(
      probe.eval(
        "queueMicrotask(() => { throw 1; }); queueMicrotask(() => mark('retained'));",
      ),
    )
    false
  } catch {
    HostedError::Thrown(thrown, _) => {
      assert_eq(thrown.as_number(), 1.0)
      true
    }
    error => raise error
  }
  assert_true(queued_failure)
  assert_eq(value.as_number(), 7.0)
  ignore(probe.global("Math"))
  let parse_failed = try {
    ignore(probe.eval("var ="))
    false
  } catch {
    HostedError::ParseFailed(_) => true
    error => raise error
  }
  assert_true(parse_failed)
  let donor = HostedSession(hosted_policy(100000L, 64L))
  let foreign = donor.number(1)
  let rejected = try {
    ignore(target.call_method("method", [foreign]))
    false
  } catch {
    HostedError::ForeignValue => true
    error => raise error
  }
  assert_true(rejected)
  json_inspect(events, content=[])
  assert_eq(probe.state(), @js_engine.SessionState::Available)
  assert_eq(target.get("x").as_number(), 42.0)
  json_inspect(events, content=["getter", "retained"])
}

///|
test "R2 terminal body skips checkpoint and terminal checkpoint overrides guest throw" {
  for phase in ["body", "checkpoint"] {
    for body_throws in [false, true] {
      let interruption = @runtime.InterruptionHandle()
      let policy = @runtime.ExecutionPolicy::new(100000L, 64L, interruption).unwrap()
      let probe = HostedSession(policy)
      let events : Array[String] = []
      probe.define_function("mark", (_call, args) => {
        events.push(args[0].as_string())
        args[0]
      })
      probe.define_function("stop", (_call, args) => {
        interruption.request()
        args[0]
      })
      let finish = if body_throws { "throw 7;" } else { "return 42;" }
      let body = if phase == "body" {
        "mark('body'); queueMicrotask(() => mark('queued')); stop(1); mark('unreachable'); " +
        finish
      } else {
        "mark('body'); queueMicrotask(() => { mark('checkpoint'); stop(1); mark('unreachable'); }); queueMicrotask(() => mark('queued')); " +
        finish
      }
      let target = probe.eval("(function() { " + body + " })")
      let terminated = try {
        ignore(target.call([]))
        false
      } catch {
        HostedError::Terminated(cause, _, _) => {
          assert_eq(
            @runtime.execution_control_failure_code(cause),
            Some("interrupted"),
          )
          true
        }
        error => raise error
      }
      assert_true(terminated)
      if phase == "body" {
        json_inspect(events, content=["body"])
      } else {
        json_inspect(events, content=["body", "checkpoint"])
      }
      assert_eq(probe.state(), @js_engine.SessionState::Faulted)
    }
  }
}

///|
test "R3 Busy close uses the facade category without cancelling the active turn" {
  let probe = HostedSession(hosted_policy(100000L, 64L))
  let busy = Ref(false)
  probe.define_function("closeBusy", (_call, args) => {
    busy.val = try {
      probe.close()
      false
    } catch {
      HostedError::SessionBusy => true
      _ => false
    }
    assert_eq(probe.state(), @js_engine.SessionState::Running)
    args[0]
  })
  assert_eq(probe.eval("closeBusy(40) + 2").as_number(), 42.0)
  assert_true(busy.val, msg="Session Busy escaped the Hosted facade category")
  assert_eq(probe.state(), @js_engine.SessionState::Available)
  probe.close()
  let closed = try {
    probe.close()
    false
  } catch {
    HostedError::SessionClosed => true
    _ => false
  }
  assert_true(closed)
  assert_eq(probe.state(), @js_engine.SessionState::Closed)
}

///|
test "R3 parse diagnostics retain source positions independently of later failures" {
  let probe = HostedSession(hosted_policy(0L, 0L))
  let first = try {
    ignore(probe.eval("\nvar ="))
    fail("expected parse failure")
  } catch {
    HostedError::ParseFailed(diagnostic) => diagnostic
    error => raise error
  }
  assert_eq(first.kind, @js_engine.FailureKind::ParseError)
  assert_eq(first.operation, @js_engine.Operation::EvaluateHosted)
  assert_eq(first.phase, @js_engine.Phase::Parse)
  assert_true(first.integrity is @js_engine.EngineIntegrity::Reusable)
  assert_true(first.retained_effects is @js_engine.RetainedEffects::None)
  guard first.location is Some(location) else {
    fail("expected parser source location")
  }
  assert_eq(location.start.line, 2)
  assert_eq(location.start.column, 5)
  assert_eq(location.start.offset, 5)
  let second = try {
    ignore(probe.eval("\n\nvar ="))
    fail("expected second parse failure")
  } catch {
    HostedError::ParseFailed(diagnostic) => diagnostic
    error => raise error
  }
  guard second.location is Some(later) else {
    fail("expected second parser source location")
  }
  assert_eq(later.start.line, 3)
  assert_eq(later.start.offset, 6)
  assert_eq(location.start.line, 2)
  assert_eq(location.start.offset, 5)
  assert_eq(probe.state(), @js_engine.SessionState::Available)
}

///|
priv suberror HostedFormattingProbeError {
  HostedFormattingProbeError(() -> Unit)
}

///|
impl Show for HostedFormattingProbeError with fn output(self, logger) {
  let HostedFormattingProbeError(render) = self
  render()
  logger.write_string("Host diagnostic formatting probe")
}

///|
test "R3 Host diagnostic capture never invokes a formatter that executes guest getters" {
  let donor = HostedSession(hosted_policy(100000L, 64L))
  let getters = Ref(0)
  donor.define_function("getterRan", (_call, args) => {
    getters.val += 1
    args[0]
  })
  let object = donor.eval("({ get x() { getterRan(1); return 'rendered'; } })")
  let formatted = Ref(0)
  let original : Error = HostedFormattingProbeError(() => {
    formatted.val += 1
    ignore(object.get("x")) catch {
      _ => ()
    }
  })
  let probe = HostedSession(hosted_policy(100000L, 64L))
  probe.define_function("explode", (_call, _args) => raise original)
  let failed = try {
    ignore(probe.eval("explode()"))
    false
  } catch {
    HostedError::HostFailed(cause, diagnostic, _) => {
      assert_true(physical_equal(cause, original))
      assert_true(diagnostic.integrity is @js_engine.EngineIntegrity::Discard)
      true
    }
    error => raise error
  }
  assert_true(failed)
  assert_eq(formatted.val, 0)
  assert_eq(getters.val, 0)
  assert_eq(probe.state(), @js_engine.SessionState::Faulted)
  assert_eq(donor.state(), @js_engine.SessionState::Available)
}

///|
test "R3 guest diagnostic capture does not read thrown Proxy properties" {
  let probe = HostedSession(hosted_policy(100000L, 64L))
  let thrown = try {
    ignore(
      probe.eval(
        "var reads = 0; var token = new Proxy({}, { get: function() { reads++; throw 99; } }); throw token",
      ),
    )
    None
  } catch {
    HostedError::Thrown(value, diagnostic) => {
      assert_eq(diagnostic.phase, @js_engine.Phase::Body)
      assert_eq(diagnostic.kind, @js_engine.FailureKind::JavaScriptException)
      Some(value)
    }
    error => raise error
  }
  let token = thrown.unwrap()
  probe.define_function("throwSame", (call, _args) => {
    call.throw_value(token)
    token
  })
  assert_true(
    probe
    .eval(
      "var same = false; try { throwSame(); } catch (e) { same = e === token; } same",
    )
    .as_bool(),
  )
  assert_eq(probe.eval("reads").as_number(), 0.0)
  assert_eq(probe.state(), @js_engine.SessionState::Available)
}

///|
test "R3 checkpoint Host failure retains earlier guest failure as safe secondary data" {
  let probe = HostedSession(hosted_policy(100000L, 64L))
  let formatted = Ref(0)
  let original : Error = HostedFormattingProbeError(() => formatted.val += 1)
  probe.define_function("failHost", (_call, _args) => raise original)
  let failed = try {
    ignore(
      probe.eval(
        "queueMicrotask(() => failHost()); throw { get toString() { throw 99; } }",
      ),
    )
    false
  } catch {
    HostedError::HostFailed(cause, diagnostic, secondary) => {
      assert_true(physical_equal(cause, original))
      assert_eq(diagnostic.phase, @js_engine.Phase::Checkpoint)
      assert_eq(diagnostic.operation, @js_engine.Operation::EvaluateHosted)
      match secondary {
        Some([prior]) => {
          assert_eq(prior.kind, @js_engine.FailureKind::JavaScriptException)
          assert_eq(prior.phase, @js_engine.Phase::Body)
          assert_eq(prior.operation, @js_engine.Operation::EvaluateHosted)
        }
        _ =>
          fail("expected only the earlier guest failure as safe secondary data")
      }
      true
    }
    error => raise error
  }
  assert_true(failed)
  assert_eq(formatted.val, 0)
  assert_eq(probe.state(), @js_engine.SessionState::Faulted)
}

///|
test "R3 checkpoint control termination retains an earlier guest diagnostic" {
  let probe = HostedSession(hosted_policy(32L, 64L))
  let failed = try {
    ignore(
      probe.eval(
        "queueMicrotask(() => { while (true) {} }); throw { get toString() { throw 99; } }",
      ),
    )
    false
  } catch {
    HostedError::Terminated(cause, diagnostic, secondary) => {
      assert_eq(
        @runtime.execution_control_failure_code(cause),
        Some("execution-limit"),
      )
      assert_eq(diagnostic.phase, @js_engine.Phase::Checkpoint)
      match secondary {
        Some([prior]) => {
          assert_eq(prior.kind, @js_engine.FailureKind::JavaScriptException)
          assert_eq(prior.phase, @js_engine.Phase::Body)
        }
        _ =>
          fail(
            "expected the earlier guest diagnostic after control termination",
          )
      }
      true
    }
    error => raise error
  }
  assert_true(failed)
  assert_eq(probe.state(), @js_engine.SessionState::Faulted)
}

///|
test "R3 Faulted cleanup closes without reopening admission or dispatching jobs" {
  let probe = HostedSession(hosted_policy(100000L, 64L))
  let retained = probe.number(7)
  let jobs = Ref(0)
  probe.define_function("mark", (_call, args) => {
    jobs.val += 1
    args[0]
  })
  probe.define_function("explode", (_call, _args) => {
    fail("unexpected Host failure")
  })
  let faulted = try {
    ignore(probe.eval("queueMicrotask(() => mark(1)); explode()"))
    false
  } catch {
    HostedError::HostFailed(_) => true
    error => raise error
  }
  assert_true(faulted)
  assert_eq(probe.state(), @js_engine.SessionState::Faulted)
  let denied = try {
    ignore(probe.eval("42"))
    false
  } catch {
    HostedError::SessionFaulted => true
    error => raise error
  }
  assert_true(denied)
  probe.close()
  assert_eq(probe.state(), @js_engine.SessionState::Closed)
  let closed = try {
    ignore(probe.eval("42"))
    false
  } catch {
    HostedError::SessionClosed => true
    error => raise error
  }
  let expired = try {
    ignore(retained.as_number())
    false
  } catch {
    HostedError::SessionClosed => true
    error => raise error
  }
  assert_true(closed)
  assert_true(expired)
  assert_eq(jobs.val, 0)
}

///|
test "R3 malformed source cannot bypass unavailable admission" {
  let probe = HostedSession(hosted_policy(100000L, 64L))
  let jobs = Ref(0)
  probe.define_function("mark", (_call, args) => {
    jobs.val += 1
    args[0]
  })
  probe.define_function("rejectMalformed", (_call, args) => {
    let busy = try {
      ignore(probe.eval("var ="))
      false
    } catch {
      HostedError::SessionBusy => true
      error => raise error
    }
    assert_true(busy)
    assert_eq(probe.state(), @js_engine.SessionState::Running)
    assert_eq(jobs.val, 0)
    args[0]
  })
  assert_eq(
    probe.eval("queueMicrotask(() => mark(1)); rejectMalformed(7)").as_number(),
    7.0,
  )
  assert_eq(jobs.val, 1)
  assert_eq(probe.state(), @js_engine.SessionState::Available)
  probe.close()
  let closed = try {
    ignore(probe.eval("var ="))
    false
  } catch {
    HostedError::SessionClosed => true
    error => raise error
  }
  assert_true(closed)
  assert_eq(probe.state(), @js_engine.SessionState::Closed)
  let faulted = HostedSession(hosted_policy(100000L, 64L))
  faulted.define_function("explode", (_call, _args) => {
    fail("unmapped Host failure")
  })
  let host_failure = try {
    ignore(faulted.eval("explode()"))
    false
  } catch {
    HostedError::HostFailed(_) => true
    error => raise error
  }
  assert_true(host_failure)
  let denied = try {
    ignore(faulted.eval("var ="))
    false
  } catch {
    HostedError::SessionFaulted => true
    error => raise error
  }
  assert_true(denied)
  assert_eq(faulted.state(), @js_engine.SessionState::Faulted)
}
