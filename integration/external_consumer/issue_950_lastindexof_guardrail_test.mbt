///|
fn last_index_of_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid lastIndexOf execution policy")
  }
}

///|
fn expect_last_index_of_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Int32,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=Json::number(expected.to_double()))
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "default String.lastIndexOf observes the bounded execution budget" {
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
        policy=last_index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected String.lastIndexOf to exhaust the execution budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "default String.lastIndexOf preserves search boundaries and UTF-16 positions" {
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".lastIndexOf(\"a\"); } " +
    "function nearEndHit() { return \"abcabc\".lastIndexOf(\"bc\"); } " +
    "function miss() { return \"abc\".lastIndexOf(\"z\"); } " +
    "function emptySearch() { return \"abc\".lastIndexOf(\"\", -Infinity); } " +
    "function emptyClamped() { return \"abc\".lastIndexOf(\"\", Infinity); } " +
    "function impossible() { return \"abc\".lastIndexOf(\"abcd\"); } " +
    "function negativeStart() { return \"abc\".lastIndexOf(\"b\", -3); } " +
    "function positiveClamp() { return \"abc\".lastIndexOf(\"a\", 99); } " +
    "function regexpSearch() { return \"abc\".lastIndexOf(/b/); } " +
    "function utf16Position() { return \"😀x\".lastIndexOf(\"x\"); }",
  )
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "firstHit",
        [],
        policy=last_index_of_guardrail_policy(1000L),
      )
    }),
    0,
  )
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "nearEndHit",
        [],
        policy=last_index_of_guardrail_policy(1000L),
      )
    }),
    4,
  )
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json("miss", [], policy=last_index_of_guardrail_policy(1000L))
    }),
    -1,
  )
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptySearch",
        [],
        policy=last_index_of_guardrail_policy(1000L),
      )
    }),
    0,
  )
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptyClamped",
        [],
        policy=last_index_of_guardrail_policy(1000L),
      )
    }),
    3,
  )
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "impossible",
        [],
        policy=last_index_of_guardrail_policy(1000L),
      )
    }),
    -1,
  )
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "negativeStart",
        [],
        policy=last_index_of_guardrail_policy(1000L),
      )
    }),
    -1,
  )
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "positiveClamp",
        [],
        policy=last_index_of_guardrail_policy(1000L),
      )
    }),
    0,
  )
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "regexpSearch",
        [],
        policy=last_index_of_guardrail_policy(1000L),
      )
    }),
    -1,
  )
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "utf16Position",
        [],
        policy=last_index_of_guardrail_policy(1000L),
      )
    }),
    2,
  )
}

///|
test "default String.lastIndexOf interrupts long common-prefix comparisons" {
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
        policy=last_index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("long String.lastIndexOf comparison unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "default String.lastIndexOf completes with sufficient budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function lastIndexOfMissing() { return large.lastIndexOf(\"z\"); }",
  )
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "lastIndexOfMissing",
        [],
        policy=last_index_of_guardrail_policy(200000L),
      )
    }),
    -1,
  )
}

///|
test "default String.lastIndexOf preserves coercion order and reuse" {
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
  expect_last_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "lastWithCoercion",
        [],
        policy=last_index_of_guardrail_policy(1000L),
      )
    }),
    1,
  )
  json_inspect(engine.call_json("readEvents", []), content="thissearchposition")
  json_inspect(engine.call_json("precedence", []), content=[true, true, true])
  match
    catch_engine_error(() => {
      engine.call_json(
        "smallLastIndexOf",
        [],
        policy=last_index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(value) => json_inspect(value, content=1)
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "default String.lastIndexOf faults Agent after exhaustion" {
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
        policy=last_index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large String.lastIndexOf unexpectedly completed")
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
