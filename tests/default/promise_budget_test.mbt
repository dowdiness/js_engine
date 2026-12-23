///|
test "default Promise.all stops mid-iteration on bounded budget without bypassing step limit on close" {
  let src = "var stepCount = 0; " +
    "var iterator = { " +
    "next() { stepCount += 1; console.log('step:' + stepCount); " +
    "return { done: false, value: stepCount }; }, " +
    "return() { console.log('close'); return {}; } }; " +
    "var iterable = { " +
    "[Symbol.iterator]() { return iterator; } }; " +
    "function promiseAllLarge() { return Promise.all(iterable); }"
  fn run_with_budget(budget : Int64) -> Array[String] raise Error {
    let engine = TestHost::new()
    engine.eval(src)
    guard catch_engine_error(() => {
        engine.call_json("promiseAllLarge", [], policy=budget_policy(budget))
      })
      is Err(diagnostic) else {
      fail("Promise.all silently bypassed bounded execution control")
    }
    inspect(diagnostic.kind, content="execution-limit")
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
    let output = engine.console.take_output()
    assert_true(!output.contains("close"))
    output
  }
  let out_50 = run_with_budget(50L)
  let out_100 = run_with_budget(100L)
  assert_true(out_50.length() > 0 && out_50.length() < 50)
  assert_true(out_100.length() > out_50.length() && out_100.length() < 100)
}

///|
test "default Promise combinators exhaust bounded budget during native iteration" {
  @budget_suite.assert_promise_combinators_exhaust_bounded_budget()
}

///|
test "default Promise combinators complete finite iterables within bounded budget" {
  @budget_suite.assert_promise_combinators_complete_finite_iterables()
}

///|
test "default Promise combinators handle empty iterables within bounded budget" {
  let engine = TestHost::new()
  engine.eval(
    "var emptyEvents = []; " +
    "function emptyAll() { Promise.all([]).then(v => " +
    "emptyEvents.push('all:' + v.length)); return 1; } " +
    "function emptyRace() { Promise.race([]).then(() => " +
    "emptyEvents.push('race-settled')); return 1; } " +
    "function emptyAllSettled() { Promise.allSettled([]).then(v => " +
    "emptyEvents.push('settled:' + v.length)); return 1; } " +
    "function emptyAny() { Promise.any([]).catch(e => " +
    "emptyEvents.push('any:' + e.name)); return 1; } " +
    "function emptySnapshot() { return emptyEvents; }",
  )
  for function_name in ["emptyAll", "emptyRace", "emptyAllSettled", "emptyAny"] {
    json_inspect(
      engine.call_json(function_name, [], policy=budget_policy(1000L)),
      content=1,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Available)
  }
  inspect(engine.drain_microtasks(), content="false")
  json_inspect(engine.call_json("emptySnapshot", []), content=[
    "all:0", "settled:0", "any:AggregateError",
  ])
}

///|
test "default Promise combinator budget scales monotonically with iterable length" {
  let small_engine = TestHost::new()
  small_engine.eval(
    "var smallArr = new Array(8); " +
    "function runSmall() { Promise.all(smallArr); return 1; }",
  )
  json_inspect(
    small_engine.call_json("runSmall", [], policy=budget_policy(150L)),
    content=1,
  )
  assert_eq(small_engine.agent.state(), @js_engine.AgentState::Available)

  let larger_engine = TestHost::new()
  larger_engine.eval(
    "var largerArr = new Array(64); " +
    "function runLarger() { Promise.all(largerArr); return 1; }",
  )
  guard catch_engine_error(() => {
      larger_engine.call_json("runLarger", [], policy=budget_policy(150L))
    })
    is Err(diagnostic) else {
    fail("larger array must exhaust the same bounded step budget")
  }
  inspect(diagnostic.kind, content="execution-limit")
  assert_eq(larger_engine.agent.state(), @js_engine.AgentState::Faulted)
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
  json_inspect(engine.call_json("ordinarySnapshot", []), content=["rejected"])
}

