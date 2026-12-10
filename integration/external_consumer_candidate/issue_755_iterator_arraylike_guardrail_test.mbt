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
  result : Result[Json, @js_engine.EngineDiagnostic],
  label : String,
) -> Unit raise Error {
  match result {
    Ok(_) => fail("expected " + label + " to exhaust the execution budget")
    Err(diagnostic) => {
      inspect(diagnostic.failure_kind_code(), content="execution-limit")
      inspect(diagnostic.operation_code(), content="call-json")
      inspect(diagnostic.phase_code(), content="execute")
      assert_true(diagnostic.pending_jobs() is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate iterator and array-like traversal observes execution budget" {
  let engine = @js_engine.Engine()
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
  let budget = candidate_issue_755_policy(1000L)
  assert_candidate_issue_755_limit(
    engine.call_json_bounded("runArraySpread", [], budget),
    "array literal spread",
  )
  assert_candidate_issue_755_limit(
    engine.call_json_bounded("runCallSpread", [], budget),
    "call spread",
  )
  assert_candidate_issue_755_limit(
    engine.call_json_bounded("runRestDestructure", [], budget),
    "array rest destructuring",
  )
  assert_candidate_issue_755_limit(
    engine.call_json_bounded("runForOfEmpty", [], budget),
    "empty for..of",
  )
  assert_candidate_issue_755_limit(
    engine.call_json_bounded("runApplyDense", [], budget),
    "Function.prototype.apply dense array",
  )
  assert_candidate_issue_755_limit(
    engine.call_json_bounded("runApplyArrayLike", [], budget),
    "Function.prototype.apply array-like",
  )
  assert_candidate_issue_755_limit(
    engine.call_json_bounded("runReflectApply", [], budget),
    "Reflect.apply",
  )
  assert_candidate_issue_755_limit(
    engine.call_json_bounded("runReflectConstruct", [], budget),
    "Reflect.construct",
  )
  assert_candidate_issue_755_limit(
    engine.call_json_bounded("runFromEntries", [], budget),
    "Object.fromEntries",
  )
  assert_candidate_issue_755_limit(
    engine.call_json_bounded("runGroupByNative", [], budget),
    "Object.groupBy",
  )
  match engine.call_json_bounded("runSmall", [], budget) {
    Ok(value) => json_inspect(value, content=[2, 3, 1, 2, 2, 2, 30, 2])
    Err(diagnostic) => fail(diagnostic.message())
  }
}
