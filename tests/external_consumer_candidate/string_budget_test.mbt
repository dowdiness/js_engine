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
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".indexOf(\"a\"); } " +
    "function nearEndHit() { return \"abc\".indexOf(\"bc\"); } " +
    "function emptySearch() { return \"abc\".indexOf(\"\", 99); } " +
    "function impossible() { return \"abc\".indexOf(\"abcd\"); } " +
    "function regexpSearch() { return \"abc\".indexOf(/b/); } " +
    "function utf16Position() { return \"😀x\".indexOf(\"x\"); }",
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("firstHit", [], policy=budget_policy(1000L))
    }),
    0,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("nearEndHit", [], policy=budget_policy(1000L))
    }),
    1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("emptySearch", [], policy=budget_policy(1000L))
    }),
    3,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("impossible", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("regexpSearch", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("utf16Position", [], policy=budget_policy(1000L))
    }),
    2,
  )
}

///|
test "candidate String.indexOf observes long common-prefix comparisons" {
  let engine = TestHost::new()
  engine.eval(
    "var haystack = \"a\".repeat(2000) + \"b\"; " +
    "var needle = \"a\".repeat(2000) + \"c\"; " +
    "function lateMismatch() { return haystack.indexOf(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("lateMismatch", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("long candidate String.indexOf unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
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
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".lastIndexOf(\"a\"); } " +
    "function nearEndHit() { return \"abcabc\".lastIndexOf(\"bc\"); } " +
    "function emptySearch() { return \"abc\".lastIndexOf(\"\", -Infinity); } " +
    "function emptyClamped() { return \"abc\".lastIndexOf(\"\", Infinity); } " +
    "function impossible() { return \"abc\".lastIndexOf(\"abcd\"); } " +
    "function negativeStart() { return \"abc\".lastIndexOf(\"b\", -3); } " +
    "function regexpSearch() { return \"abc\".lastIndexOf(/b/); } " +
    "function utf16Position() { return \"😀x\".lastIndexOf(\"x\"); }",
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("firstHit", [], policy=budget_policy(1000L))
    }),
    0,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("nearEndHit", [], policy=budget_policy(1000L))
    }),
    4,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("emptySearch", [], policy=budget_policy(1000L))
    }),
    0,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("emptyClamped", [], policy=budget_policy(1000L))
    }),
    3,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("impossible", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("negativeStart", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("regexpSearch", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("utf16Position", [], policy=budget_policy(1000L))
    }),
    2,
  )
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
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function startsWithLateMismatch() { return large.startsWith(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "startsWithLateMismatch",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected candidate String.startsWith to exhaust the budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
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
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function endsWithLateMismatch() { return large.endsWith(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("endsWithLateMismatch", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("expected candidate String.endsWith to exhaust the budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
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
  let engine = TestHost::new()
  engine.eval(
    "var receiver = { toString() { console.log('r'); return 'a'; } }; " +
    "var argument = { toString() { console.log('a'); return 'b'; } }; " +
    "function compareCoercions() { " +
    "return String.prototype.localeCompare.call(receiver, argument); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("compareCoercions", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("candidate guard must follow both conversions")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["r", "a"])
}

///|
test "candidate String.localeCompare faults Agent after rejection" {
  @budget_suite.assert_string_localecompare_faults_agent_after_rejection()
}

///|
test "candidate String.normalize rejects unobserved native progress" {
  @budget_suite.assert_string_normalize_rejects_unobserved_native_progress()
}
