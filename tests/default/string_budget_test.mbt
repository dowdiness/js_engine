///|
test "default String.includes observes the bounded execution budget" {
  @budget_suite.assert_string_includes_observes_the_bounded_execution_budget()
}

///|
test "default String.includes preserves coercion and error precedence" {
  @budget_suite.assert_string_includes_preserves_coercion_and_error_precedence()
}

///|
test "default String.includes preserves normal search boundaries" {
  @budget_suite.assert_string_includes_preserves_normal_search_boundaries()
}

///|
test "default String.includes observes a late long-needle mismatch" {
  @budget_suite.assert_string_includes_observes_a_late_long_needle_mismatch()
}

///|
test "default String.includes faults Agent after exhaustion" {
  @budget_suite.assert_string_includes_faults_agent_after_exhaustion()
}

///|
test "default String.indexOf observes the bounded execution budget" {
  @budget_suite.assert_string_indexof_observes_the_bounded_execution_budget()
}

///|
test "default String.indexOf preserves search boundaries and UTF-16 positions" {
  @budget_suite.assert_string_indexof_preserves_boundaries_and_utf16_positions()
}

///|
test "default String.indexOf interrupts long common-prefix comparisons" {
  @budget_suite.assert_string_indexof_interrupts_long_common_prefix_comparisons()
}

///|
test "default String.indexOf completes with sufficient budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function indexOfMissing() { return large.indexOf(\"z\"); }",
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("indexOfMissing", [], policy=budget_policy(200000L))
    }),
    -1,
  )
}

///|
test "default String.indexOf preserves coercion order and RegExp conversion" {
  @budget_suite.assert_string_indexof_preserves_coercion_order_and_regexp_conversion()
}

///|
test "default String.indexOf faults Agent after exhaustion" {
  @budget_suite.assert_string_indexof_faults_agent_after_exhaustion()
}

///|
test "default String.lastIndexOf observes the bounded execution budget" {
  @budget_suite.assert_string_lastindexof_observes_the_bounded_execution_budget()
}

///|
test "default String.lastIndexOf preserves search boundaries and UTF-16 positions" {
  @budget_suite.assert_string_lastindexof_preserves_boundaries_and_utf16_positions()
}

///|
test "default String.lastIndexOf interrupts long common-prefix comparisons" {
  @budget_suite.assert_string_lastindexof_interrupts_long_common_prefix_comparisons()
}

///|
test "default String.lastIndexOf completes with sufficient budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function lastIndexOfMissing() { return large.lastIndexOf(\"z\"); }",
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("lastIndexOfMissing", [], policy=budget_policy(200000L))
    }),
    -1,
  )
}

///|
test "default String.lastIndexOf preserves coercion order and reuse" {
  @budget_suite.assert_string_lastindexof_preserves_coercion_order_and_reuse()
}

///|
test "default String.lastIndexOf faults Agent after exhaustion" {
  @budget_suite.assert_string_lastindexof_faults_agent_after_exhaustion()
}

///|
test "default String.startsWith search reaches execution limit" {
  @budget_suite.assert_string_startswith_observes_the_bounded_execution_budget()
}

///|
test "default String.startsWith preserves comparison boundaries and position clamping" {
  @budget_suite.assert_string_startswith_preserves_comparison_boundaries_and_position_clamping()
}

///|
test "default String.startsWith preserves coercion and error precedence" {
  @budget_suite.assert_string_startswith_preserves_coercion_and_error_precedence()
}

///|
test "default String.startsWith completes with sufficient budget" {
  @budget_suite.assert_string_startswith_completes_with_sufficient_budget()
}

///|
test "default String.startsWith faults Agent after exhaustion" {
  @budget_suite.assert_string_startswith_faults_agent_after_exhaustion()
}

///|
test "default String.endsWith search reaches execution limit" {
  @budget_suite.assert_string_endswith_observes_the_bounded_execution_budget()
}

///|
test "default String.endsWith preserves comparison boundaries" {
  @budget_suite.assert_string_endswith_preserves_comparison_boundaries()
}

///|
test "default String.endsWith completes with sufficient budget" {
  @budget_suite.assert_string_endswith_completes_with_sufficient_budget()
}

///|
test "default String.endsWith faults Agent after exhaustion" {
  @budget_suite.assert_string_endswith_faults_agent_after_exhaustion()
}

///|
test "default residual String methods observe code-unit and output budget" {
  @budget_suite.assert_residual_string_methods_observe_code_unit_and_output_budget()
}

///|
test "default String.localeCompare fails closed before opaque comparison" {
  @budget_suite.assert_string_localecompare_fails_closed_before_opaque_comparison()
}

///|
test "default String.localeCompare preserves unbounded ordering" {
  @budget_suite.assert_string_localecompare_preserves_unbounded_ordering()
}

///|
test "default String.localeCompare faults Agent after rejection" {
  @budget_suite.assert_string_localecompare_faults_agent_after_rejection()
}

///|
test "default String.localeCompare coerces receiver and argument before guard" {
  @budget_suite.assert_string_localecompare_preserves_coercion_order()
}

///|
test "default String.localeCompare conversion throws precede the guard" {
  let engine = TestHost::new()
  engine.eval(
    "var receiver = { toString() { throw 'receiver-conversion'; } }; " +
    "var argument = { toString() { throw 'argument-conversion'; } }; " +
    "function receiverThrows() { " +
    "return String.prototype.localeCompare.call(receiver, 'b'); } " +
    "function argumentThrows() { " +
    "return 'a'.localeCompare(argument); }",
  )
  for function_name in ["receiverThrows", "argumentThrows"] {
    match
      catch_engine_error(() => {
        engine.call_json(function_name, [], policy=budget_policy(1000L))
      }) {
      Ok(_) => fail("conversion throw must precede localeCompare guard")
      Err(diagnostic) =>
        inspect(diagnostic.kind, content="javascript-exception")
    }
  }
}

///|
test "default String.normalize rejects unobserved native progress" {
  @budget_suite.assert_string_normalize_rejects_unobserved_native_progress()
}

///|
test "default String.normalize validates form before bounded guard" {
  let engine = TestHost::new()
  engine.eval("function normalizeValue() { return 'abc'.normalize('BAD'); }")
  match
    catch_engine_error(() => {
      engine.call_json("normalizeValue", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("invalid normalize form must reject")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
}

///|
test "default String.normalize receiver coercion precedes bounded guard" {
  let engine = TestHost::new()
  engine.eval(
    "var receiver = { toString() { console.log('r'); return 'abc'; } }; " +
    "function normalizeValue() { return String.prototype.normalize.call(receiver); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("normalizeValue", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("normalize must fail closed after receiver coercion")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["r"])
}

///|
test "default String RegExp symbol protocols remain custom-dispatchable" {
  let engine = TestHost::new()
  engine.eval(
    "var custom = {}; " +
    "custom[Symbol.matchAll] = function(value) { return 'custom:' + value; }; " +
    "custom[Symbol.search] = function(value) { return 'search:' + value; }; " +
    "function customProtocols() { return [" +
    "String.prototype.matchAll.call('subject', custom), " +
    "String.prototype.search.call('subject', custom)" +
    "]; }",
  )
  json_inspect(engine.call_json("customProtocols", []), content=[
    "custom:subject", "search:subject",
  ])
}
