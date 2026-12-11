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
    result.to_display_string(),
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
  json_inspect(
    result.to_display_string(),
    content="TypeError,TypeError,TypeError",
  )
}
