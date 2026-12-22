///|
fn default_array_includes_guardrail_policy(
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
fn expect_default_array_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Json,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=expected)
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "default Array.includes observes sparse traversal budget" {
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
        policy=default_array_includes_guardrail_policy(1000L),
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
test "default Array.includes preserves SameValueZero and fromIndex semantics" {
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
  expect_default_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "boundaries",
        [],
        policy=default_array_includes_guardrail_policy(1000L),
      )
    }),
    [true, true, true, true, false, true, true, true, false, true],
  )
}

///|
test "default Array.includes snapshots length and observes indexed effects" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var later = { length: 2, 0: 0, 1: 0 };
      #|Object.defineProperty(later, "0", {
      #|  get() { later[1] = 1; later.length = 0; return 0; }
      #|});
      #|function mutation() { return [Array.prototype.includes.call(later, 1), later.length]; }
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
      #|function lengthOnce() { return [Array.prototype.includes.call(arrayLike, 1), lengthReads]; }
      #|function fromIndexThrow() {
      #|  var position = { valueOf() { throw "position"; } };
      #|  try { [1].includes(1, position); } catch (error) { return error; }
      #|  return "missing";
      #|}
    ),
  )
  expect_default_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "mutation",
        [],
        policy=default_array_includes_guardrail_policy(1000L),
      )
    }),
    [true, 0],
  )
  expect_default_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "getterThrow",
        [],
        policy=default_array_includes_guardrail_policy(1000L),
      )
    }),
    "a",
  )
  expect_default_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "fromIndexThrow",
        [],
        policy=default_array_includes_guardrail_policy(1000L),
      )
    }),
    "position",
  )
  expect_default_array_result(
    catch_engine_error(() => {
      engine.call_json(
        "lengthOnce",
        [],
        policy=default_array_includes_guardrail_policy(1000L),
      )
    }),
    [true, 1],
  )
}

///|
fn index_of_observation_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid Array.indexOf execution policy")
  }
}

///|
test "default Array.indexOf observes sparse traversal budget" {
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
        policy=index_of_observation_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.indexOf to exhaust the execution budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
fn expect_default_array_index_result_961(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Json,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=expected)
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "default Array.indexOf preserves strict equality and fromIndex" {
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
  expect_default_array_index_result_961(
    catch_engine_error(() => {
      engine.call_json(
        "boundaries",
        [],
        policy=index_of_observation_guardrail_policy(1000L),
      )
    }),
    [1, -1, 0, -1, -1, 0, 0, -1, 0],
  )
}

///|
test "default Array.indexOf preserves generic inherited and proxy semantics" {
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
      #|var throwingEvents = [];
      #|var throwing = new Proxy({ length: 2 }, {
      #|  has: function(target, key) {
      #|    throwingEvents.push("has:" + key);
      #|    throw "boom";
      #|  },
      #|  get: function(target, key, receiver) {
      #|    throwingEvents.push("get:" + key);
      #|    return Reflect.get(target, key, receiver);
      #|  }
      #|});
      #|function throwingHas() {
      #|  try { Array.prototype.indexOf.call(throwing, 1); } catch (_) {}
      #|  return throwingEvents.join("|");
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
  expect_default_array_index_result_961(
    catch_engine_error(() => {
      engine.call_json(
        "inheritedIndex",
        [],
        policy=index_of_observation_guardrail_policy(1000L),
      )
    }),
    0,
  )
  expect_default_array_index_result_961(
    catch_engine_error(() => {
      engine.call_json(
        "proxyIndex",
        [],
        policy=index_of_observation_guardrail_policy(1000L),
      )
    }),
    [1, "get:length|has:0|has:1|get:1"],
  )
  expect_default_array_index_result_961(
    catch_engine_error(() => {
      engine.call_json(
        "throwingHas",
        [],
        policy=index_of_observation_guardrail_policy(1000L),
      )
    }),
    "get:length|has:0",
  )
  expect_default_array_index_result_961(
    catch_engine_error(() => {
      engine.call_json(
        "getterAbrupt",
        [],
        policy=index_of_observation_guardrail_policy(1000L),
      )
    }),
    "get:0",
  )
}

///|
test "default Array.indexOf snapshots length and preserves mutation" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var later = { length: 2, 0: 0, 1: 0 };
      #|Object.defineProperty(later, "0", {
      #|  get: function() { later[1] = 1; later.length = 0; return 0; }
      #|});
      #|function mutation() {
      #|  return [Array.prototype.indexOf.call(later, 1), later.length];
      #|}
      #|var fromCalls = 0;
      #|var fromIndex = { valueOf: function() { fromCalls += 1; return 0; } };
      #|function emptyLengthSkipsFromIndex() {
      #|  return [Array.prototype.indexOf.call([], 1, fromIndex), fromCalls];
      #|}
    ),
  )
  expect_default_array_index_result_961(
    catch_engine_error(() => {
      engine.call_json(
        "mutation",
        [],
        policy=index_of_observation_guardrail_policy(1000L),
      )
    }),
    [1, 0],
  )
  expect_default_array_index_result_961(
    catch_engine_error(() => {
      engine.call_json(
        "emptyLengthSkipsFromIndex",
        [],
        policy=index_of_observation_guardrail_policy(1000L),
      )
    }),
    [-1, 0],
  )
}

