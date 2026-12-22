///|
test "default Promise.all fails closed before first iterator step" {
  let engine = TestHost::new()
  engine.eval(
    "var iterator = { " +
    "next() { console.log('next'); return { done: true }; }, " +
    "return() { console.log('close'); return {}; } }; " +
    "var iterable = { " +
    "[Symbol.iterator]() { return iterator; } }; " +
    "function promiseAllLarge() { return Promise.all(iterable); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "promiseAllLarge",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("Promise.all silently bypassed bounded execution control")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["close"])
}

///|
test "default Promise combinators fail closed before native iteration" {
  let src = "var largeArray = new Array(100000); " +
    "function allLarge() { return Promise.all(largeArray); } " +
    "function raceLarge() { return Promise.race(largeArray); } " +
    "function allSettledLarge() { " +
    "return Promise.allSettled(largeArray); } " +
    "function anyLarge() { return Promise.any(largeArray); }"
  for
    function_name in [
      "allLarge", "raceLarge", "allSettledLarge", "anyLarge",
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
test "default Promise combinators do not close iterator-step abrupt completion" {
  let engine = TestHost::new()
  engine.eval(
    "var ordinaryNextCalls = 0; " +
    "var ordinaryCloseCalls = 0; " +
    "var ordinaryEvents = []; " +
    "var ordinaryIterator = { " +
    "next() { ordinaryNextCalls += 1; throw new Error('next'); }, " +
    "return() { ordinaryCloseCalls += 1; return {}; } }; " +
    "var ordinaryIterable = { " +
    "[Symbol.iterator]() { return ordinaryIterator; } }; " +
    "function ordinaryAbrupt() { " +
    "Promise.all(ordinaryIterable).then(" +
    "() => ordinaryEvents.push('fulfilled'), " +
    "() => ordinaryEvents.push('rejected')); return 1; } " +
    "function ordinaryCounts() { " +
    "return [ordinaryNextCalls, ordinaryCloseCalls]; } " +
    "function ordinarySnapshot() { return ordinaryEvents; }",
  )
  json_inspect(engine.call_json("ordinaryAbrupt", []), content=1)
  json_inspect(engine.call_json("ordinaryCounts", []), content=[1, 0])
  inspect(engine.drain_microtasks(), content="false")
  json_inspect(engine.call_json("ordinarySnapshot", []), content=[
    "rejected",
  ])
}

///|
test "default Promise combinators close each acquired iterator once" {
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
  for
    function_name in [
      "guardAll", "guardRace", "guardAllSettled", "guardAny",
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

///|
test "default Promise combinators reject iterator abrupt completion without close" {
  let engine = TestHost::new()
  engine.eval(
    "var abruptNextCalls = 0; " +
    "var abruptCloseCalls = 0; " +
    "var abruptEvents = []; " +
    "var abruptIterable = { [Symbol.iterator]() { return { " +
    "next() { abruptNextCalls += 1; throw new Error('next'); }, " +
    "return() { abruptCloseCalls += 1; return {}; } }; } }; " +
    "function abruptAll() { Promise.all(abruptIterable).then(" +
    "() => abruptEvents.push('all-ok'), " +
    "() => abruptEvents.push('all-rejected')); return 1; } " +
    "function abruptRace() { Promise.race(abruptIterable).then(" +
    "() => abruptEvents.push('race-ok'), " +
    "() => abruptEvents.push('race-rejected')); return 1; } " +
    "function abruptAllSettled() { " +
    "Promise.allSettled(abruptIterable).then(" +
    "() => abruptEvents.push('settled-ok'), " +
    "() => abruptEvents.push('settled-rejected')); return 1; } " +
    "function abruptAny() { Promise.any(abruptIterable).then(" +
    "() => abruptEvents.push('any-ok'), " +
    "() => abruptEvents.push('any-rejected')); return 1; } " +
    "function abruptCounts() { " +
    "return [abruptNextCalls, abruptCloseCalls]; } " +
    "function abruptSnapshot() { return abruptEvents; }",
  )
  for
    function_name in [
      "abruptAll", "abruptRace", "abruptAllSettled", "abruptAny",
    ] {
    json_inspect(engine.call_json(function_name, []), content=1)
  }
  json_inspect(engine.call_json("abruptCounts", []), content=[4, 0])
  inspect(engine.drain_microtasks(), content="false")
  json_inspect(engine.call_json("abruptSnapshot", []), content=[
    "all-rejected", "race-rejected", "settled-rejected", "any-rejected",
  ])
}

///|
test "default Promise.all runs capability and iterator prelude before guard" {
  let engine = TestHost::new()
  engine.eval(
    "function preludeConstructor(executor) { " +
    "console.log('c'); return new Promise(executor); } " +
    "Object.defineProperty(preludeConstructor, 'resolve', { " +
    "configurable: true, get() { console.log('r'); " +
    "return function() {}; } }); " +
    "preludeConstructor.all = Promise.all; " +
    "var preludeIterator = {}; " +
    "Object.defineProperty(preludeIterator, 'next', { " +
    "configurable: true, get() { console.log('n'); " +
    "return function() { console.log('N'); " +
    "return { done: true }; }; } }); " +
    "Object.defineProperty(preludeIterator, 'return', { " +
    "configurable: true, get() { console.log('g'); " +
    "return function() { console.log('R'); return {}; }; } }); " +
    "var preludeIterable = {}; " +
    "Object.defineProperty(preludeIterable, Symbol.iterator, { " +
    "configurable: true, get() { console.log('i'); " +
    "return function() { console.log('I'); " +
    "return preludeIterator; }; } }); " +
    "function preludeAll() { return preludeConstructor.all(" +
    "preludeIterable); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "preludeAll",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("Promise guard must run after the iterator prelude")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=[
    "c", "r", "i", "I", "n", "g", "R",
  ])
}

///|
test "default Promise combinators preserve pre-iterator errors without close" {
  let engine = TestHost::new()
  engine.eval(
    "var preIteratorEvents = []; " +
    "var resolveIteratorGets = 0; " +
    "var nextIteratorGets = 0; " +
    "var resolveSource = {}; " +
    "Object.defineProperty(resolveSource, Symbol.iterator, { " +
    "get() { resolveIteratorGets += 1; return function() { " +
    "return { next() { return { done: true }; } }; }; } }); " +
    "function badResolveConstructor(executor) { " +
    "return new Promise(executor); } " +
    "badResolveConstructor.resolve = 1; " +
    "badResolveConstructor.all = Promise.all; " +
    "function badResolve() { " +
    "badResolveConstructor.all(resolveSource).catch(e => " +
    "preIteratorEvents.push(e instanceof TypeError ? 'resolve-type' : 'other')); " +
    "return 1; } " +
    "var badNextSource = { [Symbol.iterator]() { " +
    "return { next: 1, get return() { nextIteratorGets += 1; " +
    "return function() { return {}; }; } }; } }; " +
    "function badNext() { Promise.all(badNextSource).catch(e => " +
    "preIteratorEvents.push(e instanceof TypeError ? 'next-type' : 'other')); " +
    "return 1; } " +
    "function preIteratorSnapshot() { return preIteratorEvents; } " +
    "function preIteratorCounts() { " +
    "return [resolveIteratorGets, nextIteratorGets]; }",
  )
  json_inspect(engine.call_json("badResolve", []), content=1)
  json_inspect(engine.call_json("badNext", []), content=1)
  inspect(engine.drain_microtasks(), content="false")
  json_inspect(engine.call_json("preIteratorSnapshot", []), content=[
    "resolve-type", "next-type",
  ])
  json_inspect(engine.call_json("preIteratorCounts", []), content=[0, 0])
}

///|
test "default Promise guard preserves control failure when IteratorClose throws" {
  let engine = TestHost::new()
  engine.eval(
    "var closeThrowSource = { [Symbol.iterator]() { return { " +
    "next() { console.log('N'); return { done: true }; }, " +
    "get return() { console.log('g'); return function() { " +
    "console.log('R'); throw new Error('close'); }; } }; } }; " +
    "function closeThrow() { return Promise.all(closeThrowSource); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "closeThrow",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("IteratorClose failure must not replace execution control")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["g", "R"])
}

///|
test "default Promise combinators close on PromiseResolve and then abrupt completion" {
  let engine = TestHost::new()
  engine.eval(
    "var resolveThenEvents = []; " +
    "var resolveThenNextCalls = 0; " +
    "var resolveThenCloseCalls = 0; " +
    "function resolveThenConstructor(executor) { " +
    "return new Promise(executor); } " +
    "resolveThenConstructor.all = Promise.all; " +
    "resolveThenConstructor.race = Promise.race; " +
    "resolveThenConstructor.resolve = function(value) { " +
    "resolveThenEvents.push('resolve'); throw new Error('resolve'); }; " +
    "var resolveThenIterable = { [Symbol.iterator]() { return { " +
    "next() { resolveThenNextCalls += 1; " +
    "return { done: false, value: 1 }; }, " +
    "return() { resolveThenCloseCalls += 1; return {}; } }; } }; " +
    "function resolveAbrupt() { " +
    "resolveThenConstructor.all(resolveThenIterable).then(" +
    "undefined, () => resolveThenEvents.push('all-rejected')); return 1; } " +
    "function resolveThenSnapshot() { " +
    "return [resolveThenNextCalls, resolveThenCloseCalls, " +
    "resolveThenEvents]; }",
  )
  json_inspect(engine.call_json("resolveAbrupt", []), content=1)
  json_inspect(engine.call_json("resolveThenSnapshot", []), content=[
    1,
    1,
    ["resolve"],
  ])
  inspect(engine.drain_microtasks(), content="false")
  json_inspect(engine.call_json("resolveThenSnapshot", []), content=[
    1,
    1,
    ["resolve", "all-rejected"],
  ])

  engine.eval(
    "resolveThenConstructor.resolve = function(value) { " +
    "return { then() { resolveThenEvents.push('then'); " +
    "throw new Error('then'); } }; }; " +
    "function thenAbrupt() { " +
    "resolveThenConstructor.race(resolveThenIterable).then(" +
    "undefined, () => resolveThenEvents.push('race-rejected')); return 1; }",
  )
  json_inspect(engine.call_json("thenAbrupt", []), content=1)
  json_inspect(engine.call_json("resolveThenSnapshot", []), content=[
    2,
    2,
    ["resolve", "all-rejected", "then"],
  ])
  inspect(engine.drain_microtasks(), content="false")
  json_inspect(engine.call_json("resolveThenSnapshot", []), content=[
    2,
    2,
    ["resolve", "all-rejected", "then", "race-rejected"],
  ])
}

///|
test "default Promise combinators preserve unbounded settlement behavior" {
  let engine = TestHost::new()
  engine.eval(
    "var normalEvents = []; " +
    "function normalAll() { Promise.all([1, 2]).then(v => " +
    "normalEvents.push('all:' + v.length)); return 1; } " +
    "function normalRace() { Promise.race([1]).then(v => " +
    "normalEvents.push('race:' + v)); return 1; } " +
    "function normalAllSettled() { Promise.allSettled([1]).then(v => " +
    "normalEvents.push('settled:' + v.length)); return 1; } " +
    "function normalAny() { Promise.any([1]).then(v => " +
    "normalEvents.push('any:' + v)); return 1; } " +
    "function normalSnapshot() { return normalEvents; }",
  )
  for
    function_name in [
      "normalAll", "normalRace", "normalAllSettled", "normalAny",
    ] {
    json_inspect(engine.call_json(function_name, []), content=1)
  }
  inspect(engine.drain_microtasks(), content="false")
  json_inspect(engine.call_json("normalSnapshot", []), content=[
    "all:2", "race:1", "settled:1", "any:1",
  ])
}
