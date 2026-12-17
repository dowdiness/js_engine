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
fn setup_candidate_issue_974() -> TestHost raise Error {
  let engine = TestHost::new()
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
  engine
}

///|
test "candidate residual String methods observe code-unit and output budget" {
  let budget = candidate_issue_974_policy(1000L)
  let cases = [
    ("runConcat", "String.prototype.concat"),
    ("runSlice", "String.prototype.slice"),
    ("runUpper", "String.prototype.toUpperCase"),
    ("runTrim", "String.prototype.trim"),
    ("runSplit", "String.prototype.split"),
    ("runReplaceAll", "String.prototype.replaceAll"),
    ("runPadStart", "String.prototype.padStart"),
  ]
  for entry in cases {
    let (fn_name, label) = entry
    let engine = setup_candidate_issue_974()
    assert_candidate_issue_974_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_candidate_issue_974()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=["hi", "AB", "00x"])
    Err(diagnostic) => fail(diagnostic.message)
  }
}
