///|
test "async delegation rejection enters catch and finally" {
  let source =
    #|var trace = [];
    #|var iterable = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return Promise.reject("boom"); },
    #|  return() { trace.push("close"); return Promise.resolve({done: true}); }
    #|};
    #|async function* sample() {
    #|  try {
    #|    yield* iterable;
    #|    trace.push("after");
    #|  } catch (error) {
    #|    trace.push("catch:" + error);
    #|  } finally {
    #|    trace.push("finally");
    #|  }
    #|}
    #|sample().next().then(
    #|  result => console.log(JSON.stringify([result.done, trace])),
    #|  error => console.log(JSON.stringify([String(error), trace]))
    #|);
  let output = run_output_async(source)
  json_inspect(output, content=["[true,[\"catch:boom\",\"finally\"]]"])
}

///|
test "async delegation next throw and return rejection preserve outer handlers" {
  let source =
    #|var trace = [], reason = {}, calls = 0;
    #|var iterable = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() {
    #|    trace.push("next");
    #|    return calls++ === 0
    #|      ? Promise.resolve({value: 1, done: false})
    #|      : Promise.reject(reason);
    #|  },
    #|  throw() { trace.push("throw"); return Promise.reject(reason); },
    #|  return() { trace.push("return"); return Promise.reject(reason); }
    #|};
    #|async function* sample() {
    #|  try { yield* iterable; }
    #|  catch (error) { trace.push("catch:" + (error === reason)); return "handled"; }
    #|  finally { trace.push("finally"); }
    #|}
    #|var generator = sample();
    #|generator.next().then(first => generator[operation]("input").then(
    #|  result => console.log(JSON.stringify([
    #|    first.value, first.done, result.value, result.done, trace
    #|  ])),
    #|  error => console.log("unexpected rejection")
    #|));
  for operation in ["next", "throw", "return"] {
    let output = run_output_async("var operation = '\{operation}';\n" + source)
    assert_eq(output, [
      "[1,false,\"handled\",true,[\"next\",\"\{operation}\",\"catch:true\",\"finally\"]]",
    ])
  }
}

///|
test "async delegation rejection waits for a yielding finally" {
  let source =
    #|var trace = [];
    #|var iterable = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return Promise.reject("boom"); }
    #|};
    #|async function* sample() {
    #|  try { yield* iterable; }
    #|  finally { trace.push("start"); yield "cleanup"; trace.push("end"); }
    #|}
    #|var generator = sample();
    #|generator.next().then(result => {
    #|  console.log(JSON.stringify([result.value, result.done]));
    #|  return generator.next();
    #|}).then(
    #|  result => console.log("unexpected fulfillment"),
    #|  error => console.log(JSON.stringify([error, trace]))
    #|);
  let output = run_output_async(source)
  json_inspect(output, content=[
    "[\"cleanup\",false]", "[\"boom\",[\"start\",\"end\"]]",
  ])
}

///|
test "async delegation rejection can yield from catch before completion" {
  let source =
    #|var trace = [];
    #|var iterable = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return Promise.reject("boom"); }
    #|};
    #|async function* sample() {
    #|  try { yield* iterable; }
    #|  catch (error) { trace.push("catch"); yield error; return "recovered"; }
    #|  finally { trace.push("finally"); }
    #|}
    #|var generator = sample();
    #|generator.next().then(first => generator.next().then(
    #|  last => console.log(JSON.stringify([
    #|    first.value, first.done, last.value, last.done, trace
    #|  ])),
    #|  error => console.log("unexpected rejection")
    #|));
  let output = run_output_async(source)
  json_inspect(output, content=[
    "[\"boom\",false,\"recovered\",true,[\"catch\",\"finally\"]]",
  ])
}

