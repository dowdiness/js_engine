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
      inspect(diagnostic.operation, content="call-json")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate constructor activations enforce stack-depth-limit without double-counting forwarding" {
  let engine = @js_engine.Engine()
  engine.eval(
    (
      #|var ctorEntered = 0;
      #|function Ctor(n) {
      #|  ctorEntered += 1;
      #|  if (n <= 0) { this.v = 0; return; }
      #|  this.v = new Ctor(n - 1).v + 1;
      #|}
      #|function CtorExt(n, def = (ctorEntered += 1, 0)) {
      #|  if (n <= 0) { this.v = def; return; }
      #|  this.v = new CtorExt(n - 1).v + 1;
      #|}
      #|class Base {
      #|  constructor(n) {
      #|    ctorEntered += 1;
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
      #|var protoReads = 0;
      #|function GuardedTarget() { ctorEntered += 1; }
      #|var GuardedProto = new Proxy(GuardedTarget, {
      #|  get(target, prop, receiver) {
      #|    if (prop === "prototype") { protoReads += 1; }
      #|    return Reflect.get(target, prop, receiver);
      #|  }
      #|});
      #|function callCtor(n) { return new Ctor(n).v; }
      #|function callCtorExt(n) { return new CtorExt(n).v; }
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
  let depth1 = candidate_issue_752_policy(100000L, 1L)
  let depth2 = candidate_issue_752_policy(100000L, 2L)
  let depth3 = candidate_issue_752_policy(100000L, 3L)

  // Ordinary constructor recursion: callCtor(1) -> new Ctor(1) -> new Ctor(0) needs depth 3.
  match
    catch_engine_error(() => {
      engine.call_json("callCtor", [Json::number(1.0)], policy=depth3)
    }) {
    Ok(v) => json_inspect(v, content=1)
    Err(d) => fail("callCtor(1) should fit in depth 3: " + d.message)
  }
  engine.eval("ctorEntered = 0;")
  assert_candidate_issue_752_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callCtor", [Json::number(1.0)], policy=depth2)
    }),
    "UserFunc constructor at depth 2",
  )
  // Outer callCtor (depth 1) -> new Ctor(1) (depth 2) ran, inner new Ctor(0) (depth 3) rejected.
  json_inspect(
    engine.call_json("eval", [Json::string("ctorEntered")]),
    content=1,
  )

  // Rejected constructor activation at limit must not read newTarget.prototype or run body.
  engine.eval("ctorEntered = 0; protoReads = 0;")
  assert_candidate_issue_752_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callGuardedProto", [], policy=depth1)
    }),
    "GuardedProto at depth 1",
  )
  json_inspect(
    engine.call_json("eval", [Json::string("protoReads")]),
    content=0,
  )
  json_inspect(
    engine.call_json("eval", [Json::string("ctorEntered")]),
    content=0,
  )

  // Extended-parameter constructor recursion rejects before default param eval.
  engine.eval("ctorEntered = 0;")
  assert_candidate_issue_752_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callCtorExt", [Json::number(1.0)], policy=depth2)
    }),
    "UserFuncExt constructor at depth 2",
  )
  json_inspect(
    engine.call_json("eval", [Json::string("ctorEntered")]),
    content=1,
  )

  // Class constructor: callBase(0) -> new Base(0) fits in depth 2; callDerived(0) -> Derived -> Base needs depth 3.
  match
    catch_engine_error(() => {
      engine.call_json("callBase", [Json::number(0.0)], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=0)
    Err(d) => fail("callBase(0) should fit in depth 2: " + d.message)
  }
  assert_candidate_issue_752_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callBase", [Json::number(1.0)], policy=depth2)
    }),
    "ClassConstructor recursion at depth 2",
  )
  assert_candidate_issue_752_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callDerived", [Json::number(0.0)], policy=depth2)
    }),
    "Derived super() at depth 2",
  )
  match
    catch_engine_error(() => {
      engine.call_json("callDerived", [Json::number(0.0)], policy=depth3)
    }) {
    Ok(v) => json_inspect(v, content=0)
    Err(d) => fail("callDerived(0) should fit in depth 3: " + d.message)
  }
  assert_candidate_issue_752_depth_limit(
    catch_engine_error(() => {
      engine.call_json(
        "callImplicitDerived",
        [Json::number(0.0)],
        policy=depth2,
      )
    }),
    "ImplicitDerived super() at depth 2",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "callImplicitDerived",
        [Json::number(0.0)],
        policy=depth3,
      )
    }) {
    Ok(v) => json_inspect(v, content=0)
    Err(d) => fail("callImplicitDerived(0) should fit in depth 3: " + d.message)
  }

  // BoundFunc and untrapped Proxy forwarding do not double-count.
  match
    catch_engine_error(() => {
      engine.call_json("callBoundLeaf", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callBoundLeaf should fit in depth 2: " + d.message)
  }
  match
    catch_engine_error(() => {
      engine.call_json("callProxyLeaf", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callProxyLeaf should fit in depth 2: " + d.message)
  }

  // Reflect.construct (depth 2) + Leaf (depth 3) needs depth 3.
  assert_candidate_issue_752_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callReflectConstruct", [], policy=depth2)
    }),
    "Reflect.construct at depth 2",
  )
  match
    catch_engine_error(() => {
      engine.call_json("callReflectConstruct", [], policy=depth3)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callReflectConstruct should fit in depth 3: " + d.message)
  }

  // Proxy construct trap: callProxyTrapLeaf (1) -> trap (2) -> Reflect.construct (3) -> Leaf (4).
  assert_candidate_issue_752_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callProxyTrapLeaf", [], policy=depth3)
    }),
    "Proxy construct trap at depth 3",
  )
  let depth4 = candidate_issue_752_policy(100000L, 4L)
  match
    catch_engine_error(() => {
      engine.call_json("callProxyTrapLeaf", [], policy=depth4)
    }) {
    Ok(v) => json_inspect(v, content=42)
    Err(d) => fail("callProxyTrapLeaf should fit in depth 4: " + d.message)
  }

  // Native/builtin constructor consumes depth.
  assert_candidate_issue_752_depth_limit(
    catch_engine_error(() => {
      engine.call_json("callBuiltinArray", [], policy=depth1)
    }),
    "new Array() at depth 1",
  )
  match
    catch_engine_error(() => {
      engine.call_json("callBuiltinArray", [], policy=depth2)
    }) {
    Ok(v) => json_inspect(v, content=1)
    Err(d) => fail("callBuiltinArray should fit in depth 2: " + d.message)
  }
}
