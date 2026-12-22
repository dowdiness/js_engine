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

///|
fn candidate_issue_752_policy(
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
    Err(_) => fail("expected a valid constructor execution policy")
  }
}

///|
fn assert_candidate_issue_752_depth_limit(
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
fn setup_candidate_issue_752() -> TestHost raise Error {
  let engine = TestHost::new()
  engine.eval(
    (
      #|function Ctor(n) {
      #|  if (n <= 0) { this.v = 0; return; }
      #|  this.v = new Ctor(n - 1).v + 1;
      #|}
      #|// Zero-frame TypeError sentinels: if the depth-rejected frame (n === 0)
      #|// wrongly starts its body or evaluates default params, it throws TypeError
      #|// instead of failing with stack-depth-limit.
      #|function CtorGuard(n) {
      #|  if (n <= 0) { ({}).foo.bar; }
      #|  this.v = new CtorGuard(n - 1).v + 1;
      #|}
      #|function CtorExtGuard(n, def = (n === 0 ? ({}).foo.bar : 0)) {
      #|  if (n <= 0) { this.v = def; return; }
      #|  this.v = new CtorExtGuard(n - 1).v + 1;
      #|}
      #|class Base {
      #|  constructor(n) {
      #|    this.v = n <= 0 ? 0 : new Base(n - 1).v + 1;
      #|  }
      #|}
      #|class Derived extends Base {
      #|  constructor(n) {
      #|    super(n);
      #|  }
      #|}
      #|class ImplicitDerived extends Base {}
      #|function Leaf(x) { this.x = x; }
      #|var BoundLeaf = Leaf.bind(null, 42);
      #|var ProxyLeaf = new Proxy(Leaf, {});
      #|var ProxyTrapLeaf = new Proxy(Leaf, {
      #|  construct(target, args, newTarget) { return Reflect.construct(target, args, newTarget); }
      #|});
      #|function GuardedTarget() { ({}).foo.bar; }
      #|var GuardedProto = new Proxy(GuardedTarget, {
      #|  get(target, prop, receiver) {
      #|    if (prop === "prototype") { ({}).foo.bar; }
      #|    return Reflect.get(target, prop, receiver);
      #|  }
      #|});
      #|function callCtor(n) { return new Ctor(n).v; }
      #|function callCtorGuard(n) { return new CtorGuard(n).v; }
      #|function callCtorExtGuard(n) { return new CtorExtGuard(n).v; }
      #|function callBase(n) { return new Base(n).v; }
      #|function callDerived(n) { return new Derived(n).v; }
      #|function callImplicitDerived(n) { return new ImplicitDerived(n).v; }
      #|function callBoundLeaf() { return new BoundLeaf().x; }
      #|function callProxyLeaf() { return new ProxyLeaf(42).x; }
      #|function callProxyTrapLeaf() { return new ProxyTrapLeaf(42).x; }
      #|function callReflectConstruct() { return Reflect.construct(Leaf, [42]).x; }
      #|function callGuardedProto() { return new GuardedProto(); }
      #|function callBuiltinArray() { return new Array(1).length; }
    ),
  )
  engine
}

///|
test "candidate constructor activations enforce stack-depth-limit without double-counting forwarding" {
  let depth1 = candidate_issue_752_policy(100000L, 1L)
  let depth2 = candidate_issue_752_policy(100000L, 2L)
  let depth3 = candidate_issue_752_policy(100000L, 3L)
  let depth4 = candidate_issue_752_policy(100000L, 4L)

  // All admitted (non-faulting) constructor calls share one clean engine.
  let ok_engine = setup_candidate_issue_752()
  match
    catch_engine_error(() => {
      ok_engine.call_json("callCtor", [Json::number(1.0)], policy=depth3)
    }) {
    Ok(v) => json_inspect(v, content=1)
    Err(d) => fail("callCtor(1) should fit in depth 3: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callBase", [Json::number(0.0)], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=0)
    Err(d) => fail("callBase(0) should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callDerived", [Json::number(0.0)], policy=depth3)
    }) {
    Ok(v) => json_inspect(v, content=0)
    Err(d) => fail("callDerived(0) should fit in depth 3: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json(
        "callImplicitDerived",
        [Json::number(0.0)],
        policy=depth3,
      )
    }) {
    Ok(v) => json_inspect(v, content=0)
    Err(d) => fail("callImplicitDerived(0) should fit in depth 3: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callBoundLeaf", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callBoundLeaf should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callProxyLeaf", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callProxyLeaf should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callReflectConstruct", [], policy=depth3)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callReflectConstruct should fit in depth 3: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callProxyTrapLeaf", [], policy=depth4)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callProxyTrapLeaf should fit in depth 4: " + d.message)
  }
  match
    catch_engine_error(() => {
      ok_engine.call_json("callBuiltinArray", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=1)
    Err(d) => fail("callBuiltinArray should fit in depth 2: " + d.message)
  }

  // Depth-limit rejections fault their Agent, so each runs in a fresh host.
  let reject_cases : Array[
    (String, Array[Json], @js_engine.ExecutionPolicy, String),
  ] = [
    (
      "callCtorGuard",
      [Json::number(1.0)],
      depth2,
      "UserFunc constructor at depth 2",
    ),
    ("callGuardedProto", [], depth1, "GuardedProto at depth 1"),
    (
      "callCtorExtGuard",
      [Json::number(1.0)],
      depth2,
      "UserFuncExt constructor at depth 2",
    ),
    (
      "callBase",
      [Json::number(1.0)],
      depth2,
      "ClassConstructor recursion at depth 2",
    ),
    ("callDerived", [Json::number(0.0)], depth2, "Derived super() at depth 2"),
    (
      "callImplicitDerived",
      [Json::number(0.0)],
      depth2,
      "ImplicitDerived super() at depth 2",
    ),
    ("callReflectConstruct", [], depth2, "Reflect.construct at depth 2"),
    ("callProxyTrapLeaf", [], depth3, "Proxy construct trap at depth 3"),
    ("callBuiltinArray", [], depth1, "new Array() at depth 1"),
  ]
  for entry in reject_cases {
    let (fn_name, args, pol, label) = entry
    let engine = setup_candidate_issue_752()
    assert_candidate_issue_752_depth_limit(
      catch_engine_error(() => engine.call_json(fn_name, args, policy=pol)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
}

///|
fn candidate_issue_755_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid iterator/array-like execution policy")
  }
}

///|
fn assert_candidate_issue_755_limit(
  result : Result[Json, @js_engine.Diagnostic],
  label : String,
) -> Unit raise Error {
  match result {
    Ok(_) => fail("expected " + label + " to exhaust the execution budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
fn setup_candidate_issue_755() -> TestHost raise Error {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var big = Array(5000).fill(1);
      #|var arrayLike = { length: 5000 };
      #|var pairs = Array(5000).fill(["k", 1]);
      #|function sink() { return arguments.length; }
      #|function Ctor() {}
      #|function runArraySpread() { return [...big].length; }
      #|function runCallSpread() { return sink(...big); }
      #|function runRestDestructure() { var [...rest] = big; return rest.length; }
      #|function runForOfEmpty() { for (var x of big) {} return 1; }
      #|function runApplyDense() { return sink.apply(null, big); }
      #|function runApplyArrayLike() { return sink.apply(null, arrayLike); }
      #|function runReflectApply() { return Reflect.apply(sink, null, arrayLike); }
      #|function runReflectConstruct() { return Reflect.construct(Ctor, arrayLike) instanceof Ctor; }
      #|function runFromEntries() { return Object.fromEntries(pairs).k; }
      #|function runGroupByNative() { return Object.groupBy(big, String)["1"].length; }
      #|function runSmall() {
      #|  var [a, ...rest] = [1, 2, 3];
      #|  var obj = Object.fromEntries([["x", 10], ["y", 20]]);
      #|  var grouped = Object.groupBy([1, 2, 1], String);
      #|  return [
      #|    [...[1, 2]].length,
      #|    sink(...[1, 2, 3]),
      #|    a,
      #|    rest.length,
      #|    sink.apply(null, [1, 2]),
      #|    Reflect.apply(sink, null, { length: 2, 0: 1, 1: 2 }),
      #|    obj.x + obj.y,
      #|    grouped["1"].length
      #|  ];
      #|}
    ),
  )
  engine
}

///|
test "candidate iterator and array-like traversal observes execution budget" {
  let budget = candidate_issue_755_policy(1000L)
  let cases = [
    ("runArraySpread", "array literal spread"),
    ("runCallSpread", "call spread"),
    ("runRestDestructure", "array rest destructuring"),
    ("runForOfEmpty", "empty for..of"),
    ("runApplyDense", "Function.prototype.apply dense array"),
    ("runApplyArrayLike", "Function.prototype.apply array-like"),
    ("runReflectApply", "Reflect.apply"),
    ("runReflectConstruct", "Reflect.construct"),
    ("runFromEntries", "Object.fromEntries"),
    ("runGroupByNative", "Object.groupBy"),
  ]
  for entry in cases {
    let (fn_name, label) = entry
    let engine = setup_candidate_issue_755()
    assert_candidate_issue_755_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_candidate_issue_755()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=[2, 3, 1, 2, 2, 2, 30, 2])
    Err(diagnostic) => fail(diagnostic.message)
  }
}
