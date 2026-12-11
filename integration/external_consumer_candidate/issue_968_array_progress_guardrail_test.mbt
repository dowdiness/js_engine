///|
fn candidate_issue_968_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid Array progress execution policy")
  }
}

///|
fn assert_candidate_issue_968_limit(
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
test "candidate residual Array methods observe logical index budget" {
  let engine = @js_engine.Engine()
  engine.eval(
    (
      #|var sparse = Array(50000);
      #|var dense = Array(5000).fill(1);
      #|var arrayLike = { length: 50000 };
      #|function runJoin() { return sparse.join(","); }
      #|function runSlice() { return sparse.slice(0).length; }
      #|function runFill() { return sparse.slice(0, 0).concat(dense).fill(2).length; }
      #|function runReverse() { return dense.slice(0).reverse().length; }
      #|function runMapNative() { return dense.map(Number).length; }
      #|function runFromArrayLike() { return Array.from(arrayLike).length; }
      #|function runSmall() {
      #|  return [[1, 2, 3].toReversed().join(","), [1, 2, 3].with(1, 9).join(","), [1, 2, 3].map(String).join(",")];
      #|}
    ),
  )
  let budget = candidate_issue_968_policy(1000L)
  assert_candidate_issue_968_limit(
    catch_engine_error(() => engine.call_json("runJoin", [], policy=budget)),
    "Array.prototype.join",
  )
  assert_candidate_issue_968_limit(
    catch_engine_error(() => engine.call_json("runSlice", [], policy=budget)),
    "Array.prototype.slice",
  )
  assert_candidate_issue_968_limit(
    catch_engine_error(() => engine.call_json("runFill", [], policy=budget)),
    "Array.prototype.fill",
  )
  assert_candidate_issue_968_limit(
    catch_engine_error(() => engine.call_json("runReverse", [], policy=budget)),
    "Array.prototype.reverse",
  )
  assert_candidate_issue_968_limit(
    catch_engine_error(() => engine.call_json("runMapNative", [], policy=budget)),
    "Array.prototype.map",
  )
  assert_candidate_issue_968_limit(
    catch_engine_error(() => {
      engine.call_json("runFromArrayLike", [], policy=budget)
    }),
    "Array.from array-like",
  )
  match
    catch_engine_error(() => engine.call_json("runSmall", [], policy=budget)) {
    Ok(value) => json_inspect(value, content=["3,2,1", "1,9,3", "1,2,3"])
    Err(diagnostic) => fail(diagnostic.message)
  }
}
