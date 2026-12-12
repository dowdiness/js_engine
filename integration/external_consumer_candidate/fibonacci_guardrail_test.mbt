///|
fn[T] catch_engine_error(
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
fn fibonacci_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid Fibonacci execution policy")
  }
}

///|
test "candidate Fibonacci observes the bounded execution budget" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|function fib(n) {
      #|  if (n <= 1) return n;
      #|  return fib(n - 1) + fib(n - 2);
      #|}
    ),
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "fib",
        [Json::number(30.0)],
        policy=fibonacci_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected Fibonacci to exhaust the execution budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.integrity is @js_engine.EngineIntegrity::Unknown)
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}
