///|
pub fn assert_promise_combinators_fail_closed_before_native_iteration() -> Unit raise Error {
  let src = "var largeArray = new Array(100000); " +
    "function allLarge() { return Promise.all(largeArray); } " +
    "function raceLarge() { return Promise.race(largeArray); } " +
    "function allSettledLarge() { " +
    "return Promise.allSettled(largeArray); } " +
    "function anyLarge() { return Promise.any(largeArray); }"
  for function_name in ["allLarge", "raceLarge", "allSettledLarge", "anyLarge"] {
    let engine = TestHost::new()
    engine.eval(src)
    match
      catch_engine_error(() => {
        engine.call_json(function_name, [], policy=budget_policy(1000L))
      }) {
      Ok(_) => fail("Promise combinator silently bypassed bounded execution")
      Err(diagnostic) => {
        inspect(diagnostic.kind, content="execution-limit")
        assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
      }
    }
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
}

///|
pub fn assert_promise_combinators_close_each_acquired_iterator_once() -> Unit raise Error {
  let src = "var guardIterable = { " +
    "[Symbol.iterator]() { return { " +
    "next() { console.log('next'); return { done: true }; }, " +
    "return() { console.log('close'); return {}; } }; } }; " +
    "function guardAll() { return Promise.all(guardIterable); } " +
    "function guardRace() { return Promise.race(guardIterable); } " +
    "function guardAllSettled() { " +
    "return Promise.allSettled(guardIterable); } " +
    "function guardAny() { return Promise.any(guardIterable); }"
  let mut next_calls = 0
  let mut close_calls = 0
  for function_name in ["guardAll", "guardRace", "guardAllSettled", "guardAny"] {
    let engine = TestHost::new()
    engine.eval(src)
    match
      catch_engine_error(() => {
        engine.call_json(function_name, [], policy=budget_policy(1000L))
      }) {
      Ok(_) => fail("Promise guard must reject before the first next call")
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
