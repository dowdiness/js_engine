///|
test "default TypedArray methods observe logical element budget" {
  @budget_suite.assert_typedarray_methods_observe_logical_element_budget()
}

///|
test "default TypedArray complex guards reject before native work" {
  @budget_suite.assert_typedarray_complex_guards_reject_before_native_work()
}

///|
test "default TypedArray guards fault Agent after budget exhaustion" {
  @budget_suite.assert_typedarray_guards_fault_agent_after_budget_exhaustion()
}

///|
test "default TypedArray sort validates comparefn before the guard" {
  let engine = TestHost::new()
  engine.eval(
    "function invalidCompare() { " +
    "  var x = new Uint8Array(100000); " +
    "  try { x.sort({}); return 'no-error'; } " +
    "  catch (error) { return error.name; } " +
    "}",
  )
  match
    catch_engine_error(() => {
      engine.call_json("invalidCompare", [], policy=budget_policy(1000L))
    }) {
    Ok(value) => json_inspect(value, content="TypeError")
    Err(_) => fail("comparefn TypeError must precede the bounded guard")
  }
}

///|
test "default TypedArray empty sort paths do not guard" {
  let engine = TestHost::new()
  engine.eval(
    "function emptySorts() { " +
    "  return [new Uint8Array(0).sort().length, " +
    "new Uint8Array(0).toSorted().length]; " +
    "}",
  )
  match
    catch_engine_error(() => {
      engine.call_json("emptySorts", [], policy=budget_policy(1000L))
    }) {
    Ok(value) => json_inspect(value, content=[0, 0])
    Err(_) => fail("empty TypedArray sort paths must not hit the guard")
  }
}

///|
test "default TypedArray iterator construction observes newTarget prototype before guard" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var iterator = {
      #|  next: function() { console.log("next"); return { done: true }; },
      #|  return: function() { console.log("return"); return {}; }
      #|};
      #|var source = {};
      #|Object.defineProperty(source, Symbol.iterator, {
      #|  get: function() {
      #|    console.log("iterator-get");
      #|    return function() {
      #|      console.log("iterator-call");
      #|      return iterator;
      #|    };
      #|  }
      #|});
      #|var newTarget = new Proxy(function() {}, {
      #|  get: function(target, key, receiver) {
      #|    if (key === "prototype") {
      #|      console.log("prototype");
      #|      return Uint8Array.prototype;
      #|    }
      #|    return Reflect.get(target, key, receiver);
      #|  }
      #|});
      #|function constructWithPrototype() {
      #|  return Reflect.construct(Uint8Array, [source], newTarget);
      #|}
    ),
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "constructWithPrototype",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("iterator construction must fail closed before next")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=[
    "prototype", "iterator-get", "iterator-call", "return",
  ])
}

///|
test "default TypedArray complex consumers preserve unbounded results" {
  @budget_suite.assert_typedarray_complex_consumers_preserve_unbounded_results()
}
