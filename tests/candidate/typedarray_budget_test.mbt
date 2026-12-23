///|
test "candidate TypedArray methods observe logical element budget" {
  @budget_suite.assert_typedarray_methods_observe_logical_element_budget()
}

///|
test "candidate TypedArray complex guards reject before native work" {
  @budget_suite.assert_typedarray_complex_guards_reject_before_native_work()
}

///|
test "candidate TypedArray complex consumers preserve unbounded results" {
  @budget_suite.assert_typedarray_complex_consumers_preserve_unbounded_results()
}

///|
test "candidate TypedArray guards fault Agent after budget exhaustion" {
  @budget_suite.assert_typedarray_guards_fault_agent_after_budget_exhaustion()
}
