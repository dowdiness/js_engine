///|
pub fn setup_keyed_collections_host() -> TestHost raise Error {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var largeMap = new Map();
      #|var largeSet = new Set();
      #|for (var i = 0; i < 4000; i++) {
      #|  largeMap.set("k" + i, i);
      #|  largeSet.add("v" + i);
      #|}
      #|var tombstoneSet = new Set();
      #|for (var j = 0; j < 4000; j++) {
      #|  tombstoneSet.add(j);
      #|}
      #|var tombstoneIter = tombstoneSet.values();
      #|tombstoneIter.next();
      #|for (var j = 1; j < 3999; j++) {
      #|  tombstoneSet.delete(j);
      #|}
      #|function runMapForEachNative() {
      #|  largeMap.forEach(Number);
      #|  return true;
      #|}
      #|function runSetForEachNative() {
      #|  largeSet.forEach(Number);
      #|  return true;
      #|}
      #|function runSetTombstoneNext() {
      #|  return tombstoneIter.next().value;
      #|}
      #|function runSmall() {
      #|  var m = new Map();
      #|  m.set("a", 1);
      #|  var s = new Set();
      #|  s.add("x");
      #|  return [m.get("a"), m.has("a"), s.has("x")];
      #|}
    ),
  )
  engine
}

///|
pub fn assert_map_and_set_direct_entry_operations_observe_budget() -> Unit raise Error {
  let budget = budget_policy(1000L)
  let cases = [
    ("runMapForEachNative", "Map.prototype.forEach"),
    ("runSetForEachNative", "Set.prototype.forEach"),
    ("runSetTombstoneNext", "Set iterator tombstone skip"),
  ]
  for entry in cases {
    let (fn_name, label) = entry
    let engine = setup_keyed_collections_host()
    assert_budget_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_keyed_collections_host()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=[1, true, true])
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
pub fn assert_keyed_collection_guards_cover_frozen_consumers() -> Unit raise Error {
  let src =
    #|var pairSource = new Array(2000);
    #|var valueSource = new Array(2000);
    #|for (var i = 0; i < 2000; i += 1) {
    #|  pairSource[i] = [0, 0];
    #|  valueSource[i] = 0;
    #|}
    #|var largeSet = new Set(valueSource);
    #|function makeKeysIterator() {
    #|  return {
    #|    next: function() {
    #|      console.log("next");
    #|      return { done: true, value: 0 };
    #|    },
    #|    return: function() {
    #|      console.log("close");
    #|      return {};
    #|    }
    #|  };
    #|}
    #|function keys() { console.log("keys"); return makeKeysIterator(); }
    #|function has(value) { console.log("has"); return false; }
    #|var largeOther = { size: 3000, has: has, keys: keys };
    #|var emptyOther = { size: 0, has: has, keys: keys };
    #|function mapConstructLarge() { return new Map(pairSource).size; }
    #|function setConstructLarge() { return new Set(valueSource).size; }
    #|function mapGroupLarge() {
    #|  return Map.groupBy(valueSource, function(value) { return value; }).size;
    #|}
    #|function unionLarge() { return largeSet.union(largeOther).size; }
    #|function intersectionHasLarge() { return largeSet.intersection(largeOther).size; }
    #|function intersectionKeysLarge() { return largeSet.intersection(emptyOther).size; }
    #|function differenceHasLarge() { return largeSet.difference(largeOther).size; }
    #|function differenceKeysLarge() { return largeSet.difference(emptyOther).size; }
    #|function symmetricLarge() { return largeSet.symmetricDifference(largeOther).size; }
    #|function subsetLarge() { return largeSet.isSubsetOf(largeOther); }
    #|function supersetLarge() { return largeSet.isSupersetOf(emptyOther); }
    #|function disjointHasLarge() { return largeSet.isDisjointFrom(largeOther); }
    #|function disjointKeysLarge() { return largeSet.isDisjointFrom(emptyOther); }
  let mut has_calls = 0
  let mut keys_calls = 0
  let mut next_calls = 0
  let mut close_calls = 0
  for
    function_name in [
      "mapConstructLarge", "setConstructLarge", "mapGroupLarge", "unionLarge", "intersectionHasLarge",
      "intersectionKeysLarge", "differenceHasLarge", "differenceKeysLarge", "symmetricLarge",
      "subsetLarge", "supersetLarge", "disjointHasLarge", "disjointKeysLarge",
    ] {
    let engine = TestHost::new()
    engine.eval(src)
    expect_budget_guard_rejection(engine, function_name)
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
    for line in engine.console.take_output() {
      match line {
        "has" => has_calls += 1
        "keys" => keys_calls += 1
        "next" => next_calls += 1
        "close" => close_calls += 1
        _ => ()
      }
    }
  }
  json_inspect([has_calls, keys_calls, next_calls, close_calls], content=[
    0, 5, 0, 5,
  ])
  let fresh = TestHost::new()
  fresh.eval(
    "function smallKeyedReuse() { " +
    "var a = new Set([1, 2]); " +
    "return [a.union(new Set([2, 3])).size, " +
    "new Map([[1, 2]]).size, " +
    "Map.groupBy([1, 2], function(v) { return v; }).size]; " +
    "}",
  )
  json_inspect(fresh.call_json("smallKeyedReuse", []), content=[3, 1, 2])
}

///|
pub fn assert_keyed_collection_consumers_preserve_unbounded_results() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "function keyedResults() { " +
    "var a = new Set([1, 2, 3]); " +
    "return [" +
    "new Map([[1, 2], [3, 4]]).size, " +
    "new Set([1, 2, 2]).size, " +
    "Map.groupBy([1, 2, 3], function(v) { return v % 2; }).size, " +
    "a.union(new Set([3, 4])).size, " +
    "a.intersection(new Set([2, 3])).size, " +
    "a.difference(new Set([3])).size, " +
    "a.symmetricDifference(new Set([3, 4])).size, " +
    "a.isSubsetOf(new Set([1, 2, 3, 4])), " +
    "a.isSupersetOf(new Set([1, 2])), " +
    "a.isDisjointFrom(new Set([4]))]; " +
    "}",
  )
  json_inspect(engine.call_json("keyedResults", []), content=[
    2, 2, 2, 4, 2, 2, 3, true, true, true,
  ])
}
