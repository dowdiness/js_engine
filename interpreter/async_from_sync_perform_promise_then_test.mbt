///|
test "for await preserves microtask order and PromiseResolve constructor lookups" {
  let source =
    #|Promise.resolve()
    #|  .then(() => console.log("tick 1"))
    #|  .then(() => console.log("tick 2"))
    #|  .then(() => console.log("tick 3"))
    #|  .then(() => console.log("tick 4"));
    #|Object.defineProperty(Promise.prototype, "constructor", {
    #|  get() { console.log("constructor"); return Promise; }
    #|});
    #|async function run() {
    #|  console.log("pre");
    #|  for await (const x of [Promise.resolve(0)]) console.log("loop");
    #|  console.log("post");
    #|}
    #|run();
  json_inspect(run_output_async(source), content=[
    "pre", "constructor", "constructor", "tick 1", "tick 2", "loop", "constructor",
    "tick 3", "tick 4", "post",
  ])
}

///|
test "async from sync bypasses overridden Promise.prototype.then" {
  let source =
    #|Promise.prototype.then = function() { console.log("intercepted"); throw 1; };
    #|async function run() {
    #|  for await (const x of [Promise.resolve(42)]) console.log(x);
    #|  console.log("finished");
    #|}
    #|run();
  json_inspect(run_output_async(source), content=["42", "finished"])
}

///|
test "async from sync closes only on rejected unfinished next values" {
  let source =
    #|async function check(done) {
    #|  let closes = 0;
    #|  const iterator = {
    #|    [Symbol.iterator]() { return this; },
    #|    next() { return {done, value: Promise.reject("reason")}; },
    #|    return() { closes++; return {done: true}; }
    #|  };
    #|  try {
    #|    for await (const x of iterator) { break; }
    #|  } catch (reason) {
    #|    console.log(reason + ":" + closes);
    #|  }
    #|}
    #|check(false).then(() => check(true));
  json_inspect(run_output_async(source), content=["reason:1", "reason:0"])
}

///|
test "async from sync return propagates rejection without a second close" {
  let (interp, host) = new_test_interpreter()
  let source =
    #|({
    #|  return() {
    #|    console.log("return");
    #|    return {done: false, value: Promise.reject("reason")};
    #|  }
    #|});
  let iterator = interp.run(@parser.parse(source, goal=@token.Script).stmts)
  // Invoke the wrapper directly so we observe its promise before loop cleanup.
  let proto = interp.realm_state.get_async_from_sync_iterator_proto()
  let wrapper = @runtime.make_object(
    Map([]),
    proto,
    Ordinary,
    "Object",
    Map([]),
    true,
  )
  guard wrapper is Value::Object(data) else { fail("expected wrapper") }
  data.bag.internal_slots[SyncIterator] = iterator
  let loc = @token.Loc::default()
  let return_method = interp.get_property(wrapper, "return", loc)
  let promise = interp.call_value(return_method, wrapper, [], loc)
  let handler = interp.run(
    @parser.parse("e => console.log(e)", goal=@token.Script).stmts,
  )
  let catcher = interp.get_property(promise, "catch", loc)
  ignore(interp.call_value(catcher, promise, [handler], loc))
  interp.drain_jobs()
  json_inspect(host.output, content=["return", "reason"])
}