///|
test "uncaught async delegation rejection releases generator execution state" {
  let (interp, host) = new_test_interpreter()
  let source =
    #|var iterable = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return Promise.reject("boom"); }
    #|};
    #|async function* sample() { yield* iterable; }
    #|var generator = sample();
    #|generator.next().catch(error => console.log(error));
  let _ = interp.run(@parser.parse(source, goal=@token.Script).stmts)
  interp.drain_jobs()
  json_inspect(host.output, content=["boom"])
  let owner = match interp.global.get("generator") {
    Object({ kind: Generator(gen), .. }) => gen
    _ => fail("expected generator object")
  }
  assert_true(owner.state is @runtime.Completed)
  assert_true(owner.env is None)
  assert_true(owner.yield_resume_values.is_empty())
  let _ = interp.run(
    @parser.parse(
      "generator.next().then(result => console.log(result.done));",
      goal=@token.Script,
    ).stmts,
  )
  interp.drain_jobs()
  json_inspect(host.output, content=["boom", "true"])
}

///|
test "async delegation no-throw awaits .return() Promise resolving to object then rejects with TypeError" {
  let source =
    #|var trace = [];
    #|var resolveClose;
    #|var iterable = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return Promise.resolve({ value: 1, done: false }); },
    #|  return() {
    #|    trace.push("return-called");
    #|    return new Promise(r => { resolveClose = r; });
    #|  }
    #|};
    #|async function* sample() {
    #|  yield* iterable;
    #|}
    #|var gen = sample();
    #|gen.next().then(first => {
    #|  trace.push("first:" + first.value);
    #|  var throwPromise = gen.throw("boom");
    #|  throwPromise.then(
    #|    () => trace.push("unexpected-fulfill"),
    #|    err => trace.push("rejected:" + err.name)
    #|  );
    #|  return Promise.resolve().then(() => {
    #|    trace.push("before-resolve-close");
    #|    resolveClose({ done: true });
    #|  });
    #|}).then(() => Promise.resolve()).then(() => {
    #|  console.log(JSON.stringify(trace));
    #|});
  let output = run_output_async(source)
  json_inspect(output, content=[
    "[\"first:1\",\"return-called\",\"before-resolve-close\",\"rejected:TypeError\"]",
  ])
}

///|
test "async delegation no-throw propagates rejection from .return() Promise" {
  let source =
    #|var trace = [];
    #|var closeErr = { tag: "close-rejection" };
    #|var iterable = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return Promise.resolve({ value: 1, done: false }); },
    #|  return() {
    #|    trace.push("return-called");
    #|    return Promise.reject(closeErr);
    #|  }
    #|};
    #|async function* sample() {
    #|  yield* iterable;
    #|}
    #|var gen = sample();
    #|gen.next().then(() => gen.throw("boom")).then(
    #|  () => console.log("unexpected-fulfill"),
    #|  err => console.log(JSON.stringify([err === closeErr, trace]))
    #|);
  let output = run_output_async(source)
  json_inspect(output, content=["[true,[\"return-called\"]]"])
}

///|
test "async delegation no-throw .return() Promise resolving to non-object rejects with TypeError after awaiting" {
  let source =
    #|var trace = [];
    #|var resolveClose;
    #|var iterable = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return Promise.resolve({ value: 1, done: false }); },
    #|  return() {
    #|    trace.push("return-called");
    #|    return new Promise(r => { resolveClose = r; });
    #|  }
    #|};
    #|async function* sample() {
    #|  yield* iterable;
    #|}
    #|var gen = sample();
    #|gen.next().then(() => {
    #|  var throwPromise = gen.throw("boom");
    #|  throwPromise.then(
    #|    () => trace.push("unexpected-fulfill"),
    #|    err => trace.push("rejected:" + err.name + ":" + err.message)
    #|  );
    #|  return Promise.resolve().then(() => {
    #|    trace.push("before-resolve-close");
    #|    resolveClose(42);
    #|  });
    #|}).then(() => Promise.resolve()).then(() => {
    #|  console.log(JSON.stringify(trace));
    #|});
  let output = run_output_async(source)
  json_inspect(output, content=[
    "[\"return-called\",\"before-resolve-close\",\"rejected:TypeError:Iterator close result is not an object\"]",
  ])
}

