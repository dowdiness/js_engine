///|
test "candidate Promise combinators fail closed before native iteration" {
  let src = "var candidateLargeArray = new Array(100000); " +
    "function candidateAllLarge() { " +
    "return Promise.all(candidateLargeArray); } " +
    "function candidateRaceLarge() { " +
    "return Promise.race(candidateLargeArray); } " +
    "function candidateAllSettledLarge() { " +
    "return Promise.allSettled(candidateLargeArray); } " +
    "function candidateAnyLarge() { " +
    "return Promise.any(candidateLargeArray); }"
  for
    function_name in [
      "candidateAllLarge", "candidateRaceLarge", "candidateAllSettledLarge",
      "candidateAnyLarge",
    ] {
    let engine = TestHost::new()
    engine.eval(src)
    match
      catch_engine_error(() => {
        engine.call_json(
          function_name,
          [],
          policy=budget_policy(1000L),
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
  let src = "var candidateIterable = { [Symbol.iterator]() { return { " +
    "next() { console.log('next'); return { done: true }; }, " +
    "return() { console.log('close'); return {}; } }; } }; " +
    "function candidateGuardAll() { " +
    "return Promise.all(candidateIterable); } " +
    "function candidateGuardRace() { " +
    "return Promise.race(candidateIterable); } " +
    "function candidateGuardAllSettled() { " +
    "return Promise.allSettled(candidateIterable); } " +
    "function candidateGuardAny() { " +
    "return Promise.any(candidateIterable); }"
  let mut next_calls = 0
  let mut close_calls = 0
  for
    function_name in [
      "candidateGuardAll", "candidateGuardRace", "candidateGuardAllSettled",
      "candidateGuardAny",
    ] {
    let engine = TestHost::new()
    engine.eval(src)
    match
      catch_engine_error(() => {
        engine.call_json(
          function_name,
          [],
          policy=budget_policy(1000L),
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
