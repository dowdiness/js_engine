///|
fn candidate_last_index_of_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid candidate lastIndexOf execution policy")
  }
}

///|
fn expect_candidate_last_index_of_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Int32,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=Json::number(expected.to_double()))
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "candidate String.lastIndexOf observes the bounded execution budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function lastIndexOfMissing() { return large.lastIndexOf(\"z\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "lastIndexOfMissing",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected candidate String.lastIndexOf to exhaust the budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate String.lastIndexOf preserves boundaries and UTF-16 positions" {
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".lastIndexOf(\"a\"); } " +
    "function nearEndHit() { return \"abcabc\".lastIndexOf(\"bc\"); } " +
    "function emptySearch() { return \"abc\".lastIndexOf(\"\", -Infinity); } " +
    "function emptyClamped() { return \"abc\".lastIndexOf(\"\", Infinity); } " +
    "function impossible() { return \"abc\".lastIndexOf(\"abcd\"); } " +
    "function negativeStart() { return \"abc\".lastIndexOf(\"b\", -3); } " +
    "function regexpSearch() { return \"abc\".lastIndexOf(/b/); } " +
    "function utf16Position() { return \"😀x\".lastIndexOf(\"x\"); }",
  )
  expect_candidate_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "firstHit",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }),
    0,
  )
  expect_candidate_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "nearEndHit",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }),
    4,
  )
  expect_candidate_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptySearch",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }),
    0,
  )
  expect_candidate_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptyClamped",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }),
    3,
  )
  expect_candidate_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "impossible",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }),
    -1,
  )
  expect_candidate_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "negativeStart",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }),
    -1,
  )
  expect_candidate_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "regexpSearch",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }),
    -1,
  )
  expect_candidate_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "utf16Position",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }),
    2,
  )
}

///|
test "candidate String.lastIndexOf interrupts long common-prefix comparisons" {
  let engine = TestHost::new()
  engine.eval(
    "var haystack = \"a\".repeat(2000) + \"b\"; " +
    "var needle = \"a\".repeat(2000) + \"c\"; " +
    "function lateMismatch() { return haystack.lastIndexOf(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "lateMismatch",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("long candidate String.lastIndexOf unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate String.lastIndexOf preserves coercion order and reuse" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var events = "";
      #|var receiver = { toString() { events = events + "this"; return "abc"; } };
      #|var search = { toString() { events = events + "search"; return "bc"; } };
      #|var position = { valueOf() { events = events + "position"; return 2; } };
      #|function lastWithCoercion() { return String.prototype.lastIndexOf.call(receiver, search, position); }
      #|function readEvents() { return events; }
      #|function precedence() {
      #|  var result = [];
      #|  try { String.prototype.lastIndexOf.call(null, "x"); } catch (error) { result.push(error instanceof TypeError); }
      #|  var throwingSearch = { toString() { throw "search"; } };
      #|  try { "abc".lastIndexOf(throwingSearch); } catch (error) { result.push(error === "search"); }
      #|  var throwingPosition = { valueOf() { throw "position"; } };
      #|  try { "abc".lastIndexOf("a", throwingPosition); } catch (error) { result.push(error === "position"); }
      #|  return result;
      #|}
      #|function smallLastIndexOf() { return "abc".lastIndexOf("bc"); }
    ),
  )
  expect_candidate_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "lastWithCoercion",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }),
    1,
  )
  json_inspect(engine.call_json("readEvents", []), content="thissearchposition")
  json_inspect(engine.call_json("precedence", []), content=[true, true, true])
  expect_candidate_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "smallLastIndexOf",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }),
    1,
  )
}

///|
test "candidate String.lastIndexOf faults Agent after exhaustion" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function largeLastIndexOf() { return large.lastIndexOf(\"z\"); } " +
    "function smallLastIndexOf() { return \"abc\".lastIndexOf(\"bc\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "largeLastIndexOf",
        [],
        policy=candidate_last_index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large candidate String.lastIndexOf unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.call_json("smallLastIndexOf", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval(
    "function smallLastIndexOf() { return \"abc\".lastIndexOf(\"bc\"); }",
  )
  json_inspect(fresh.call_json("smallLastIndexOf", []), content=1)
}
