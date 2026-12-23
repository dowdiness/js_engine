///|
test "candidate general callable activations enforce stack-depth-limit without double-counting forwarding" {
  @budget_suite.assert_general_callable_activations_enforce_stack_depth_limit_without_double_counting_forwarding()
}

///|
test "candidate constructor activations enforce stack-depth-limit without double-counting forwarding" {
  @budget_suite.assert_constructor_activations_enforce_stack_depth_limit_without_double_counting_forwarding()
}

///|
test "candidate iterator and array-like traversal observes execution budget" {
  @budget_suite.assert_iterator_and_array_like_traversal_observes_execution_budget()
}
