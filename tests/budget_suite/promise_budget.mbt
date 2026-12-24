///|
pub fn assert_promise_combinators_exhaust_bounded_budget() -> Unit raise Error {
  let src = "var largeArray = new Array(100000); " +
    "function allLarge() { return Promise.all(largeArray); } " +
    "function raceLarge() { return Promise.race(largeArray); } " +
    "function allSettledLarge() { " +
    "return Promise.allSettled(largeArray); } " +
    "function anyLarge() { return Promise.any(largeArray); }"
  for function_name in ["allLarge", "raceLarge", "allSettledLarge", "anyLarge"] {
    let engine = TestHost::new()
    engine.eval(src)
    guard catch_engine_error(() => {
        engine.call_json(function_name, [], policy=budget_policy(1000L))
      })
      is Err(diagnostic) else {
      fail("Promise combinator silently bypassed bounded execution")
    }
    inspect(diagnostic.kind, content="execution-limit")
    assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::Present)
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
}

///|
pub fn assert_promise_combinators_complete_finite_iterables() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var finiteEvents = []; " +
    "function finiteAll() { Promise.all([1, 2]).then(v => " +
    "finiteEvents.push('all:' + v.join(','))); return 1; } " +
    "function finiteRace() { Promise.race([10, 20]).then(v => " +
    "finiteEvents.push('race:' + v)); return 1; } " +
    "function finiteAllSettled() { Promise.allSettled([1, 2]).then(v => " +
    "finiteEvents.push('settled:' + v.length)); return 1; } " +
    "function finiteAny() { Promise.any([7, 8]).then(v => " +
    "finiteEvents.push('any:' + v)); return 1; } " +
    "function finiteSnapshot() { return finiteEvents; }",
  )
  for
    function_name in [
      "finiteAll", "finiteRace", "finiteAllSettled", "finiteAny",
    ] {
    json_inspect(
      engine.call_json(function_name, [], policy=budget_policy(1000L)),
      content=1,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Available)
  }
  inspect(engine.drain_microtasks(), content="false")
  json_inspect(engine.call_json("finiteSnapshot", []), content=[
    "all:1,2", "race:10", "settled:2", "any:7",
  ])
}

///|
pub fn assert_promise_combinators_close_each_acquired_iterator_once() -> Unit raise Error {
  let src = "function blowStack(n) { " +
    "return n > 0 ? blowStack(n - 1) : 1; } " +
    "function stackCtor(executor) { return new Promise(executor); } " +
    "stackCtor.resolve = function() { return blowStack(20); }; " +
    "stackCtor.all = Promise.all; " +
    "stackCtor.race = Promise.race; " +
    "stackCtor.allSettled = Promise.allSettled; " +
    "stackCtor.any = Promise.any; " +
    "var guardIterable = { " +
    "[Symbol.iterator]() { return { " +
    "next() { return { done: false, value: 1 }; }, " +
    "return() { console.log('close'); return {}; } }; } }; " +
    "function guardAll() { return stackCtor.all(guardIterable); } " +
    "function guardRace() { return stackCtor.race(guardIterable); } " +
    "function guardAllSettled() { " +
    "return stackCtor.allSettled(guardIterable); } " +
    "function guardAny() { return stackCtor.any(guardIterable); }"
  let mut close_calls = 0
  for function_name in ["guardAll", "guardRace", "guardAllSettled", "guardAny"] {
    let engine = TestHost::new()
    engine.eval(src)
    guard catch_engine_error(() => {
        engine.call_json(
          function_name,
          [],
          policy=budget_policy(1000L, stack_depth_limit=12L),
        )
      })
      is Err(diagnostic) else {
      fail("Promise guard must re-raise stack-depth-limit")
    }
    inspect(diagnostic.kind, content="stack-depth-limit")
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
    for line in engine.console.take_output() {
      if line == "close" {
        close_calls += 1
      }
    }
  }
  json_inspect(close_calls, content=4)
}
