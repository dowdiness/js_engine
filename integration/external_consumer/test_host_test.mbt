///|
/// External-consumer test harness built purely on the public `@js_engine`
/// (`Agent`, `Realm`, `Value`) and `@web_apis` (`Console`, `Timers`,
/// `queueMicrotask`) packages.
priv struct TestHost {
  agent : @js_engine.Agent
  realm : @js_engine.Realm
  console : @web_apis.Console
  timers : @web_apis.Timers
}

///|
fn TestHost::new() -> TestHost raise @js_engine.EngineError {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let (console, timers) = @web_apis.install_all(realm)
  { agent, realm, console, timers, }
}

///|
fn TestHost::eval(
  self : TestHost,
  source : String,
  source_name? : String,
  policy? : @js_engine.ExecutionPolicy,
) -> Unit raise @js_engine.EngineError {
  ignore(self.realm.eval(source, name?=source_name, policy?))
}

///|
fn TestHost::call_json(
  self : TestHost,
  name : String,
  args : Array[Json],
  policy? : @js_engine.ExecutionPolicy,
) -> Json raise @js_engine.EngineError {
  let into_args : Array[&@js_engine.IntoValue] = []
  for a in args {
    into_args.push(a)
  }
  match policy {
    Some(p) =>
      self.realm.with_policy(p, fn() raise @js_engine.EngineError {
        let fn_val = self.realm[name]
        let res = fn_val.call(into_args)
        res.to_json()
      })
    None => self.realm[name].call(into_args).to_json()
  }
}

///|
fn TestHost::define_global_json(
  self : TestHost,
  name : String,
  value : Json,
) -> Unit raise @js_engine.EngineError {
  self.realm.define_global(name, value)
}

///|
fn TestHost::drain_microtasks(
  self : TestHost,
  policy? : @js_engine.ExecutionPolicy,
) -> Bool raise @js_engine.EngineError {
  self.agent.drain_jobs(policy?)
}

///|
fn TestHost::has_pending_microtasks(self : TestHost) -> Bool {
  self.agent.has_pending_jobs()
}

///|
fn TestHost::run_timers(
  self : TestHost,
  policy? : @js_engine.ExecutionPolicy,
) -> Unit raise @js_engine.EngineError {
  self.timers.run_all(policy?)
}

///|
fn TestHost::has_pending_timers(self : TestHost) -> Bool {
  self.timers.has_pending()
}

///|
fn test_run(
  source : String,
) -> (Array[String], String) raise @js_engine.EngineError {
  let host = TestHost::new()
  let result = host.realm.eval(source)
  ignore(host.agent.drain_jobs())
  host.timers.run_all()
  (host.console.take_output(), result.to_display_string())
}
