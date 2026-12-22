///|
fn candidate_array_includes_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid Array.includes execution policy")
  }
}

///|
fn expect_candidate_array_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Json,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=expected)
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "candidate Array.includes observes sparse traversal budget" {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.includes(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "missing",
        [],
        policy=candidate_array_includes_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.includes to exhaust the execution budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  let fresh = TestHost::new()
  fresh.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.includes(1); }",
  )
  json_inspect(fresh.call_json("missing", []), content=false)
}

///|
test "candidate Array.includes preserves SameValueZero and fromIndex semantics" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var fromIndexObject = { valueOf() { return 1; } };
      #|function boundaries() {
      #|  return [
      #|    [1, 2, 3].includes(2),
      #|    [NaN].includes(NaN),
      #|    [0].includes(-0),
      #|    Array(1).includes(undefined),
      #|    [1, 2, 3].includes(1, 3),
      #|    [1, 2, 3].includes(1, -3),
      #|    [1, 2, 3].includes(1, undefined),
      #|    [1, 2, 3].includes(2, fromIndexObject),
      #|    [1, 2, 3].includes(1, Infinity),
      #|    [1, 2, 3].includes(1, -Infinity)
      #|  ];
      #|}
    ),
  )
  expect_candidate_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "boundaries",
        [],
        policy=candidate_array_includes_guardrail_policy(1000L),
      )
    }),
    [true, true, true, true, false, true, true, true, false, true],
  )
}

///|
test "candidate Array.includes preserves generic getter and length semantics" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var later = { length: 2, 0: 0, 1: 0 };
      #|Object.defineProperty(later, "0", {
      #|  get() { later[1] = 1; later.length = 0; return 0; }
      #|});
      #|function mutation() {
      #|  return [Array.prototype.includes.call(later, 1), later.length];
      #|}
      #|var thrownEvents = "";
      #|var thrown = [0, 0];
      #|Object.defineProperty(thrown, "0", {
      #|  get() { thrownEvents += "a"; throw "boom"; }
      #|});
      #|Object.defineProperty(thrown, "1", {
      #|  get() { thrownEvents += "b"; return 1; }
      #|});
      #|function getterThrow() {
      #|  try { thrown.includes(1); } catch (_) {}
      #|  return thrownEvents;
      #|}
      #|var lengthReads = 0;
      #|var arrayLike = { 0: 1 };
      #|Object.defineProperty(arrayLike, "length", {
      #|  get() { lengthReads += 1; return 1; }
      #|});
      #|function lengthOnce() {
      #|  return [Array.prototype.includes.call(arrayLike, 1), lengthReads];
      #|}
    ),
  )
  expect_candidate_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "mutation",
        [],
        policy=candidate_array_includes_guardrail_policy(1000L),
      )
    }),
    [true, 0],
  )
  expect_candidate_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "getterThrow",
        [],
        policy=candidate_array_includes_guardrail_policy(1000L),
      )
    }),
    "a",
  )
  expect_candidate_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "lengthOnce",
        [],
        policy=candidate_array_includes_guardrail_policy(1000L),
      )
    }),
    [true, 1],
  )
}

///|
fn candidate_index_of_observation_guardrail_policy_961(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid candidate Array.indexOf execution policy")
  }
}

///|
fn expect_candidate_array_index_result_961(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Json,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=expected)
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "candidate Array.indexOf observes sparse traversal budget" {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.indexOf(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "missing",
        [],
        policy=candidate_index_of_observation_guardrail_policy_961(1000L),
      )
    }) {
    Ok(_) => fail("expected candidate Array.indexOf to exhaust the budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  let fresh = TestHost::new()
  fresh.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.indexOf(1); }",
  )
  json_inspect(fresh.call_json("missing", []), content=-1)
}

///|
test "candidate Array.indexOf preserves strict equality and fromIndex" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|function boundaries() {
      #|  return [
      #|    [1, 2, 3].indexOf(2),
      #|    [NaN].indexOf(NaN),
      #|    [0].indexOf(-0),
      #|    Array(1).indexOf(undefined),
      #|    [1, 2, 3].indexOf(1, 3),
      #|    [1, 2, 3].indexOf(1, -3),
      #|    [1, 2, 3].indexOf(1, undefined),
      #|    [1, 2, 3].indexOf(1, Infinity),
      #|    [1, 2, 3].indexOf(1, -Infinity)
      #|  ];
      #|}
    ),
  )
  expect_candidate_array_index_result_961(
    catch_engine_error(() => {
      engine.call_json(
        "boundaries",
        [],
        policy=candidate_index_of_observation_guardrail_policy_961(1000L),
      )
    }),
    [1, -1, 0, -1, -1, 0, 0, -1, 0],
  )
}

