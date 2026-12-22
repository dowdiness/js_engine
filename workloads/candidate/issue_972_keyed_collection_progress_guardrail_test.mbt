///|
fn candidate_issue_972_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid Map/Set progress execution policy")
  }
}

///|
fn assert_candidate_issue_972_limit(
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
fn setup_candidate_issue_972() -> TestHost raise Error {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var largeMap = new Map();
      #|var largeSet = new Set();
      #|for (var i = 0; i < 4000; i++) {
      #|  largeMap.set("k" + i, i);
      #|  largeSet.add("v" + i);
      #|}
      #|var tombstoneSet = new Set();
      #|for (var j = 0; j < 4000; j++) {
      #|  tombstoneSet.add(j);
      #|}
      #|var tombstoneIter = tombstoneSet.values();
      #|tombstoneIter.next();
      #|for (var j = 1; j < 3999; j++) {
      #|  tombstoneSet.delete(j);
      #|}
      #|function runMapForEachNative() {
      #|  largeMap.forEach(Number);
      #|  return true;
      #|}
      #|function runSetForEachNative() {
      #|  largeSet.forEach(Number);
      #|  return true;
      #|}
      #|function runSetTombstoneNext() {
      #|  return tombstoneIter.next().value;
      #|}
      #|function runSmall() {
      #|  var m = new Map();
      #|  m.set("a", 1);
      #|  var s = new Set();
      #|  s.add("x");
      #|  return [m.get("a"), m.has("a"), s.has("x")];
      #|}
    ),
  )
  engine
}

///|
test "candidate Map and Set direct entry operations observe budget" {
  let budget = candidate_issue_972_policy(1000L)
  let cases = [
    ("runMapForEachNative", "Map.prototype.forEach"),
    ("runSetForEachNative", "Set.prototype.forEach"),
    ("runSetTombstoneNext", "Set iterator tombstone skip"),
  ]
  for entry in cases {
    let (fn_name, label) = entry
    let engine = setup_candidate_issue_972()
    assert_candidate_issue_972_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_candidate_issue_972()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=[1, true, true])
    Err(diagnostic) => fail(diagnostic.message)
  }
}
