///|
fn default_issue_972_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid Map/Set progress execution policy")
  }
}

///|
fn assert_default_issue_972_limit(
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
fn setup_issue_972() -> TestHost raise Error {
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
test "default Map and Set direct entry operations observe budget" {
  let budget = default_issue_972_policy(1000L)
  let cases = [
    ("runMapForEachNative", "Map.prototype.forEach"),
    ("runSetForEachNative", "Set.prototype.forEach"),
    ("runSetTombstoneNext", "Set iterator tombstone skip"),
  ]
  for entry in cases {
    let (fn_name, label) = entry
    let engine = setup_issue_972()
    assert_default_issue_972_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_issue_972()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=[1, true, true])
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
fn keyed_collection_guardrail_policy_973(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid keyed-collection guard policy")
  }
}

///|
test "default Map constructor rejects unobserved iterable progress" {
  let engine = TestHost::new()
  engine.eval(
    "var source = new Array(2000); " +
    "for (var i = 0; i < source.length; i += 1) source[i] = [0, 0]; " +
    "function constructLarge() { return new Map(source).size; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "constructLarge",
        [],
        policy=keyed_collection_guardrail_policy_973(1000L),
      )
    }) {
    Ok(_) => fail("expected Map constructor to fail closed before iteration")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}

///|
fn expect_keyed_collection_guard_973(
  engine : TestHost,
  function_name : String,
) -> Unit raise Error {
  match
    catch_engine_error(() => {
      engine.call_json(
        function_name,
        [],
        policy=keyed_collection_guardrail_policy_973(1000L),
      )
    }) {
    Ok(_) => fail("expected keyed collection native work to fail closed")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}

///|
test "default keyed collection guards cover frozen consumers" {
  let src =
    #|var pairSource = new Array(2000);
    #|var valueSource = new Array(2000);
    #|for (var i = 0; i < 2000; i += 1) {
    #|  pairSource[i] = [0, 0];
    #|  valueSource[i] = 0;
    #|}
    #|var groupSource = valueSource;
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
    #|  return Map.groupBy(groupSource, function(value) { return value; }).size;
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
    expect_keyed_collection_guard_973(engine, function_name)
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
}

///|
test "default keyed collection guards preserve prelude and fault Agent" {
  let src =
    #|var iterable = {};
    #|Object.defineProperty(iterable, Symbol.iterator, {
    #|  get: function() {
    #|    return function() {
    #|      return {
    #|        next: function() {
    #|          console.log("next");
    #|          return { done: true, value: 0 };
    #|        },
    #|        return: function() {
    #|          console.log("return");
    #|          return {};
    #|        }
    #|      };
    #|    };
    #|  }
    #|});
    #|function mapConstructIterator() { return new Map(iterable).size; }
    #|function setConstructIterator() { return new Set(iterable).size; }
    #|function mapGroupIterator() {
    #|  return Map.groupBy(iterable, function(value) { return value; }).size;
    #|}
    #|function invalidGroupCallback() {
    #|  try { Map.groupBy(iterable, {}); return "no-error"; }
    #|  catch (error) { return error.name; }
    #|}
    #|function invalidSetRecord() {
    #|  try { new Set([1]).union({ size: -1, has: function() {}, keys: function() {} }); }
    #|  catch (error) { return error.name; }
    #|  return "no-error";
    #|}
  let mut iterator_next = 0
  let mut iterator_return = 0
  for
    function_name in [
      "mapConstructIterator", "setConstructIterator", "mapGroupIterator",
    ] {
    let engine = TestHost::new()
    engine.eval(src)
    expect_keyed_collection_guard_973(engine, function_name)
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
    for line in engine.console.take_output() {
      match line {
        "next" => iterator_next += 1
        "return" => iterator_return += 1
        _ => ()
      }
    }
  }
  json_inspect([iterator_next, iterator_return], content=[0, 3])
  let fresh = TestHost::new()
  fresh.eval(src)
  json_inspect(fresh.call_json("invalidGroupCallback", []), content="TypeError")
  json_inspect(fresh.call_json("invalidSetRecord", []), content="RangeError")
  fresh.eval(
    "function smallKeyedReuse() { " +
    "var a = new Set([1, 2]); " +
    "return [a.union(new Set([2, 3])).size, " +
    "new Map([[1, 2]]).size, Map.groupBy([1, 2], function(v) { return v; }).size]; " +
    "}",
  )
  json_inspect(fresh.call_json("smallKeyedReuse", []), content=[3, 1, 2])
}

///|
test "default keyed collection consumers preserve unbounded results" {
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

///|
test "default keyed collection prelude and empty decisions precede guards" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var badIterable = {};
      #|badIterable[Symbol.iterator] = 1;
      #|var badKeys = { size: 1, has: function() {}, keys: 1 };
      #|var largeOther = { size: 3000, has: function() { return false; },
      #|  keys: function() { return { next: function() { return { done: true }; } }; } };
      #|function invalidMapIterable() {
      #|  try { new Map(badIterable); return "no-error"; }
      #|  catch (error) { return error.name; }
      #|}
      #|function invalidSetReceiver() {
      #|  try { Set.prototype.union.call({}, largeOther); return "no-error"; }
      #|  catch (error) { return error.name; }
      #|}
      #|function invalidKeysProtocol() {
      #|  try { new Set([1]).union(badKeys); return "no-error"; }
      #|  catch (error) { return error.name; }
      #|}
      #|function emptyDecisions() {
      #|  var empty = new Set();
      #|  return [
      #|    empty.intersection(largeOther).size,
      #|    empty.difference(largeOther).size,
      #|    empty.isSubsetOf(largeOther),
      #|    empty.isDisjointFrom(largeOther)
      #|  ];
      #|}
    ),
  )
  json_inspect(engine.call_json("invalidMapIterable", []), content="TypeError")
  json_inspect(engine.call_json("invalidSetReceiver", []), content="TypeError")
  json_inspect(engine.call_json("invalidKeysProtocol", []), content="TypeError")
  json_inspect(engine.call_json("emptyDecisions", []), content=[
    0, 0, true, true,
  ])
}
