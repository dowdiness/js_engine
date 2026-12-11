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
      inspect(diagnostic.operation, content="call-json")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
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
    catch_engine_error(() => engine.call_json("runConcat", [], policy=budget)),
    "String.prototype.concat",
  )
  assert_candidate_issue_974_limit(
    catch_engine_error(() => engine.call_json("runSlice", [], policy=budget)),
    "String.prototype.slice",
  )
  assert_candidate_issue_974_limit(
    catch_engine_error(() => engine.call_json("runUpper", [], policy=budget)),
    "String.prototype.toUpperCase",
  )
  assert_candidate_issue_974_limit(
    catch_engine_error(() => engine.call_json("runTrim", [], policy=budget)),
    "String.prototype.trim",
  )
  assert_candidate_issue_974_limit(
    catch_engine_error(() => engine.call_json("runSplit", [], policy=budget)),
    "String.prototype.split",
  )
  assert_candidate_issue_974_limit(
    catch_engine_error(() => {
      engine.call_json("runReplaceAll", [], policy=budget)
    }),
    "String.prototype.replaceAll",
  )
  assert_candidate_issue_974_limit(
    catch_engine_error(() => engine.call_json("runPadStart", [], policy=budget)),
    "String.prototype.padStart",
  )
  match
    catch_engine_error(() => engine.call_json("runSmall", [], policy=budget)) {
    Ok(value) => json_inspect(value, content=["hi", "AB", "00x"])
    Err(diagnostic) => fail(diagnostic.message)
  }
}
