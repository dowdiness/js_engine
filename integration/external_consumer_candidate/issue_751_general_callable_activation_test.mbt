///|
fn candidate_issue_751_policy(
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
fn assert_candidate_issue_751_depth_limit(
  result : Result[Json, @js_engine.EngineDiagnostic],
  label : String,
) -> Unit raise Error {
  match result {
    Ok(_) => fail("expected " + label + " to hit stack-depth-limit")
    Err(diagnostic) => {
      inspect(diagnostic.failure_kind_code(), content="stack-depth-limit")
      inspect(diagnostic.operation_code(), content="call-json")
      inspect(diagnostic.phase_code(), content="execute")
      assert_true(diagnostic.pending_jobs() is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate general callable activations enforce stack-depth-limit without double-counting forwarding" {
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
  let depth2 = candidate_issue_751_policy(100000L, 2L)
  match engine.call_json_bounded("extRecur", [Json::number(1.0)], depth2) {
    Ok(v) => json_inspect(v, content=0)
    Err(d) => fail("extRecur(1) should succeed at depth 2: " + d.message())
  }
  engine.eval("extReached = 0;")
  assert_candidate_issue_751_depth_limit(
    engine.call_json_bounded("extRecur", [Json::number(2.0)], depth2),
    "UserFuncExt recursion",
  )
  json_inspect(
    engine.call_json("eval", [Json::string("extReached")]),
    content=1,
  )

  assert_candidate_issue_751_depth_limit(
    engine.call_json_bounded("arrowExt", [Json::number(2.0)], depth2),
    "ArrowFuncExt recursion",
  )

  let depth1 = candidate_issue_751_policy(100000L, 1L)
  match engine.call_json_bounded("leaf", [Json::number(41.0)], depth1) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("leaf should succeed at depth 1: " + d.message())
  }
  match engine.call_json_bounded("boundLeaf", [], depth1) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("bound target should not double-count: " + d.message())
  }
  match engine.call_json_bounded("proxyLeaf", [Json::number(41.0)], depth1) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) =>
      fail("untrapped proxy target should not double-count: " + d.message())
  }
  match engine.call_json_bounded("callAsyncLeaf", [], depth2) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callAsyncLeaf should fit in depth 2: " + d.message())
  }

  let depth2_fwd = candidate_issue_751_policy(100000L, 2L)
  match engine.call_json_bounded("callBound", [], depth2_fwd) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callBound should fit in depth 2: " + d.message())
  }
  match engine.call_json_bounded("callForward", [], depth2_fwd) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callForward should fit in depth 2: " + d.message())
  }
  match engine.call_json_bounded("applyForward", [], depth2_fwd) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("applyForward should fit in depth 2: " + d.message())
  }
  match engine.call_json_bounded("callProxyUntrapped", [], depth2_fwd) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callProxyUntrapped should fit in depth 2: " + d.message())
  }
  assert_candidate_issue_751_depth_limit(
    engine.call_json_bounded("reflectApplyForward", [], depth2_fwd),
    "Reflect.apply at depth 2",
  )
  assert_candidate_issue_751_depth_limit(
    engine.call_json_bounded("callProxyTrapped", [], depth2_fwd),
    "Proxy apply trap at depth 2",
  )
  let depth3 = candidate_issue_751_policy(100000L, 3L)
  match engine.call_json_bounded("reflectApplyForward", [], depth3) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("reflectApplyForward should fit in depth 3: " + d.message())
  }
  match engine.call_json_bounded("callProxyTrapped", [], depth3) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callProxyTrapped should fit in depth 3: " + d.message())
  }

  assert_candidate_issue_751_depth_limit(
    engine.call_json_bounded("nativeId", [Json::number(-5.0)], depth1),
    "native builtin at depth 1",
  )
  match engine.call_json_bounded("nativeId", [Json::number(-5.0)], depth2) {
    Ok(v) => json_inspect(v, content=5)
    Err(d) => fail("nativeId should fit in depth 2: " + d.message())
  }

  assert_candidate_issue_751_depth_limit(
    engine.call_json_bounded("callDynFn", [], depth1),
    "ExecutorCallable at depth 1",
  )
  match engine.call_json_bounded("callDynFn", [], depth2) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callDynFn should fit in depth 2: " + d.message())
  }

  assert_candidate_issue_751_depth_limit(
    engine.call_json_bounded("callDirectEval", [], depth1),
    "direct eval at depth 1",
  )
  assert_candidate_issue_751_depth_limit(
    engine.call_json_bounded("callIndirectEval", [], depth1),
    "indirect eval at depth 1",
  )
  match engine.call_json_bounded("callIndirectEval", [], depth2) {
    Ok(v) => json_inspect(v, content=3)
    Err(d) => fail("callIndirectEval should fit in depth 2: " + d.message())
  }
  assert_candidate_issue_751_depth_limit(
    engine.call_json_bounded("callEvalRec", [Json::number(2.0)], depth2),
    "recursive eval",
  )
  assert_candidate_issue_751_depth_limit(
    engine.call_json_bounded("callMapDepth", [], depth2),
    "Array.prototype.map callback at depth 2",
  )
}