///|
test "default Array.indexOf faults Agent after budget exhaustion" {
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
        policy=index_of_observation_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.indexOf to exhaust the execution budget")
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
fn array_last_index_of_guardrail_policy_963(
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
fn expect_array_last_index_of_result_963(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Json,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=expected)
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "default Array.lastIndexOf observes sparse reverse traversal budget" {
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
        policy=array_last_index_of_guardrail_policy_963(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.lastIndexOf to exhaust the execution budget")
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
test "default Array.lastIndexOf preserves strict equality and fromIndex" {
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
  expect_array_last_index_of_result_963(
    catch_engine_error(() => {
      engine.call_json(
        "boundaries",
        [],
        policy=array_last_index_of_guardrail_policy_963(1000L),
      )
    }),
    [2, 0, 0, 2, -1, 0, 2, -1, 0, -1],
  )
}

///|
test "default Array.lastIndexOf preserves inherited, proxy, and abrupt semantics" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var proto = { 0: "found" };
      #|var inherited = Object.create(proto);
      #|inherited.length = 1;
      #|function inheritedIndex() {
      #|  return Array.prototype.lastIndexOf.call(inherited, "found");
      #|}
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
      #|var throwingEvents = [];
      #|var throwing = new Proxy({ length: 2 }, {
      #|  has: function(target, key) {
      #|    throwingEvents.push("has:" + key);
      #|    throw "boom";
      #|  },
      #|  get: function(target, key, receiver) {
      #|    throwingEvents.push("get:" + key);
      #|    return Reflect.get(target, key, receiver);
      #|  }
      #|});
      #|function throwingHas() {
      #|  try { Array.prototype.lastIndexOf.call(throwing, 1); } catch (_) {}
      #|  return throwingEvents.join("|");
      #|}
    ),
  )
  expect_array_last_index_of_result_963(
    catch_engine_error(() => {
      engine.call_json(
        "inheritedIndex",
        [],
        policy=array_last_index_of_guardrail_policy_963(1000L),
      )
    }),
    0,
  )
  expect_array_last_index_of_result_963(
    catch_engine_error(() => {
      engine.call_json(
        "proxyIndex",
        [],
        policy=array_last_index_of_guardrail_policy_963(1000L),
      )
    }),
    [1, "has:1|get:1"],
  )
  expect_array_last_index_of_result_963(
    catch_engine_error(() => {
      engine.call_json(
        "throwingHas",
        [],
        policy=array_last_index_of_guardrail_policy_963(1000L),
      )
    }),
    "get:length|has:1",
  )
}

///|
test "default Array.lastIndexOf snapshots length and preserves mutation" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var later = { length: 2, 0: 0, 1: 0 };
      #|Object.defineProperty(later, "1", {
      #|  get: function() { later[0] = 1; later.length = 0; return 0; }
      #|});
      #|function mutation() {
      #|  return [Array.prototype.lastIndexOf.call(later, 1), later.length];
      #|}
      #|var fromCalls = 0;
      #|var fromIndex = { valueOf: function() { fromCalls += 1; return 0; } };
      #|function emptyLengthSkipsFromIndex() {
      #|  return [Array.prototype.lastIndexOf.call([], 1, fromIndex), fromCalls];
      #|}
    ),
  )
  expect_array_last_index_of_result_963(
    catch_engine_error(() => {
      engine.call_json(
        "mutation",
        [],
        policy=array_last_index_of_guardrail_policy_963(1000L),
      )
    }),
    [0, 0],
  )
  expect_array_last_index_of_result_963(
    catch_engine_error(() => {
      engine.call_json(
        "emptyLengthSkipsFromIndex",
        [],
        policy=array_last_index_of_guardrail_policy_963(1000L),
      )
    }),
    [-1, 0],
  )
}