///|
test "candidate Array.indexOf preserves generic inherited and proxy semantics" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var proto = { 0: "found" };
      #|var inherited = Object.create(proto);
      #|inherited.length = 1;
      #|function inheritedIndex() {
      #|  return Array.prototype.indexOf.call(inherited, "found");
      #|}
      #|var events = [];
      #|var proxy = new Proxy({ 0: 1, 1: 2, length: 2 }, {
      #|  has: function(target, key) {
      #|    events.push("has:" + key);
      #|    return key === "1";
      #|  },
      #|  get: function(target, key, receiver) {
      #|    events.push("get:" + key);
      #|    return Reflect.get(target, key, receiver);
      #|  }
      #|});
      #|function proxyIndex() {
      #|  return [Array.prototype.indexOf.call(proxy, 2), events.join("|")];
      #|}
      #|var getterEvents = [];
      #|var getterThrow = [0, 1];
      #|Object.defineProperty(getterThrow, "0", {
      #|  get: function() { getterEvents.push("get:0"); throw "getter"; }
      #|});
      #|Object.defineProperty(getterThrow, "1", {
      #|  get: function() { getterEvents.push("get:1"); return 1; }
      #|});
      #|function getterAbrupt() {
      #|  try { getterThrow.indexOf(1); } catch (_) {}
      #|  return getterEvents.join("|");
      #|}
    ),
  )
  expect_candidate_array_index_result_961(
    catch_engine_error(() => {
      engine.call_json(
        "inheritedIndex",
        [],
        policy=candidate_index_of_observation_guardrail_policy_961(1000L),
      )
    }),
    0,
  )
  expect_candidate_array_index_result_961(
    catch_engine_error(() => {
      engine.call_json(
        "proxyIndex",
        [],
        policy=candidate_index_of_observation_guardrail_policy_961(1000L),
      )
    }),
    [1, "get:length|has:0|has:1|get:1"],
  )
  expect_candidate_array_index_result_961(
    catch_engine_error(() => {
      engine.call_json(
        "getterAbrupt",
        [],
        policy=candidate_index_of_observation_guardrail_policy_961(1000L),
      )
    }),
    "get:0",
  )
}

///|
test "candidate Array.indexOf faults Agent after budget exhaustion" {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.indexOf(1); } " +
    "function small() { return [1, 2, 3].indexOf(2); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "missing",
        [],
        policy=candidate_index_of_observation_guardrail_policy_961(1000L),
      )
    }) {
    Ok(_) => fail("expected candidate Array.indexOf to exhaust the budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.call_json("small", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval("function small() { return [1, 2, 3].indexOf(2); }")
  json_inspect(fresh.call_json("small", []), content=1)
}

///|
fn candidate_array_last_index_of_guardrail_policy_963(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid Array.lastIndexOf execution policy")
  }
}

///|
fn expect_candidate_array_last_index_of_result_963(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Json,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=expected)
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "candidate Array.lastIndexOf observes sparse reverse traversal budget" {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.lastIndexOf(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "missing",
        [],
        policy=candidate_array_last_index_of_guardrail_policy_963(1000L),
      )
    }) {
    Ok(_) => fail("expected candidate Array.lastIndexOf to exhaust the budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  let fresh = TestHost::new()
  fresh.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.lastIndexOf(1); }",
  )
  json_inspect(fresh.call_json("missing", []), content=-1)
}

///|
test "candidate Array.lastIndexOf preserves strict equality and fromIndex" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|function boundaries() {
      #|  return [
      #|    [1, 2, 1].lastIndexOf(1),
      #|    [1, 2, 1].lastIndexOf(1, undefined),
      #|    [1, 2, 1].lastIndexOf(1, NaN),
      #|    [1, 2, 1].lastIndexOf(1, Infinity),
      #|    [1, 2, 1].lastIndexOf(1, -Infinity),
      #|    [1, 2, 1].lastIndexOf(1, -2),
      #|    [1, 2, 1].lastIndexOf(1, 3),
      #|    [NaN].lastIndexOf(NaN),
      #|    [0].lastIndexOf(-0),
      #|    Array(1).lastIndexOf(undefined)
      #|  ];
      #|}
    ),
  )
  expect_candidate_array_last_index_of_result_963(
    catch_engine_error(() => {
      engine.call_json(
        "boundaries",
        [],
        policy=candidate_array_last_index_of_guardrail_policy_963(1000L),
      )
    }),
    [2, 0, 0, 2, -1, 0, 2, -1, 0, -1],
  )
}

