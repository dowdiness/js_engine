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

///|
fn typedarray_native_guardrail_policy_971(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid TypedArray guard policy")
  }
}

///|
fn expect_candidate_typedarray_guard_971(
  engine : TestHost,
  function_name : String,
) -> Unit raise Error {
  match
    catch_engine_error(() => {
      engine.call_json(
        function_name,
        [],
        policy=typedarray_native_guardrail_policy_971(1000L),
      )
    }) {
    Ok(_) => fail("expected candidate TypedArray native work to fail closed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate TypedArray complex guards reject before native work" {
  let src =
    #|var large = new Uint8Array(100000);
    #|var largeArray = Array(100000);
    #|var iterator = {
    #|  next: function() {
    #|    console.log("next");
    #|    return { done: true, value: 0 };
    #|  },
    #|  return: function() {
    #|    console.log("close");
    #|    return {};
    #|  }
    #|};
    #|var source = {};
    #|source[Symbol.iterator] = function() { return iterator; };
    #|function sortLarge() { large.sort(); return large.length; }
    #|function toSortLarge() { return large.toSorted().length; }
    #|function fromEmptyIterator() { return Uint8Array.from(source).length; }
    #|function constructFromArray() { return new Uint8Array(largeArray).length; }
    #|function constructFromObject() { return new Uint8Array(source).length; }
  let events : Array[String] = []
  for
    function_name in [
      "sortLarge", "toSortLarge", "fromEmptyIterator", "constructFromArray", "constructFromObject",
    ] {
    let engine = TestHost::new()
    engine.eval(src)
    expect_candidate_typedarray_guard_971(engine, function_name)
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
    for line in engine.console.take_output() {
      events.push(line)
    }
  }
  json_inspect(events, content=["close", "close"])
}

///|
test "candidate TypedArray complex consumers preserve unbounded results" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|function results() {
      #|  var from = Uint8Array.from([3, 1, 2]);
      #|  var constructed = new Uint8Array([4, 5, 6]);
      #|  var sorted = new Uint8Array([3, 1, 2]);
      #|  sorted.sort();
      #|  return [
      #|    Array.from(from).join(","),
      #|    Array.from(constructed).join(","),
      #|    Array.from(sorted).join(",")
      #|  ];
      #|}
    ),
  )
  json_inspect(engine.call_json("results", []), content=[
    "3,1,2", "4,5,6", "1,2,3",
  ])
}

///|
test "candidate TypedArray guards fault Agent after budget exhaustion" {
  let engine = TestHost::new()
  engine.eval(
    "var large = new Uint8Array(100000); " +
    "function sortLarge() { large.sort(); return large.length; }",
  )
  expect_candidate_typedarray_guard_971(engine, "sortLarge")
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.eval("1 + 1")) {
    Ok(_) => fail("expected faulted Agent to reject follow-up eval")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval(
    "function smallTypedArray() { " +
    "  var x = new Uint8Array([3, 1, 2]); x.sort(); " +
    "  return Array.from(x).join(','); " +
    "}",
  )
  json_inspect(fresh.call_json("smallTypedArray", []), content="1,2,3")
}