///|
test "default Array.lastIndexOf faults Agent after budget exhaustion" {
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
        policy=array_last_index_of_guardrail_policy_963(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.lastIndexOf to exhaust the execution budget")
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
fn default_issue_968_policy(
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
fn assert_default_issue_968_limit(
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
fn setup_issue_968() -> TestHost raise Error {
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
test "default residual Array methods observe logical index budget" {
  let budget = default_issue_968_policy(1000L)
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
    let engine = setup_issue_968()
    assert_default_issue_968_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_issue_968()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=["3,2,1", "1,9,3", "1,2,3"])
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
fn array_complex_guardrail_policy_969(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid Array complex execution policy")
  }
}

///|
test "default Array.sort rejects unobserved collection progress" {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function sortLarge() { sparse.sort(); return 1; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "sortLarge",
        [],
        policy=array_complex_guardrail_policy_969(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.sort to fail closed before collection")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}

///|
test "default Array.toSorted rejects unobserved collection progress" {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function toSortLarge() { return sparse.toSorted().length; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "toSortLarge",
        [],
        policy=array_complex_guardrail_policy_969(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.toSorted to fail closed before collection")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}

///|
test "default Array.flat rejects unobserved collection progress" {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function flattenLarge() { return sparse.flat().length; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "flattenLarge",
        [],
        policy=array_complex_guardrail_policy_969(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.flat to fail closed before collection")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}

///|
test "default Array.flatMap rejects unobserved collection progress" {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function flatMapLarge() { return sparse.flatMap(Array).length; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "flatMapLarge",
        [],
        policy=array_complex_guardrail_policy_969(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.flatMap to fail closed before collection")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}

///|
test "default Array.from rejects before the first iterator step" {
  let engine = TestHost::new()
  engine.eval(
    (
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
      #|function fromEmptyIterator() { return Array.from(source).length; }
    ),
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "fromEmptyIterator",
        [],
        policy=array_complex_guardrail_policy_969(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.from to fail closed before IteratorStep")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["close"])
}

///|
test "default Array.from keeps constructor and iterator acquisition effects" {
  let engine = TestHost::new()
  engine.eval(
    (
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
      #|function Factory() { console.log("ctor"); return []; }
      #|function fromWithConstructor() {
      #|  return Array.from.call(Factory, source).length;
      #|}
    ),
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "fromWithConstructor",
        [],
        policy=array_complex_guardrail_policy_969(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.from to fail closed before IteratorStep")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["ctor", "close"])
}

///|
test "default Array ordering guards precede comparator calls" {
  let src =
    #|var sparse = Array(100000);
    #|function compare(a, b) { console.log("cmp"); return a - b; }
    #|function sortWithCompare() { sparse.sort(compare); return 1; }
    #|function toSortWithCompare() { return sparse.toSorted(compare).length; }
  for fn_name in ["sortWithCompare", "toSortWithCompare"] {
    let engine = TestHost::new()
    engine.eval(src)
    match
      catch_engine_error(() => {
        engine.call_json(
          fn_name,
          [],
          policy=array_complex_guardrail_policy_969(1000L),
        )
      }) {
      Ok(_) => fail("expected " + fn_name + " to fail before comparator calls")
      Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
    }
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
    json_inspect(engine.console.take_output(), content=[])
  }
}

///|
test "default Array.flatMap guard precedes callback and source Get" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var sparse = Array(100000);
      #|function mapper(value) { console.log("map"); return [value]; }
      #|function flatMapWithMapper() { return sparse.flatMap(mapper).length; }
    ),
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "flatMapWithMapper",
        [],
        policy=array_complex_guardrail_policy_969(1000L),
      )
    }) {
    Ok(_) => fail("expected flatMap to fail before callback calls")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=[])
}

///|
test "default Array complex consumers preserve unbounded results" {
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

///|
test "default Array complex consumers keep zero-length fast returns" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|function emptyResults() {
      #|  return [
      #|    [].sort().length,
      #|    [].toSorted().length,
      #|    [].flat().length,
      #|    [].flatMap(Array).length
      #|  ];
      #|}
    ),
  )
  let policy = array_complex_guardrail_policy_969(1000L)
  match
    catch_engine_error(() => engine.call_json("emptyResults", [], policy~)) {
    Ok(value) => json_inspect(value, content=[0, 0, 0, 0])
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "default Array complex guards preserve prelude error precedence" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var source = [1, 2];
      #|var depth = { valueOf: function() { throw "depth"; } };
      #|var iteratorLookups = 0;
      #|var iterable = {};
      #|Object.defineProperty(iterable, Symbol.iterator, {
      #|  get: function() { iteratorLookups += 1; return 1; }
      #|});
      #|function preludeErrors() {
      #|  var sortError = "";
      #|  var sortedError = "";
      #|  var flatError = "";
      #|  var flatMapError = "";
      #|  var fromError = "";
      #|  try { source.sort(1); } catch (e) { sortError = e.name; }
      #|  try { source.toSorted(1); } catch (e) { sortedError = e.name; }
      #|  try { source.flat(depth); } catch (e) { flatError = e; }
      #|  try { source.flatMap(1); } catch (e) { flatMapError = e.name; }
      #|  try { Array.from(iterable, 1); } catch (e) { fromError = e.name; }
      #|  return [sortError, sortedError, flatError, flatMapError, fromError,
      #|    iteratorLookups];
      #|}
    ),
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "preludeErrors",
        [],
        policy=array_complex_guardrail_policy_969(1000L),
      )
    }) {
    Ok(value) =>
      json_inspect(value, content=[
        "TypeError", "TypeError", "depth", "TypeError", "TypeError", 0,
      ])
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "default Array.flat snapshots generic length once" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var lengthReads = 0;
      #|var arrayLike = { 0: [1, 2] };
      #|Object.defineProperty(arrayLike, "length", {
      #|  get: function() { lengthReads += 1; return 1; }
      #|});
      #|function flattenLike() {
      #|  return [Array.prototype.flat.call(arrayLike).join(","), lengthReads];
      #|}
    ),
  )
  json_inspect(engine.call_json("flattenLike", []), content=["1,2", 1])
}

///|
test "default Array.flat retains species effects before the guard" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var source = Array(100000);
      #|function Species() { console.log("species"); return []; }
      #|var constructor = {};
      #|constructor[Symbol.species] = Species;
      #|source.constructor = constructor;
      #|function flattenWithSpecies() { return source.flat().length; }
    ),
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "flattenWithSpecies",
        [],
        policy=array_complex_guardrail_policy_969(1000L),
      )
    }) {
    Ok(_) => fail("expected Array.flat to fail closed after species")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["species"])
}
