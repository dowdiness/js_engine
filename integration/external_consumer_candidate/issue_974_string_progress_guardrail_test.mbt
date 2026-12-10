///|
fn candidate_issue_974_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid String progress execution policy")
  }
}

///|
fn assert_candidate_issue_974_limit(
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
test "candidate residual String methods observe code-unit and output budget" {
  let engine = @js_engine.Engine()
  engine.eval(
    (
      #|var big = "a".repeat(10000);
      #|var spaces = " ".repeat(10000) + "x";
      #|function runConcat() { return big.concat(big).length; }
      #|function runSlice() { return big.slice(0).length; }
      #|function runUpper() { return big.toUpperCase().length; }
      #|function runTrim() { return spaces.trim().length; }
      #|function runSplit() { return big.split("b").length; }
      #|function runReplaceAll() { return big.replaceAll("a", "b").length; }
      #|function runPadStart() { return "x".padStart(10000, "0").length; }
      #|function runSmall() {
      #|  return [" hi ".trim(), "ab".toUpperCase(), "x".padStart(3, "0")];
      #|}
    ),
  )
  let budget = candidate_issue_974_policy(1000L)
  assert_candidate_issue_974_limit(
    engine.call_json_bounded("runConcat", [], budget),
    "String.prototype.concat",
  )
  assert_candidate_issue_974_limit(
    engine.call_json_bounded("runSlice", [], budget),
    "String.prototype.slice",
  )
  assert_candidate_issue_974_limit(
    engine.call_json_bounded("runUpper", [], budget),
    "String.prototype.toUpperCase",
  )
  assert_candidate_issue_974_limit(
    engine.call_json_bounded("runTrim", [], budget),
    "String.prototype.trim",
  )
  assert_candidate_issue_974_limit(
    engine.call_json_bounded("runSplit", [], budget),
    "String.prototype.split",
  )
  assert_candidate_issue_974_limit(
    engine.call_json_bounded("runReplaceAll", [], budget),
    "String.prototype.replaceAll",
  )
  assert_candidate_issue_974_limit(
    engine.call_json_bounded("runPadStart", [], budget),
    "String.prototype.padStart",
  )
  match engine.call_json_bounded("runSmall", [], budget) {
    Ok(value) => json_inspect(value, content=["hi", "AB", "00x"])
    Err(diagnostic) => fail(diagnostic.message())
  }
}
