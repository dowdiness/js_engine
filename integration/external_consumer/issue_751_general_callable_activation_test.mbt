///|
fn default_issue_751_policy(
  step_budget : Int64,
  stack_depth_limit : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      stack_depth_limit,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid general callable execution policy")
  }
}

///|
fn assert_default_issue_751_depth_limit(
  result : Result[Json, @js_engine.Diagnostic],
  label : String,
) -> Unit raise Error {
  match result {
    Ok(_) => fail("expected " + label + " to hit stack-depth-limit")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="stack-depth-limit")
      inspect(diagnostic.operation, content="call-json")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "default general callable activations enforce stack-depth-limit without double-counting forwarding" {
  let engine = @js_engine.Engine()
  engine.eval(
    (
      #|var extReached = 0;
      #|function extRecur(n, def = (extReached = n, 1)) {
      #|  if (n <= 0) return 0;
      #|  return extRecur(n - 1);
      #|}
      #|var arrowExt = (n, def = 1) => n <= 0 ? 0 : arrowExt(n - 1);
      #|function nativeId(x) { return Math.abs(x); }
      #|function leaf(x) { return x + 1; }
      #|var boundLeaf = leaf.bind(null, 41);
      #|var proxyLeaf = new Proxy(leaf, {});
      #|var proxyTrapLeaf = new Proxy(leaf, { apply(target, thisArg, args) { return target(args[0]); } });
      #|function callBound() { return boundLeaf(); }
      #|function callForward() { return leaf.call(null, 41); }
      #|function applyForward() { return leaf.apply(null, [41]); }
      #|function reflectApplyForward() { return Reflect.apply(leaf, null, [41]); }
      #|function callProxyUntrapped() { return proxyLeaf(41); }
      #|function callProxyTrapped() { return proxyTrapLeaf(41); }
      #|function callDirectEval() { return eval("1 + 2"); }
      #|function callIndirectEval() { return (0, eval)("1 + 2"); }
      #|function callEvalRec(n) { return n <= 0 ? 0 : eval("callEvalRec(" + (n - 1) + ")"); }
      #|function callMapDepth() { return [1].map((x) => x + 1)[0]; }
      #|var dynFn = new Function("x", "return x + 1;");
      #|function callDynFn() { return dynFn(41); }
      #|async function asyncLeaf() { return 42; }
      #|function callAsyncLeaf() { asyncLeaf(); return 42; }
    ),
  )
  // Depth limit 2 allows 2 active JS calls: outer extRecur(1) -> inner extRecur(0),
  // whereas extRecur(2) needs depth 3 and must reject before binding default params.
  let depth2 = default_issue_751_policy(100000L, 2L)
  match
    catch_engine_error(() => {
      engine.call_json("extRecur", [Json::number(1.0)], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=0)
    Err(d) => fail("extRecur(1) should succeed at depth 2: " + d.message)
  }
  engine.eval("extReached = 0;")
  assert_default_issue_751_depth_limit(
    catch_engine_error(() => {
      engine.call_json("extRecur", [Json::number(2.0)], policy=depth2)
    }),
    "UserFuncExt recursion",
  )
  // Rejected activation at depth 3 must not evaluate default parameter expressions.
  json_inspect(
    engine.call_json("eval", [Json::string("extReached")]),
    content=1,
  )

  assert_default_issue_751_depth_limit(
    catch_engine_error(() => {
      engine.call_json("arrowExt", [Json::number(2.0)], policy=depth2)
    }),
    "ArrowFuncExt recursion",
  )

  // Depth limit 1 allows leaf() alone, and bound/call/apply/untrapped-Proxy forwarding
  // must not double-count wrapper calls against the target activation.
  let depth1 = default_issue_751_policy(100000L, 1L)
  match
    catch_engine_error(() => {
      engine.call_json("leaf", [Json::number(41.0)], policy=depth1)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("leaf should succeed at depth 1: " + d.message)
  }
  match
    catch_engine_error(() => engine.call_json("boundLeaf", [], policy=depth1)) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("bound target should not double-count: " + d.message)
  }
  match
    catch_engine_error(() => {
      engine.call_json("proxyLeaf", [Json::number(41.0)], policy=depth1)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) =>
      fail("untrapped proxy target should not double-count: " + d.message)
  }
  // Async function entry is observed once (not double-charged by materializer lifecycle).
  match
    catch_engine_error(() => {
      engine.call_json("callAsyncLeaf", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callAsyncLeaf should fit in depth 2: " + d.message)
  }

  let depth2_fwd = default_issue_751_policy(100000L, 2L)
  match
    catch_engine_error(() => {
      engine.call_json("callBound", [], policy=depth2_fwd)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callBound should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      engine.call_json("callForward", [], policy=depth2_fwd)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callForward should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      engine.call_json("applyForward", [], policy=depth2_fwd)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("applyForward should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      engine.call_json("callProxyUntrapped", [], policy=depth2_fwd)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callProxyUntrapped should fit in depth 2: " + d.message)
  }
  // Reflect.apply is itself a NativeCallable builtin (1) + target leaf (1) + outer (1) = 3.
  assert_default_issue_751_depth_limit(
    catch_engine_error(() => {
      engine.call_json("reflectApplyForward", [], policy=depth2_fwd)
    }),
    "Reflect.apply at depth 2",
  )
  // Proxy apply trap (1) + target leaf (1) + outer (1) = 3.
  assert_default_issue_751_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callProxyTrapped", [], policy=depth2_fwd)
    }),
    "Proxy apply trap at depth 2",
  )
  let depth3 = default_issue_751_policy(100000L, 3L)
  match
    catch_engine_error(() => {
      engine.call_json("reflectApplyForward", [], policy=depth3)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("reflectApplyForward should fit in depth 3: " + d.message)
  }
  match
    catch_engine_error(() => {
      engine.call_json("callProxyTrapped", [], policy=depth3)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callProxyTrapped should fit in depth 3: " + d.message)
  }

  // Native builtin (nativeId -> Math.abs) uses depth 2, so depth 1 must reject Math.abs.
  assert_default_issue_751_depth_limit(
    catch_engine_error(() => {
      engine.call_json("nativeId", [Json::number(-5.0)], policy=depth1)
    }),
    "native builtin at depth 1",
  )
  match
    catch_engine_error(() => {
      engine.call_json("nativeId", [Json::number(-5.0)], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=5)
    Err(d) => fail("nativeId should fit in depth 2: " + d.message)
  }

  // Dynamic Function (ExecutorCallable) uses depth 2 through callDynFn -> dynFn.
  assert_default_issue_751_depth_limit(
    catch_engine_error(() => engine.call_json("callDynFn", [], policy=depth1)),
    "ExecutorCallable at depth 1",
  )
  match
    catch_engine_error(() => engine.call_json("callDynFn", [], policy=depth2)) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callDynFn should fit in depth 2: " + d.message)
  }

  // Direct eval, indirect eval, and native callback builtins participate in depth accounting.
  assert_default_issue_751_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callDirectEval", [], policy=depth1)
    }),
    "direct eval at depth 1",
  )
  assert_default_issue_751_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callIndirectEval", [], policy=depth1)
    }),
    "indirect eval at depth 1",
  )
  match
    catch_engine_error(() => {
      engine.call_json("callIndirectEval", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=3)
    Err(d) => fail("callIndirectEval should fit in depth 2: " + d.message)
  }
  assert_default_issue_751_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callEvalRec", [Json::number(2.0)], policy=depth2)
    }),
    "recursive eval",
  )
  assert_default_issue_751_depth_limit(
    catch_engine_error(() => engine.call_json("callMapDepth", [], policy=depth2)),
    "Array.prototype.map callback at depth 2",
  )
}
