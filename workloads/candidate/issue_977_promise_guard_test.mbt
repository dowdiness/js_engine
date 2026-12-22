///|
fn candidate_promise_guardrail_policy_977(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid candidate Promise execution policy")
  }
}

///|
test "candidate Promise combinators fail closed before native iteration" {
  let src = "var issue977CandidateLargeArray = new Array(100000); " +
    "function issue977CandidateAllLarge() { " +
    "return Promise.all(issue977CandidateLargeArray); } " +
    "function issue977CandidateRaceLarge() { " +
    "return Promise.race(issue977CandidateLargeArray); } " +
    "function issue977CandidateAllSettledLarge() { " +
    "return Promise.allSettled(issue977CandidateLargeArray); } " +
    "function issue977CandidateAnyLarge() { " +
    "return Promise.any(issue977CandidateLargeArray); }"
  for
    function_name in [
      "issue977CandidateAllLarge", "issue977CandidateRaceLarge", "issue977CandidateAllSettledLarge",
      "issue977CandidateAnyLarge",
    ] {
    let engine = TestHost::new()
    engine.eval(src)
    match
      catch_engine_error(() => {
        engine.call_json(
          function_name,
          [],
          policy=candidate_promise_guardrail_policy_977(1000L),
        )
      }) {
      Ok(_) => fail("candidate Promise bypassed bounded execution control")
      Err(diagnostic) => {
        inspect(diagnostic.kind, content="execution-limit")
        assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
      }
    }
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
}

///|
test "candidate Promise combinators close each acquired iterator once" {
  let src = "var issue977CandidateIterable = { [Symbol.iterator]() { return { " +
    "next() { console.log('next'); return { done: true }; }, " +
    "return() { console.log('close'); return {}; } }; } }; " +
    "function issue977CandidateGuardAll() { " +
    "return Promise.all(issue977CandidateIterable); } " +
    "function issue977CandidateGuardRace() { " +
    "return Promise.race(issue977CandidateIterable); } " +
    "function issue977CandidateGuardAllSettled() { " +
    "return Promise.allSettled(issue977CandidateIterable); } " +
    "function issue977CandidateGuardAny() { " +
    "return Promise.any(issue977CandidateIterable); }"
  let mut next_calls = 0
  let mut close_calls = 0
  for
    function_name in [
      "issue977CandidateGuardAll", "issue977CandidateGuardRace", "issue977CandidateGuardAllSettled",
      "issue977CandidateGuardAny",
    ] {
    let engine = TestHost::new()
    engine.eval(src)
    match
      catch_engine_error(() => {
        engine.call_json(
          function_name,
          [],
          policy=candidate_promise_guardrail_policy_977(1000L),
        )
      }) {
      Ok(_) => fail("candidate guard must reject before the first next call")
      Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
    }
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
    for line in engine.console.take_output() {
      match line {
        "next" => next_calls += 1
        "close" => close_calls += 1
        _ => ()
      }
    }
  }
  json_inspect([next_calls, close_calls], content=[0, 4])
}
