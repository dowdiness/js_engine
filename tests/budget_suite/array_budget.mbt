///|
pub fn setup_residual_array_host() -> TestHost raise Error {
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
pub fn assert_array_includes_observes_sparse_traversal_budget() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.includes(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("missing", [], policy=budget_policy(1000L))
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
pub fn assert_array_includes_preserves_samevaluezero_and_fromindex_semantics() -> Unit raise Error {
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
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("boundaries", [], policy=budget_policy(1000L))
    }),
    [true, true, true, true, false, true, true, true, false, true],
  )
}

///|
pub fn assert_array_indexof_observes_sparse_traversal_budget() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.indexOf(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("missing", [], policy=budget_policy(1000L))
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
pub fn assert_array_indexof_preserves_strict_equality_and_fromindex() -> Unit raise Error {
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
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("boundaries", [], policy=budget_policy(1000L))
    }),
    [1, -1, 0, -1, -1, 0, 0, -1, 0],
  )
}

///|
pub fn assert_array_indexof_preserves_generic_inherited_and_proxy_semantics() -> Unit raise Error {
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
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("inheritedIndex", [], policy=budget_policy(1000L))
    }),
    0,
  )
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("proxyIndex", [], policy=budget_policy(1000L))
    }),
    [1, "get:length|has:0|has:1|get:1"],
  )
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("throwingHas", [], policy=budget_policy(1000L))
    }),
    "get:length|has:0",
  )
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("getterAbrupt", [], policy=budget_policy(1000L))
    }),
    "get:0",
  )
}

///|
pub fn assert_array_indexof_faults_agent_after_budget_exhaustion() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.indexOf(1); } " +
    "function small() { return [1, 2, 3].indexOf(2); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("missing", [], policy=budget_policy(1000L))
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
pub fn assert_array_lastindexof_observes_sparse_reverse_traversal_budget() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.lastIndexOf(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("missing", [], policy=budget_policy(1000L))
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
pub fn assert_array_lastindexof_preserves_strict_equality_and_fromindex() -> Unit raise Error {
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
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("boundaries", [], policy=budget_policy(1000L))
    }),
    [2, 0, 0, 2, -1, 0, 2, -1, 0, -1],
  )
}

///|
pub fn assert_array_lastindexof_faults_agent_after_budget_exhaustion() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var sparse = Array(100000); " +
    "function missing() { return sparse.lastIndexOf(1); } " +
    "function small() { return [1, 2, 1].lastIndexOf(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("missing", [], policy=budget_policy(1000L))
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
pub fn assert_residual_array_methods_observe_logical_index_budget() -> Unit raise Error {
  let budget = budget_policy(1000L)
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
    let engine = setup_residual_array_host()
    assert_budget_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_residual_array_host()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=["3,2,1", "1,9,3", "1,2,3"])
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
pub fn assert_array_complex_consumers_preserve_unbounded_results() -> Unit raise Error {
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
pub fn assert_array_includes_snapshots_length_and_observes_indexed_effects() -> Unit raise Error {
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
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("mutation", [], policy=budget_policy(1000L))
    }),
    [true, 0],
  )
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("getterThrow", [], policy=budget_policy(1000L))
    }),
    "a",
  )
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("fromIndexThrow", [], policy=budget_policy(1000L))
    }),
    "position",
  )
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("lengthOnce", [], policy=budget_policy(1000L))
    }),
    [true, 1],
  )
}

///|
pub fn assert_array_lastindexof_preserves_inherited_proxy_and_abrupt_semantics() -> Unit raise Error {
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
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("inheritedIndex", [], policy=budget_policy(1000L))
    }),
    0,
  )
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("proxyIndex", [], policy=budget_policy(1000L))
    }),
    [1, "has:1|get:1"],
  )
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("throwingHas", [], policy=budget_policy(1000L))
    }),
    "get:length|has:1",
  )
}
