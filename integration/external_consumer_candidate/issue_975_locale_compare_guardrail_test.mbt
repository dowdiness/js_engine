///|
fn candidate_locale_compare_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid candidate localeCompare policy")
  }
}

///|
test "candidate String.localeCompare fails closed before opaque comparison" {
  let engine = TestHost::new()
  engine.eval(
    "var localeLeft = 'a'.repeat(2000) + 'b'; " +
    "var localeRight = 'a'.repeat(2000) + 'c'; " +
    "function compareLocaleLarge() { return localeLeft.localeCompare(localeRight); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "compareLocaleLarge",
        [],
        policy=candidate_locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("candidate localeCompare must fail closed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate String.localeCompare preserves unbounded ordering" {
  let engine = TestHost::new()
  engine.eval(
    "function compareLocaleValues() { return [" +
    "'a'.localeCompare('b'), " +
    "'b'.localeCompare('a'), " +
    "'a'.localeCompare('a')" +
    "]; }",
  )
  json_inspect(engine.call_json("compareLocaleValues", []), content=[-1, 1, 0])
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
      engine.call_json(
        "compareCoercions",
        [],
        policy=candidate_locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("candidate guard must follow both conversions")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["r", "a"])
}

///|
test "candidate String.localeCompare faults Agent after rejection" {
  let engine = TestHost::new()
  engine.eval(
    "var localeLeft = 'a'.repeat(2000) + 'b'; " +
    "var localeRight = 'a'.repeat(2000) + 'c'; " +
    "function compareLocaleLarge() { return localeLeft.localeCompare(localeRight); } " +
    "function compareLocaleSmall() { return 'a'.localeCompare('b'); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "compareLocaleLarge",
        [],
        policy=candidate_locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large candidate localeCompare unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.call_json("compareLocaleSmall", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval("function compareLocaleSmall() { return 'a'.localeCompare('b'); }")
  json_inspect(fresh.call_json("compareLocaleSmall", []), content=-1)
}

///|
test "candidate String.normalize rejects unobserved native progress" {
  let engine = TestHost::new()
  engine.eval(
    "function normalizeValue() { return ('a'.repeat(2000) + '\\u0301').normalize(); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "normalizeValue",
        [],
        policy=candidate_locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("candidate normalize must fail closed")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}
