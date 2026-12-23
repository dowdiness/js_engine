///|
test "candidate String.repeat observes the bounded execution budget" {
  @budget_suite.assert_string_repeat_observes_the_bounded_execution_budget()
}

///|
test "candidate String.repeat preserves coercion and error precedence" {
  @budget_suite.assert_string_repeat_preserves_coercion_and_error_precedence()
}

///|
test "candidate String.repeat completes at zero and with sufficient budget" {
  @budget_suite.assert_string_repeat_preserves_normal_completion()
}

///|
test "candidate String.repeat faults Agent after exhaustion" {
  let engine = TestHost::new()
  engine.eval(
    "function largeRepeat() { return \"x\".repeat(100000); } " +
    "function smallRepeat() { return \"ab\".repeat(3); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("largeRepeat", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("large String.repeat unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.call_json("smallRepeat", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval("function smallRepeat() { return \"ab\".repeat(3); }")
  json_inspect(fresh.call_json("smallRepeat", []), content="ababab")
}
