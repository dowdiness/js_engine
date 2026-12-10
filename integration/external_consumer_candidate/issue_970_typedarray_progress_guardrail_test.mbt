///|
fn candidate_issue_970_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid TypedArray progress execution policy")
  }
}

///|
fn assert_candidate_issue_970_limit(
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
test "candidate TypedArray methods observe logical element budget" {
  let engine = @js_engine.Engine()
  engine.eval(
    (
      #|var ta = new Int32Array(10000);
      #|var arrayLike = { length: 10000 };
      #|function runIncludes() { return ta.includes(1); }
      #|function runFill() { return ta.fill(7).length; }
      #|function runSlice() { return ta.slice(0).length; }
      #|function runReverse() { return ta.reverse().length; }
      #|function runMapNative() { return ta.map(Number).length; }
      #|function runFromArrayLike() { return Int32Array.from(arrayLike).length; }
      #|function runSmall() {
      #|  var small = Int32Array.of(1, 2, 3);
      #|  return [small.includes(2), small.toReversed().join(","), small.with(1, 9).join(",")];
      #|}
    ),
  )
  let budget = candidate_issue_970_policy(1000L)
  assert_candidate_issue_970_limit(
    engine.call_json_bounded("runIncludes", [], budget),
    "TypedArray.prototype.includes",
  )
  assert_candidate_issue_970_limit(
    engine.call_json_bounded("runFill", [], budget),
    "TypedArray.prototype.fill",
  )
  assert_candidate_issue_970_limit(
    engine.call_json_bounded("runSlice", [], budget),
    "TypedArray.prototype.slice",
  )
  assert_candidate_issue_970_limit(
    engine.call_json_bounded("runReverse", [], budget),
    "TypedArray.prototype.reverse",
  )
  assert_candidate_issue_970_limit(
    engine.call_json_bounded("runMapNative", [], budget),
    "TypedArray.prototype.map",
  )
  assert_candidate_issue_970_limit(
    engine.call_json_bounded("runFromArrayLike", [], budget),
    "TypedArray.from array-like",
  )
  match engine.call_json_bounded("runSmall", [], budget) {
    Ok(value) => json_inspect(value, content=[true, "3,2,1", "1,9,3"])
    Err(diagnostic) => fail(diagnostic.message())
  }
}
