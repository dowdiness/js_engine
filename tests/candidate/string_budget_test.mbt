///|
test "candidate String.includes observes the bounded execution budget" {
  @budget_suite.assert_string_includes_observes_the_bounded_execution_budget()
}

///|
test "candidate String.includes preserves coercion and error precedence" {
  @budget_suite.assert_string_includes_preserves_coercion_and_error_precedence()
}

///|
test "candidate String.includes preserves normal search boundaries" {
  @budget_suite.assert_string_includes_preserves_normal_search_boundaries()
}

///|
test "candidate String.includes observes a late long-needle mismatch" {
  @budget_suite.assert_string_includes_observes_a_late_long_needle_mismatch()
}

///|
test "candidate String.includes faults Agent after exhaustion" {
  @budget_suite.assert_string_includes_faults_agent_after_exhaustion()
}

///|
test "candidate String.indexOf observes the bounded execution budget" {
  @budget_suite.assert_string_indexof_observes_the_bounded_execution_budget()
}

///|
test "candidate String.indexOf preserves boundaries and UTF-16 positions" {
  @budget_suite.assert_string_indexof_preserves_boundaries_and_utf16_positions()
}

///|
test "candidate String.indexOf observes long common-prefix comparisons" {
  @budget_suite.assert_string_indexof_interrupts_long_common_prefix_comparisons()
}

///|
test "candidate String.indexOf preserves coercion order and RegExp conversion" {
  @budget_suite.assert_string_indexof_preserves_coercion_order_and_regexp_conversion()
}

///|
test "candidate String.indexOf faults Agent after exhaustion" {
  @budget_suite.assert_string_indexof_faults_agent_after_exhaustion()
}

///|
test "candidate String.lastIndexOf observes the bounded execution budget" {
  @budget_suite.assert_string_lastindexof_observes_the_bounded_execution_budget()
}

///|
test "candidate String.lastIndexOf preserves boundaries and UTF-16 positions" {
  @budget_suite.assert_string_lastindexof_preserves_boundaries_and_utf16_positions()
}

///|
test "candidate String.lastIndexOf interrupts long common-prefix comparisons" {
  @budget_suite.assert_string_lastindexof_interrupts_long_common_prefix_comparisons()
}

///|
test "candidate String.lastIndexOf preserves coercion order and reuse" {
  @budget_suite.assert_string_lastindexof_preserves_coercion_order_and_reuse()
}

///|
test "candidate String.lastIndexOf faults Agent after exhaustion" {
  @budget_suite.assert_string_lastindexof_faults_agent_after_exhaustion()
}

///|
test "candidate String.startsWith observes the bounded execution budget" {
  @budget_suite.assert_string_startswith_observes_the_bounded_execution_budget()
}

///|
test "candidate String.startsWith preserves comparison boundaries and position clamping" {
  @budget_suite.assert_string_startswith_preserves_comparison_boundaries_and_position_clamping()
}

///|
test "candidate String.startsWith preserves coercion and error precedence" {
  @budget_suite.assert_string_startswith_preserves_coercion_and_error_precedence()
}

///|
test "candidate String.startsWith completes with sufficient budget" {
  @budget_suite.assert_string_startswith_completes_with_sufficient_budget()
}

///|
test "candidate String.startsWith faults Agent after exhaustion" {
  @budget_suite.assert_string_startswith_faults_agent_after_exhaustion()
}

///|
test "candidate String.endsWith observes the bounded execution budget" {
  @budget_suite.assert_string_endswith_observes_the_bounded_execution_budget()
}

///|
test "candidate String.endsWith preserves comparison boundaries" {
  @budget_suite.assert_string_endswith_preserves_comparison_boundaries()
}

///|
test "candidate String.endsWith completes with sufficient budget" {
  @budget_suite.assert_string_endswith_completes_with_sufficient_budget()
}

///|
test "candidate String.endsWith faults Agent after exhaustion" {
  @budget_suite.assert_string_endswith_faults_agent_after_exhaustion()
}

///|
test "candidate residual String methods observe code-unit and output budget" {
  @budget_suite.assert_residual_string_methods_observe_code_unit_and_output_budget()
}

///|
test "candidate String.localeCompare fails closed before opaque comparison" {
  @budget_suite.assert_string_localecompare_fails_closed_before_opaque_comparison()
}

///|
test "candidate String.localeCompare preserves unbounded ordering" {
  @budget_suite.assert_string_localecompare_preserves_unbounded_ordering()
}

///|
test "candidate String.localeCompare preserves coercion order" {
  @budget_suite.assert_string_localecompare_preserves_coercion_order()
}

///|
test "candidate String.localeCompare faults Agent after rejection" {
  @budget_suite.assert_string_localecompare_faults_agent_after_rejection()
}

///|
test "candidate String.normalize rejects unobserved native progress" {
  @budget_suite.assert_string_normalize_rejects_unobserved_native_progress()
}
