///|
test "pure ECMA-262 realm omits WHATWG Web APIs when disabled" {
  let interp = @interpreter.new_interpreter(
    console_enabled=false,
    timers_enabled=false,
    queue_microtask_enabled=false,
  )
  let prog = @parser.parse(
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
    goal=@token.Script,
  )
  let result = interp.run(prog.stmts)
  json_inspect(
    result.to_string(),
    content="undefined,undefined,undefined,undefined,undefined,undefined",
  )
}

///|
test "web_apis installers selectively add console, timers, and queueMicrotask" {
  let interp = @interpreter.new_interpreter(
    console_enabled=false,
    timers_enabled=false,
    queue_microtask_enabled=false,
  )
  @web_apis.install_console(interp)
  @web_apis.install_queue_microtask(interp)
  @web_apis.install_timers(interp)
  let prog = @parser.parse(
    (
      #|const events = [];
      #|setTimeout(() => { events.push("timer"); console.log(events.join(",")); }, 0);
      #|queueMicrotask(() => { events.push("micro"); });
      #|events.push("sync");
    ),
    goal=@token.Script,
  )
  ignore(interp.run(prog.stmts))
  interp.run_microtasks()
  interp.run_timers()
  json_inspect(interp.host.output, content=["sync,micro,timer"])
}
