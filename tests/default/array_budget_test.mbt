///|
test "default Array.includes observes sparse traversal budget" {
  @budget_suite.assert_array_includes_observes_sparse_traversal_budget()
}

///|
test "default Array.includes preserves SameValueZero and fromIndex semantics" {
  @budget_suite.assert_array_includes_preserves_samevaluezero_and_fromindex_semantics()
}

///|
test "default Array.includes snapshots length and observes indexed effects" {
  @budget_suite.assert_array_includes_snapshots_length_and_observes_indexed_effects()
}

///|
test "default Array.indexOf observes sparse traversal budget" {
  @budget_suite.assert_array_indexof_observes_sparse_traversal_budget()
}

///|
test "default Array.indexOf preserves strict equality and fromIndex" {
  @budget_suite.assert_array_indexof_preserves_strict_equality_and_fromindex()
}

///|
test "default Array.indexOf preserves generic inherited and proxy semantics" {
  @budget_suite.assert_array_indexof_preserves_generic_inherited_and_proxy_semantics()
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
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("mutation", [], policy=budget_policy(1000L))
    }),
    [1, 0],
  )
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptyLengthSkipsFromIndex",
        [],
        policy=budget_policy(1000L),
      )
    }),
    [-1, 0],
  )
}

///|
test "default Array.indexOf faults Agent after budget exhaustion" {
  @budget_suite.assert_array_indexof_faults_agent_after_budget_exhaustion()
}

///|
test "default Array.lastIndexOf observes sparse reverse traversal budget" {
  @budget_suite.assert_array_lastindexof_observes_sparse_reverse_traversal_budget()
}

///|
test "default Array.lastIndexOf preserves strict equality and fromIndex" {
  @budget_suite.assert_array_lastindexof_preserves_strict_equality_and_fromindex()
}

///|
test "default Array.lastIndexOf preserves inherited, proxy, and abrupt semantics" {
  @budget_suite.assert_array_lastindexof_preserves_inherited_proxy_and_abrupt_semantics()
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
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json("mutation", [], policy=budget_policy(1000L))
    }),
    [0, 0],
  )
  expect_json_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptyLengthSkipsFromIndex",
        [],
        policy=budget_policy(1000L),
      )
    }),
    [-1, 0],
  )
}

///|
test "default Array.lastIndexOf faults Agent after budget exhaustion" {
  @budget_suite.assert_array_lastindexof_faults_agent_after_budget_exhaustion()
}

///|
test "default residual Array methods observe logical index budget" {
  @budget_suite.assert_residual_array_methods_observe_logical_index_budget()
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
      engine.call_json("sortLarge", [], policy=budget_policy(1000L))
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
      engine.call_json("toSortLarge", [], policy=budget_policy(1000L))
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
      engine.call_json("flattenLarge", [], policy=budget_policy(1000L))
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
      engine.call_json("flatMapLarge", [], policy=budget_policy(1000L))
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
      engine.call_json("fromEmptyIterator", [], policy=budget_policy(1000L))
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
      engine.call_json("fromWithConstructor", [], policy=budget_policy(1000L))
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
        engine.call_json(fn_name, [], policy=budget_policy(1000L))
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
      engine.call_json("flatMapWithMapper", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("expected flatMap to fail before callback calls")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=[])
}

///|
test "default Array complex consumers preserve unbounded results" {
  @budget_suite.assert_array_complex_consumers_preserve_unbounded_results()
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
  let policy = budget_policy(1000L)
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
      engine.call_json("preludeErrors", [], policy=budget_policy(1000L))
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
      engine.call_json("flattenWithSpecies", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("expected Array.flat to fail closed after species")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["species"])
}