///|
test "default Promise combinators close each acquired iterator once" {
  @budget_suite.assert_promise_combinators_close_each_acquired_iterator_once()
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
test "default Promise.all runs capability and iterator prelude before iteration exhaustion" {
  let engine = TestHost::new()
  engine.eval(
    "var preludeLoggedNext = false; " +
    "function preludeConstructor(executor) { " +
    "console.log('c'); return new Promise(executor); } " +
    "Object.defineProperty(preludeConstructor, 'resolve', { " +
    "configurable: true, get() { console.log('r'); " +
    "return function(v) { return Promise.resolve(v); }; } }); " +
    "preludeConstructor.all = Promise.all; " +
    "var preludeIterator = {}; " +
    "Object.defineProperty(preludeIterator, 'next', { " +
    "configurable: true, get() { console.log('n'); " +
    "return function() { if (!preludeLoggedNext) { " +
    "preludeLoggedNext = true; console.log('N'); } " +
    "return { done: false, value: 1 }; }; } }); " +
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
  guard catch_engine_error(() => {
      engine.call_json("preludeAll", [], policy=budget_policy(100L))
    })
    is Err(diagnostic) else {
    fail("Promise combinator must exhaust on infinite iterable")
  }
  inspect(diagnostic.kind, content="execution-limit")
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=[
    "c", "r", "i", "I", "n", "N",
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
    "function closeBlow(n) { return n > 0 ? closeBlow(n - 1) : 1; } " +
    "function closeCtor(executor) { return new Promise(executor); } " +
    "closeCtor.resolve = function() { return closeBlow(20); }; " +
    "closeCtor.all = Promise.all; " +
    "var closeThrowSource = { [Symbol.iterator]() { return { " +
    "next() { return { done: false, value: 1 }; }, " +
    "get return() { console.log('g'); return function() { " +
    "console.log('R'); throw new Error('close'); }; } }; } }; " +
    "function closeThrow() { return closeCtor.all(closeThrowSource); }",
  )
  guard catch_engine_error(() => {
      engine.call_json(
        "closeThrow",
        [],
        policy=budget_policy(1000L, stack_depth_limit=12L),
      )
    })
    is Err(diagnostic) else {
    fail("IteratorClose failure must not replace execution control")
  }
  inspect(diagnostic.kind, content="stack-depth-limit")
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

///|
test "default Promise combinators complete custom finite iterator within bounded budget" {
  let engine = TestHost::new()
  engine.eval(
    "var customEvents = []; " +
    "var customCalls = 0; " +
    "var customIterable = { [Symbol.iterator]() { " +
    "var i = 0; return { next() { customCalls += 1; " +
    "if (i < 3) { i += 1; return { done: false, value: i * 10 }; } " +
    "return { done: true, value: undefined }; } }; } }; " +
    "function customAll() { Promise.all(customIterable).then(v => " +
    "customEvents.push(v.join(','))); return 1; } " +
    "function customResult() { return [customCalls, customEvents]; }",
  )
  json_inspect(
    engine.call_json("customAll", [], policy=budget_policy(1000L)),
    content=1,
  )
  assert_eq(engine.agent.state(), @js_engine.AgentState::Available)
  inspect(engine.drain_microtasks(), content="false")
  json_inspect(engine.call_json("customResult", []), content=[4, ["10,20,30"]])
}

///|
test "default Promise combinator propagates execution-control failure from resolve_combinator_result" {
  let engine = TestHost::new()
  engine.eval(
    "var resolveRejectCalls = 0; " +
    "function resolveBlowStack(n) { " +
    "return n > 0 ? resolveBlowStack(n - 1) : 1; } " +
    "function resolveControlCtor(executor) { " +
    "executor(() => resolveBlowStack(20), () => { resolveRejectCalls += 1; }); } " +
    "resolveControlCtor.resolve = v => v; " +
    "resolveControlCtor.all = Promise.all; " +
    "function runResolveControl() { return resolveControlCtor.all([]); }",
  )
  guard catch_engine_error(() => {
      engine.call_json(
        "runResolveControl",
        [],
        policy=budget_policy(1000L, stack_depth_limit=12L),
      )
    })
    is Err(diagnostic) else {
    fail("stack-depth-limit in resolve must propagate")
  }
  inspect(diagnostic.kind, content="stack-depth-limit")
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
}

///|
test "default Promise.all stops on interruption handle request" {
  let engine = TestHost::new()
  engine.eval(
    "var interruptIterable = { [Symbol.iterator]() { " +
    "return { next() { return { done: false, value: 1 }; }, " +
    "return() { console.log('close'); return {}; } }; } }; " +
    "function runInterrupt() { return Promise.all(interruptIterable); }",
  )
  let interruption = @js_engine.InterruptionHandle()
  interruption.request()
  guard @js_engine.ExecutionPolicy::new(1000L, 100L, interruption) is Ok(policy) else {
    fail("expected valid policy")
  }
  guard catch_engine_error(() => engine.call_json("runInterrupt", [], policy~))
    is Err(diagnostic) else {
    fail("interrupted Promise.all must stop")
  }
  inspect(diagnostic.kind, content="interrupted")
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=[])
}
