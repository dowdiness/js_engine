///|
test "default Map and Set direct entry operations observe budget" {
  @budget_suite.assert_map_and_set_direct_entry_operations_observe_budget()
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
      engine.call_json("constructLarge", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("expected Map constructor to fail closed before iteration")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}

///|
test "default keyed collection guards cover frozen consumers" {
  @budget_suite.assert_keyed_collection_guards_cover_frozen_consumers()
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
    expect_budget_guard_rejection(engine, function_name)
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
  @budget_suite.assert_keyed_collection_consumers_preserve_unbounded_results()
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
