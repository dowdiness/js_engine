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
