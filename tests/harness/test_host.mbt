///|
/// External-consumer test harness built purely on the public `@js_engine`
/// (`Agent`, `Realm`, `Value`) and `@web_apis` (`Console`, `Timers`,
/// `queueMicrotask`) packages.
pub(all) struct TestHost {
  agent : @js_engine.Agent
  realm : @js_engine.Realm
  console : @web_apis.Console
  timers : @web_apis.Timers
}

///|
pub fn TestHost::new() -> TestHost raise @js_engine.EngineError {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let (console, timers) = @web_apis.install_all(realm)
  { agent, realm, console, timers, }
}

///|
pub fn TestHost::eval(
  self : TestHost,
  source : String,
  source_name? : String,
  policy? : @js_engine.ExecutionPolicy,
) -> Unit raise @js_engine.EngineError {
  ignore(self.realm.eval(source, name?=source_name, policy?))
}

///|
pub fn TestHost::call_json(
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
      self.agent.with_policy(p, fn() raise @js_engine.EngineError {
        let fn_val = self.realm[name]
        let res = fn_val.call(into_args)
        res.to_json()
      })
    None => self.realm[name].call(into_args).to_json()
  }
}

///|
pub fn TestHost::define_global_json(
  self : TestHost,
  name : String,
  value : Json,
) -> Unit raise @js_engine.EngineError {
  self.realm.define_global(name, value)
}

///|
pub fn TestHost::drain_microtasks(
  self : TestHost,
  policy? : @js_engine.ExecutionPolicy,
) -> Bool raise @js_engine.EngineError {
  self.agent.drain_jobs(policy?)
}

///|
pub fn TestHost::has_pending_microtasks(self : TestHost) -> Bool {
  self.agent.has_pending_jobs()
}

///|
pub fn TestHost::run_timers(
  self : TestHost,
  policy? : @js_engine.ExecutionPolicy,
) -> Unit raise @js_engine.EngineError {
  self.timers.run_all(policy?)
}

///|
pub fn TestHost::has_pending_timers(self : TestHost) -> Bool {
  self.timers.has_pending()
}

///|
pub fn TestHost::take_output(self : TestHost) -> Array[String] {
  self.console.take_output()
}

///|
pub fn[T] catch_engine_error(
  action : () -> T raise Error,
) -> Result[T, @js_engine.Diagnostic] raise Error {
  Ok(action()) catch {
    @js_engine.EngineError::ParseFailed(diagnostic)
    | @js_engine.EngineError::Thrown(_, diagnostic)
    | @js_engine.EngineError::Terminated(_, diagnostic)
    | @js_engine.EngineError::HostFailed(_, diagnostic)
    | @js_engine.EngineError::InvalidState(_, diagnostic)
    | @js_engine.EngineError::ConversionFailed(diagnostic)
    | @js_engine.EngineError::GlobalConflict(diagnostic) => Err(diagnostic)
    err => raise err
  }
}

///|
pub fn test_run(
  source : String,
) -> (Array[String], String) raise @js_engine.EngineError {
  let host = TestHost::new()
  let result = host.realm.eval(source)
  ignore(host.agent.drain_jobs())
  host.timers.run_all()
  (host.console.take_output(), result.to_string())
}

///|
pub fn budget_policy(
  step_budget : Int64,
  stack_depth_limit~ : Int64 = 100L,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      stack_depth_limit,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid execution policy")
  }
}

///|
pub fn expect_bool_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Bool,
) -> Unit raise Error {
  match result {
    Ok(value) =>
      if expected {
        json_inspect(value, content=true)
      } else {
        json_inspect(value, content=false)
      }
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
pub fn expect_int32_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Int32,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=Json::number(expected.to_double()))
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
pub fn expect_json_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Json,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=expected)
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
pub fn assert_budget_limit(
  result : Result[Json, @js_engine.Diagnostic],
  label : String,
) -> Unit raise Error {
  match result {
    Ok(_) => fail("expected " + label + " to exhaust the execution budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
pub fn assert_stack_depth_limit(
  result : Result[Json, @js_engine.Diagnostic],
  label : String,
) -> Unit raise Error {
  match result {
    Ok(_) => fail("expected " + label + " to hit stack-depth-limit")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="stack-depth-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
pub fn expect_budget_guard_rejection(
  engine : TestHost,
  function_name : String,
) -> Unit raise Error {
  assert_budget_limit(
    catch_engine_error(() => {
      engine.call_json(function_name, [], policy=budget_policy(1000L))
    }),
    function_name,
  )
}