///|
test "async delegation no-throw .return() rejection and TypeError enter outer catch" {
  let source =
    #|var trace = [];
    #|function makeIterable(returnResult) {
    #|  return {
    #|    [Symbol.asyncIterator]() { return this; },
    #|    next() { return Promise.resolve({ value: 1, done: false }); },
    #|    return() {
    #|      trace.push("return");
    #|      return returnResult();
    #|    }
    #|  };
    #|}
    #|async function* sample(it) {
    #|  try {
    #|    yield* it;
    #|  } catch (e) {
    #|    trace.push("catch:" + (typeof e === "string" ? e : e.name));
    #|    return "handled";
    #|  } finally {
    #|    trace.push("finally");
    #|  }
    #|}
    #|var g1 = sample(makeIterable(() => Promise.resolve({ done: true })));
    #|var g2 = sample(makeIterable(() => Promise.reject("close-fail")));
    #|g1.next().then(() => g1.throw("boom")).then(r1 => {
    #|  trace.push("r1:" + r1.value);
    #|  return g2.next().then(() => g2.throw("boom"));
    #|}).then(r2 => {
    #|  trace.push("r2:" + r2.value);
    #|  console.log(JSON.stringify(trace));
    #|});
  let output = run_output_async(source)
  json_inspect(output, content=[
    "[\"return\",\"catch:TypeError\",\"finally\",\"r1:handled\",\"return\",\"catch:close-fail\",\"finally\",\"r2:handled\"]",
  ])
}

///|
test "async delegation no-throw sync iterator via AsyncFromSyncIterator" {
  let source =
    #|var trace = [];
    #|var iterable = {
    #|  [Symbol.iterator]() { return this; },
    #|  next() { return { value: 1, done: false }; },
    #|  return() {
    #|    trace.push("sync-return");
    #|    return Promise.resolve({ done: true });
    #|  }
    #|};
    #|async function* sample() {
    #|  yield* iterable;
    #|}
    #|var gen = sample();
    #|gen.next().then(() => gen.throw("boom")).then(
    #|  () => console.log("unexpected-fulfill"),
    #|  err => console.log(JSON.stringify([err.name, trace]))
    #|);
  let output = run_output_async(source)
  json_inspect(output, content=["[\"TypeError\",[\"sync-return\"]]"])
}

///|
test "sync generator yield* no-throw path remains synchronous" {
  let source =
    #|var trace = [];
    #|function makeSyncIterable(returnFn) {
    #|  return {
    #|    [Symbol.iterator]() { return this; },
    #|    next() { return { value: 1, done: false }; },
    #|    return: returnFn
    #|  };
    #|}
    #|function* sample(it) {
    #|  yield* it;
    #|}
    #|var g1 = sample(makeSyncIterable(function() { trace.push("r1"); return { done: true }; }));
    #|g1.next();
    #|try { g1.throw("boom"); } catch (e) { trace.push("e1:" + e.name); }
    #|
    #|var g2 = sample(makeSyncIterable(function() { trace.push("r2"); return 42; }));
    #|g2.next();
    #|try { g2.throw("boom"); } catch (e) { trace.push("e2:" + e.name + ":" + e.message); }
    #|
    #|var g3 = sample(makeSyncIterable(function() { trace.push("r3"); throw "sync-close-err"; }));
    #|g3.next();
    #|try { g3.throw("boom"); } catch (e) { trace.push("e3:" + e); }
    #|
    #|console.log(JSON.stringify(trace));
  let output = run_output_async(source)
  json_inspect(output, content=[
    "[\"r1\",\"e1:TypeError\",\"r2\",\"e2:TypeError:Iterator close result is not an object\",\"r3\",\"e3:sync-close-err\"]",
  ])
}

///|
test "async delegation no-throw handles non-Promise, thenable, and missing .return()" {
  let source =
    #|var trace = [];
    #|function makeAsyncIter(returnMethod) {
    #|  var it = {
    #|    [Symbol.asyncIterator]() { return this; },
    #|    next() { return Promise.resolve({ value: 1, done: false }); }
    #|  };
    #|  if (returnMethod !== undefined) it.return = returnMethod;
    #|  return it;
    #|}
    #|async function* sample(it) {
    #|  yield* it;
    #|}
    #|var g1 = sample(makeAsyncIter(() => 42));
    #|var g2 = sample(makeAsyncIter(() => ({ then(_, rej) { rej("thenable-err"); } })));
    #|var g3 = sample(makeAsyncIter(undefined));
    #|g1.next().then(() => g1.throw("boom")).catch(e => {
    #|  trace.push("g1:" + e.name + ":" + e.message);
    #|  return g2.next().then(() => g2.throw("boom"));
    #|}).catch(e => {
    #|  trace.push("g2:" + e);
    #|  return g3.next().then(() => g3.throw("boom"));
    #|}).catch(e => {
    #|  trace.push("g3:" + e.name);
    #|  console.log(JSON.stringify(trace));
    #|});
  let output = run_output_async(source)
  json_inspect(output, content=[
    "[\"g1:TypeError:Iterator close result is not an object\",\"g2:thenable-err\",\"g3:TypeError\"]",
  ])
}

