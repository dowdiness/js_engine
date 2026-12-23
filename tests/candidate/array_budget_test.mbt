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
  @budget_suite.assert_array_includes_snapshots_length_and_observes_indexed_effects()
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
  @budget_suite.assert_array_lastindexof_preserves_inherited_proxy_and_abrupt_semantics()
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
