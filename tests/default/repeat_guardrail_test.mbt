///|
test "default String.repeat observes the bounded execution budget" {
  @budget_suite.assert_string_repeat_observes_the_bounded_execution_budget()
}

///|
test "default String.repeat preserves coercion and error precedence" {
  @budget_suite.assert_string_repeat_preserves_coercion_and_error_precedence()
}

///|
test "default String.repeat preserves normal completion" {
  @budget_suite.assert_string_repeat_preserves_normal_completion()
}
