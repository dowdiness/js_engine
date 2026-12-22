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
  result : Result[Json, @js_engine.Diagnostic],
  label : String,
) -> Unit raise Error {
  match result {
    Ok(_) => fail("expected " + label + " to hit stack-depth-limit")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="stack-depth-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
fn setup_candidate_issue_751() -> TestHost raise Error {
  let engine = TestHost::new()
  engine.eval(
    (
      #|function extRecur(n, def = 1) {
      #|  if (n <= 0) return 0;
      #|  return extRecur(n - 1);
      #|}
      #|// Sentinel: if depth-rejected frame n === 0 wrongly evaluates its default
      #|// initializer, ({}).foo.bar throws TypeError with zero extra call frames.
      #|function extRecurGuard(n, def = (n === 0 ? ({}).foo.bar : 1)) {
      #|  if (n <= 0) return 0;
      #|  return extRecurGuard(n - 1);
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
  engine
}

///|
test "candidate general callable activations enforce stack-depth-limit without double-counting forwarding" {
  let depth1 = candidate_issue_751_policy(100000L, 1L)
  let depth2 = candidate_issue_751_policy(100000L, 2L)
  let depth3 = candidate_issue_751_policy(100000L, 3L)

  // All admitted (non-faulting) calls share one clean engine.
  let ok_engine = setup_candidate_issue_751()
  match
    catch_engine_error(() => {
      ok_engine.call_json("extRecur", [Json::number(1.0)], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=0)
    Err(d) => fail("extRecur(1) should succeed at depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("leaf", [Json::number(41.0)], policy=depth1)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("leaf should succeed at depth 1: " + d.message)
  }
  match
    catch_engine_error(() => ok_engine.call_json("boundLeaf", [], policy=depth1)) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("bound target should not double-count: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("proxyLeaf", [Json::number(41.0)], policy=depth1)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) =>
      fail("untrapped proxy target should not double-count: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callAsyncLeaf", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callAsyncLeaf should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => ok_engine.call_json("callBound", [], policy=depth2)) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callBound should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callForward", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callForward should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("applyForward", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("applyForward should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callProxyUntrapped", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callProxyUntrapped should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("reflectApplyForward", [], policy=depth3)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("reflectApplyForward should fit in depth 3: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callProxyTrapped", [], policy=depth3)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callProxyTrapped should fit in depth 3: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("nativeId", [Json::number(-5.0)], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=5)
    Err(d) => fail("nativeId should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => ok_engine.call_json("callDynFn", [], policy=depth2)) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callDynFn should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callIndirectEval", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=3)
    Err(d) => fail("callIndirectEval should fit in depth 2: " + d.message)
  }

  // Depth-limit rejections fault their Agent, so each runs in a fresh host.
  let reject_cases : Array[
    (String, Array[Json], @js_engine.ExecutionPolicy, String),
  ] = [
    ("extRecurGuard", [Json::number(2.0)], depth2, "UserFuncExt recursion"),
    ("arrowExt", [Json::number(2.0)], depth2, "ArrowFuncExt recursion"),
    ("reflectApplyForward", [], depth2, "Reflect.apply at depth 2"),
    ("callProxyTrapped", [], depth2, "Proxy apply trap at depth 2"),
    ("nativeId", [Json::number(-5.0)], depth1, "native builtin at depth 1"),
    ("callDynFn", [], depth1, "ExecutorCallable at depth 1"),
    ("callDirectEval", [], depth1, "direct eval at depth 1"),
    ("callIndirectEval", [], depth1, "indirect eval at depth 1"),
    ("callEvalRec", [Json::number(2.0)], depth2, "recursive eval"),
    ("callMapDepth", [], depth2, "Array.prototype.map callback at depth 2"),
  ]
  for entry in reject_cases {
    let (fn_name, args, pol, label) = entry
    let engine = setup_candidate_issue_751()
    assert_candidate_issue_751_depth_limit(
      catch_engine_error(() => engine.call_json(fn_name, args, policy=pol)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
}
