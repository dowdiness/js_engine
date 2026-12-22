///|
test "candidate Array.includes observes sparse traversal budget" {
  @budget_suite.assert_array_includes_observes_sparse_traversal_budget()
}

///|
test "candidate Array.includes preserves SameValueZero and fromIndex semantics" {
  @budget_suite.assert_array_includes_preserves_samevaluezero_and_fromindex_semantics()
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
      engine.call_json("lengthOnce", [], policy=budget_policy(1000L))
    }),
    [true, 1],
  )
}

///|
test "candidate Array.indexOf observes sparse traversal budget" {
  @budget_suite.assert_array_indexof_observes_sparse_traversal_budget()
}

///|
test "candidate Array.indexOf preserves strict equality and fromIndex" {
  @budget_suite.assert_array_indexof_preserves_strict_equality_and_fromindex()
}

///|
test "candidate Array.indexOf preserves generic inherited and proxy semantics" {
  @budget_suite.assert_array_indexof_preserves_generic_inherited_and_proxy_semantics()
}

///|
test "candidate Array.indexOf faults Agent after budget exhaustion" {
  @budget_suite.assert_array_indexof_faults_agent_after_budget_exhaustion()
}

///|
test "candidate Array.lastIndexOf observes sparse reverse traversal budget" {
  @budget_suite.assert_array_lastindexof_observes_sparse_reverse_traversal_budget()
}

///|
test "candidate Array.lastIndexOf preserves strict equality and fromIndex" {
  @budget_suite.assert_array_lastindexof_preserves_strict_equality_and_fromindex()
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
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("proxyIndex", [], policy=budget_policy(1000L))
    }),
    [1, "has:1|get:1"],
  )
}

///|
test "candidate Array.lastIndexOf faults Agent after budget exhaustion" {
  @budget_suite.assert_array_lastindexof_faults_agent_after_budget_exhaustion()
}

///|
test "candidate residual Array methods observe logical index budget" {
  @budget_suite.assert_residual_array_methods_observe_logical_index_budget()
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
    expect_budget_guard_rejection(engine, function_name)
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
}

///|
test "candidate Array complex consumers preserve unbounded results" {
  @budget_suite.assert_array_complex_consumers_preserve_unbounded_results()
}
