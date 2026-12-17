///|
fn candidate_issue_755_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid iterator/array-like execution policy")
  }
}

///|
fn assert_candidate_issue_755_limit(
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
fn setup_candidate_issue_755() -> TestHost raise Error {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var big = Array(5000).fill(1);
      #|var arrayLike = { length: 5000 };
      #|var pairs = Array(5000).fill(["k", 1]);
      #|function sink() { return arguments.length; }
      #|function Ctor() {}
      #|function runArraySpread() { return [...big].length; }
      #|function runCallSpread() { return sink(...big); }
      #|function runRestDestructure() { var [...rest] = big; return rest.length; }
      #|function runForOfEmpty() { for (var x of big) {} return 1; }
      #|function runApplyDense() { return sink.apply(null, big); }
      #|function runApplyArrayLike() { return sink.apply(null, arrayLike); }
      #|function runReflectApply() { return Reflect.apply(sink, null, arrayLike); }
      #|function runReflectConstruct() { return Reflect.construct(Ctor, arrayLike) instanceof Ctor; }
      #|function runFromEntries() { return Object.fromEntries(pairs).k; }
      #|function runGroupByNative() { return Object.groupBy(big, String)["1"].length; }
      #|function runSmall() {
      #|  var [a, ...rest] = [1, 2, 3];
      #|  var obj = Object.fromEntries([["x", 10], ["y", 20]]);
      #|  var grouped = Object.groupBy([1, 2, 1], String);
      #|  return [
      #|    [...[1, 2]].length,
      #|    sink(...[1, 2, 3]),
      #|    a,
      #|    rest.length,
      #|    sink.apply(null, [1, 2]),
      #|    Reflect.apply(sink, null, { length: 2, 0: 1, 1: 2 }),
      #|    obj.x + obj.y,
      #|    grouped["1"].length
      #|  ];
      #|}
    ),
  )
  engine
}

///|
test "candidate iterator and array-like traversal observes execution budget" {
  let budget = candidate_issue_755_policy(1000L)
  let cases = [
    ("runArraySpread", "array literal spread"),
    ("runCallSpread", "call spread"),
    ("runRestDestructure", "array rest destructuring"),
    ("runForOfEmpty", "empty for..of"),
    ("runApplyDense", "Function.prototype.apply dense array"),
    ("runApplyArrayLike", "Function.prototype.apply array-like"),
    ("runReflectApply", "Reflect.apply"),
    ("runReflectConstruct", "Reflect.construct"),
    ("runFromEntries", "Object.fromEntries"),
    ("runGroupByNative", "Object.groupBy"),
  ]
  for entry in cases {
    let (fn_name, label) = entry
    let engine = setup_candidate_issue_755()
    assert_candidate_issue_755_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_candidate_issue_755()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=[2, 3, 1, 2, 2, 2, 30, 2])
    Err(diagnostic) => fail(diagnostic.message)
  }
}