///|
test "candidate Array.lastIndexOf preserves generic proxy order" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var events = [];
      #|var proxy = new Proxy({ 0: 1, 1: 2, length: 2 }, {
      #|  has: function(target, key) {
      #|    events.push("has:" + key);
      #|    return key === "1";
      #|  },
      #|  get: function(target, key, receiver) {
      #|    if (key !== "length") events.push("get:" + key);
      #|    return Reflect.get(target, key, receiver);
      #|  }
      #|});
      #|function proxyIndex() {
      #|  return [Array.prototype.lastIndexOf.call(proxy, 2), events.join("|")];
      #|}
    ),
  )
  expect_candidate_array_last_index_of_result_963(
    catch_engine_error(() => {
      engine.call_json(
        "proxyIndex",
        [],
        policy=candidate_array_last_index_of_guardrail_policy_963(1000L),
      )
    }),
    [1, "has:1|get:1"],
  )
}

///|
test "candidate Array.lastIndexOf faults Agent after budget exhaustion" {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.lastIndexOf(1); } " +
    "function small() { return [1, 2, 1].lastIndexOf(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "missing",
        [],
        policy=candidate_array_last_index_of_guardrail_policy_963(1000L),
      )
    }) {
    Ok(_) => fail("expected candidate Array.lastIndexOf to exhaust the budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.call_json("small", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval("function small() { return [1, 2, 1].lastIndexOf(1); }")
  json_inspect(fresh.call_json("small", []), content=2)
}

///|
fn candidate_issue_968_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid Array progress execution policy")
  }
}

///|
fn assert_candidate_issue_968_limit(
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
fn setup_candidate_issue_968() -> TestHost raise Error {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var sparse = Array(50000);
      #|var dense = Array(5000).fill(1);
      #|var arrayLike = { length: 50000 };
      #|function runJoin() { return sparse.join(","); }
      #|function runSlice() { return sparse.slice(0).length; }
      #|function runFill() { return sparse.slice(0, 0).concat(dense).fill(2).length; }
      #|function runReverse() { return dense.slice(0).reverse().length; }
      #|function runMapNative() { return dense.map(Number).length; }
      #|function runFromArrayLike() { return Array.from(arrayLike).length; }
      #|function runSmall() {
      #|  return [[1, 2, 3].toReversed().join(","), [1, 2, 3].with(1, 9).join(","), [1, 2, 3].map(String).join(",")];
      #|}
    ),
  )
  engine
}

///|
test "candidate residual Array methods observe logical index budget" {
  let budget = candidate_issue_968_policy(1000L)
  let cases = [
    ("runJoin", "Array.prototype.join"),
    ("runSlice", "Array.prototype.slice"),
    ("runFill", "Array.prototype.fill"),
    ("runReverse", "Array.prototype.reverse"),
    ("runMapNative", "Array.prototype.map"),
    ("runFromArrayLike", "Array.from array-like"),
  ]
  for entry in cases {
    let (fn_name, label) = entry
    let engine = setup_candidate_issue_968()
    assert_candidate_issue_968_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_candidate_issue_968()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=["3,2,1", "1,9,3", "1,2,3"])
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
fn candidate_array_complex_guardrail_policy_969(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid candidate Array guard policy")
  }
}

///|
fn expect_candidate_array_complex_guard_969(
  engine : TestHost,
  function_name : String,
) -> Unit raise Error {
  match
    catch_engine_error(() => {
      engine.call_json(
        function_name,
        [],
        policy=candidate_array_complex_guardrail_policy_969(1000L),
      )
    }) {
    Ok(_) => fail("expected candidate Array native work to fail closed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate Array complex guards reject before native work" {
  let src =
    #|var sparse = Array(100000);
    #|function sortLarge() { sparse.sort(); return 1; }
    #|function toSortLarge() { return sparse.toSorted().length; }
    #|function flattenLarge() { return sparse.flat().length; }
    #|function flatMapLarge() { return sparse.flatMap(Array).length; }
    #|var iterator = {
    #|  next: function() { return { done: true, value: 0 }; },
    #|  return: function() { return {}; }
    #|};
    #|var source = {};
    #|source[Symbol.iterator] = function() { return iterator; };
    #|function fromEmptyIterator() { return Array.from(source).length; }
  for
    function_name in [
      "sortLarge", "toSortLarge", "flattenLarge", "flatMapLarge", "fromEmptyIterator",
    ] {
    let engine = TestHost::new()
    engine.eval(src)
    expect_candidate_array_complex_guard_969(engine, function_name)
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
}

///|
test "candidate Array complex consumers preserve unbounded results" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|function results() {
      #|  return [
      #|    [3, 1, 2].sort().join(","),
      #|    [3, 1, 2].toSorted().join(","),
      #|    [1, [2, 3]].flat().join(","),
      #|    [1, 2].flatMap(function(x) { return [x]; }).join(",")
      #|  ];
      #|}
    ),
  )
  json_inspect(engine.call_json("results", []), content=[
    "1,2,3", "1,2,3", "1,2,3", "1,2",
  ])
}
