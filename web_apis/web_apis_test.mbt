///|
fn run_timer_script(
  source : String,
  step_by_step~ : Bool,
) -> Array[String] raise {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let (console, timers) = @web_apis.install_all(realm)
  ignore(realm.eval(source))
  ignore(agent.drain_jobs())
  if step_by_step {
    while timers.run_next() {
      ()
    }
  } else {
    timers.run_all()
  }
  assert_false(timers.has_pending())
  console.take_output()
}

///|
fn assert_timer_order(source : String, expected : Array[String]) -> Unit raise {
  assert_eq(run_timer_script(source, step_by_step=false), expected)
  assert_eq(run_timer_script(source, step_by_step=true), expected)
}

///|
test "pure ECMA-262 Realm omits WHATWG Web APIs by default" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let result = realm.eval(
    (
      #|[
      #|  typeof console,
      #|  typeof setTimeout,
      #|  typeof clearTimeout,
      #|  typeof setInterval,
      #|  typeof clearInterval,
      #|  typeof queueMicrotask,
      #|].join(",")
    ),
  )
  json_inspect(
    result.to_string(),
    content="undefined,undefined,undefined,undefined,undefined,undefined",
  )
}

///|
test "web_apis installers add console, timers, and queueMicrotask onto Realm" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let (console, timers) = @web_apis.install_all(realm)
  ignore(
    realm.eval(
      (
        #|const events = [];
        #|setTimeout(() => { events.push("timer"); console.log(events.join(",")); }, 0);
        #|queueMicrotask(() => { events.push("micro"); });
        #|events.push("sync");
      ),
    ),
  )
  ignore(agent.drain_jobs())
  assert_true(timers.has_pending())
  timers.run_all()
  assert_false(timers.has_pending())
  json_inspect(console.take_output(), content=["sync,micro,timer"])
}

///|
test "console sink mode receives structured kind and text" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let seen : Array[String] = []
  let _ = @web_apis.install_console(
    realm,
    mode=@web_apis.ConsoleMode::Sink(fn(kind, text) {
      seen.push("\{kind}:\{text}")
    }),
  )
  ignore(
    realm.eval(
      (
        #|console.log("hello", 42);
        #|console.warn("careful");
        #|console.assert(false, "oops");
      ),
    ),
  )
  json_inspect(seen, content=[
    "Log:hello 42", "Warn:careful", "Error:Assertion failed: oops",
  ])
}

///|
test "timers and queueMicrotask throw catchable JS TypeError on non-function callbacks" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let _ = @web_apis.install_all(realm)
  let result = realm.eval(
    (
      #|const results = [];
      #|for (const call of [
      #|  () => setTimeout(123),
      #|  () => setInterval("not a fn"),
      #|  () => queueMicrotask(null),
      #|]) {
      #|  try {
      #|    call();
      #|    results.push("ok");
      #|  } catch (e) {
      #|    results.push(e instanceof TypeError ? "TypeError" : String(e));
      #|  }
      #|}
      #|results.join(",")
    ),
  )
  json_inspect(result.to_string(), content="TypeError,TypeError,TypeError")
}

///|
test "nested setTimeout schedules against monotonic virtual deadlines" {
  assert_timer_order(
    (
      #|setTimeout(() => {
      #|  console.log("A");
      #|  setTimeout(() => console.log("C"), 9);
      #|}, 10);
      #|setTimeout(() => console.log("B"), 15);
    ),
    ["A", "B", "C"],
  )
}

///|
test "setInterval interleaves with setTimeout by absolute deadline" {
  assert_timer_order(
    (
      #|let count = 0;
      #|const id = setInterval(() => {
      #|  count += 1;
      #|  console.log("tick" + count);
      #|  if (count === 3) clearInterval(id);
      #|}, 10);
      #|setTimeout(() => console.log("timeout"), 15);
    ),
    ["tick1", "timeout", "tick2", "tick3"],
  )
}

///|
test "equal deadlines tie-break by insertion order, honour cancellation, and track microtask registrations" {
  assert_timer_order(
    (
      #|let cancelled = setTimeout(() => console.log("cancelled"), 12);
      #|setTimeout(() => {
      #|  console.log("A");
      #|  clearTimeout(cancelled);
      #|  queueMicrotask(() => {
      #|    setTimeout(() => console.log("C"), 9);
      #|    setTimeout(() => console.log("tie2"), 10);
      #|  });
      #|}, 10);
      #|setTimeout(() => console.log("B"), 15);
      #|setTimeout(() => console.log("tie1"), 20);
    ),
    ["A", "B", "C", "tie1", "tie2"],
  )
}

///|
test "interval cancelled from its own callback microtask does not re-register" {
  assert_timer_order(
    (
      #|let ticks = 0;
      #|const id = setInterval(() => {
      #|  ticks += 1;
      #|  console.log("tick" + ticks);
      #|  queueMicrotask(() => {
      #|    if (ticks === 2) clearInterval(id);
      #|  });
      #|}, 10);
      #|setTimeout(() => console.log("after"), 25);
    ),
    ["tick1", "tick2", "after"],
  )
}

///|
test "large and infinite delays saturate without deadline wraparound" {
  assert_timer_order(
    (
      #|setTimeout(() => {
      #|  console.log("max32");
      #|  setTimeout(() => console.log("after-max32"), 10);
      #|}, 2147483647);
      #|setTimeout(() => console.log("between"), 2147483650);
      #|setTimeout(() => {
      #|  console.log("inf1");
      #|  setTimeout(() => console.log("inf-nested"), 10);
      #|}, Infinity);
      #|setTimeout(() => console.log("inf2"), Infinity);
    ),
    ["max32", "between", "after-max32", "inf1", "inf2", "inf-nested"],
  )
}
