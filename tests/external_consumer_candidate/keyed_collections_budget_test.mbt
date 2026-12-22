///|
test "candidate Map and Set direct entry operations observe budget" {
  @budget_suite.assert_map_and_set_direct_entry_operations_observe_budget()
}

///|
test "candidate keyed collection guards cover frozen consumers" {
  @budget_suite.assert_keyed_collection_guards_cover_frozen_consumers()
}

///|
test "candidate keyed collection consumers preserve unbounded results" {
  @budget_suite.assert_keyed_collection_consumers_preserve_unbounded_results()
}