///|
test "async delegation no-throw uses intrinsic %Promise% when globalThis.Promise is overwritten" {
  let source =
    #|var trace = [];
    #|var OrigPromise = Promise;
    #|var resolveClose;
    #|var closePromise = new OrigPromise(r => { resolveClose = r; });
    #|var iterable = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() { return OrigPromise.resolve({ value: 1, done: false }); },
    #|  return() {
    #|    trace.push("return-called");
    #|    return closePromise;
    #|  }
    #|};
    #|async function* sample() {
    #|  yield* iterable;
    #|}
    #|var gen = sample();
    #|gen.next().then(() => {
    #|  globalThis.Promise = function() {
    #|    trace.push("fake-Promise-called");
    #|    throw new Error("should not be called");
    #|  };
    #|  var throwPromise = gen.throw("boom");
    #|  throwPromise.then(
    #|    () => trace.push("unexpected-fulfill"),
    #|    err => trace.push("rejected:" + err.name)
    #|  );
    #|  resolveClose({ done: true });
    #|  // Without extra wrapping, throwPromise settles in 2 microtask ticks after resolveClose:
    #|  // tick 1: closePromise reaction runs on_fulfill -> async_generator_step -> rejects throwPromise
    #|  // tick 2: throwPromise.then rejection handler runs
    #|  OrigPromise.resolve().then(() => {
    #|    trace.push("tick1");
    #|  }).then(() => {
    #|    trace.push("tick2");
    #|  }).then(() => {
    #|    console.log(JSON.stringify(trace));
    #|  });
    #|});
  let output = run_output_async(source)
  json_inspect(output, content=[
    "[\"return-called\",\"tick1\",\"rejected:TypeError\",\"tick2\"]",
  ])
}

///|
test "async delegation no-throw rejects re-entrant calls while .return() is closing" {
  let source =
    #|var trace = [];
    #|var resolveClose;
    #|var gen;
    #|var iterable = {
    #|  [Symbol.asyncIterator]() { return this; },
    #|  next() {
    #|    trace.push("delegate-next");
    #|    return Promise.resolve({ value: 1, done: false });
    #|  },
    #|  return() {
    #|    trace.push("return-start");
    #|    gen.next().then(
    #|      () => trace.push("sync-reentrant-unexpected"),
    #|      e => trace.push("sync-reentrant:" + e.name)
    #|    );
    #|    return new Promise(r => { resolveClose = r; });
    #|  }
    #|};
    #|async function* sample() {
    #|  yield* iterable;
    #|}
    #|gen = sample();
    #|gen.next().then(() => {
    #|  var throwPromise = gen.throw("boom");
    #|  throwPromise.then(
    #|    () => trace.push("throw-unexpected"),
    #|    e => trace.push("throw-rejected:" + e.name)
    #|  );
    #|  gen.next().then(
    #|    () => trace.push("async-reentrant-unexpected"),
    #|    e => trace.push("async-reentrant:" + e.name)
    #|  );
    #|  return Promise.resolve().then(() => {
    #|    trace.push("before-resolve-close");
    #|    resolveClose({ done: true });
    #|  });
    #|}).then(() => Promise.resolve()).then(() => {
    #|  console.log(JSON.stringify(trace));
    #|});
  let output = run_output_async(source)
  json_inspect(output, content=[
    "[\"delegate-next\",\"return-start\",\"sync-reentrant:TypeError\",\"async-reentrant:TypeError\",\"before-resolve-close\",\"throw-rejected:TypeError\"]",
  ])
}
