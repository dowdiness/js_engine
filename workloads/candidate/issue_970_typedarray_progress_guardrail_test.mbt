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
fn setup_candidate_issue_970() -> TestHost raise Error {
  let engine = TestHost::new()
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
  engine
}

///|
test "candidate TypedArray methods observe logical element budget" {
  let budget = candidate_issue_970_policy(1000L)
  let cases = [
    ("runIncludes", "TypedArray.prototype.includes"),
    ("runFill", "TypedArray.prototype.fill"),
    ("runSlice", "TypedArray.prototype.slice"),
    ("runReverse", "TypedArray.prototype.reverse"),
    ("runMapNative", "TypedArray.prototype.map"),
    ("runFromArrayLike", "TypedArray.from array-like"),
  ]
  for entry in cases {
    let (fn_name, label) = entry
    let engine = setup_candidate_issue_970()
    assert_candidate_issue_970_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_candidate_issue_970()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=[true, "3,2,1", "1,9,3"])
    Err(diagnostic) => fail(diagnostic.message)
  }
}
