///|
fn typedarray_guardrail_policy_971(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid TypedArray guard policy")
  }
}

///|
fn expect_default_typedarray_guard_971(
  engine : TestHost,
  function_name : String,
) -> Unit raise Error {
  match
    catch_engine_error(() => {
      engine.call_json(
        function_name,
        [],
        policy=typedarray_guardrail_policy_971(1000L),
      )
    }) {
    Ok(_) => fail("expected default TypedArray native work to fail closed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "default TypedArray complex guards reject before native work" {
  let src =
    #|var large = new Uint8Array(100000);
    #|var largeArray = Array(100000);
    #|var iterator = {
    #|  next: function() {
    #|    console.log("next");
    #|    return { done: true, value: 0 };
    #|  },
    #|  return: function() {
    #|    console.log("close");
    #|    return {};
    #|  }
    #|};
    #|var source = {};
    #|source[Symbol.iterator] = function() { return iterator; };
    #|function sortLarge() { large.sort(); return large.length; }
    #|function toSortLarge() { return large.toSorted().length; }
    #|function fromEmptyIterator() { return Uint8Array.from(source).length; }
    #|function constructFromArray() { return new Uint8Array(largeArray).length; }
    #|function constructFromObject() { return new Uint8Array(source).length; }
  let events : Array[String] = []
  for
    function_name in [
      "sortLarge", "toSortLarge", "fromEmptyIterator", "constructFromArray", "constructFromObject",
    ] {
    let engine = TestHost::new()
    engine.eval(src)
    expect_default_typedarray_guard_971(engine, function_name)
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
    for line in engine.console.take_output() {
      events.push(line)
    }
  }
  json_inspect(events, content=["close", "close"])
}

///|
test "default TypedArray guards fault Agent after budget exhaustion" {
  let engine = TestHost::new()
  engine.eval(
    "var large = new Uint8Array(100000); " +
    "function sortLarge() { large.sort(); return large.length; }",
  )
  expect_default_typedarray_guard_971(engine, "sortLarge")
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.eval("1 + 1")) {
    Ok(_) => fail("expected faulted Agent to reject follow-up eval")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval(
    "function smallTypedArray() { " +
    "  var x = new Uint8Array([3, 1, 2]); x.sort(); " +
    "  return Array.from(x).join(','); " +
    "}",
  )
  json_inspect(fresh.call_json("smallTypedArray", []), content="1,2,3")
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
      engine.call_json(
        "invalidCompare",
        [],
        policy=typedarray_guardrail_policy_971(1000L),
      )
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
      engine.call_json(
        "emptySorts",
        [],
        policy=typedarray_guardrail_policy_971(1000L),
      )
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
        policy=typedarray_guardrail_policy_971(1000L),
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
  let engine = TestHost::new()
  engine.eval(
    (
      #|function results() {
      #|  var from = Uint8Array.from([3, 1, 2]);
      #|  var constructed = new Uint8Array([4, 5, 6]);
      #|  var sorted = new Uint8Array([3, 1, 2]);
      #|  sorted.sort();
      #|  return [
      #|    Array.from(from).join(","),
      #|    Array.from(constructed).join(","),
      #|    Array.from(sorted).join(",")
      #|  ];
      #|}
    ),
  )
  json_inspect(engine.call_json("results", []), content=[
    "3,1,2", "4,5,6", "1,2,3",
  ])
}
