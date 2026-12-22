///|
fn includes_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid includes execution policy")
  }
}

///|
fn expect_includes_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Bool,
) -> Unit raise Error {
  match result {
    Ok(value) =>
      if expected {
        json_inspect(value, content=true)
      } else {
        json_inspect(value, content=false)
      }
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "candidate String.includes observes the bounded execution budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function includesMissing() { return large.includes(\"z\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "includesMissing",
        [],
        policy=includes_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected String.includes to exhaust the execution budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate String.includes preserves coercion and error precedence" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var events = "";
      #|var receiver = { toString() { events = events + "this"; return "abc"; } };
      #|var search = { toString() { events = events + "search"; return "bc"; } };
      #|Object.defineProperty(search, Symbol.match, {
      #|  get() { events = events + "match"; return false; }
      #|});
      #|var position = { valueOf() { events = events + "position"; return 0; } };
      #|function includesWithCoercion() {
      #|  return String.prototype.includes.call(receiver, search, position);
      #|}
      #|function readEvents() { return events; }
      #|function precedence() {
      #|  var result = [];
      #|  try { String.prototype.includes.call(null, "x"); } catch (error) { result.push(error instanceof TypeError); }
      #|  try { "abc".includes(/x/); } catch (error) { result.push(error instanceof TypeError); }
      #|  var throwingSearch = { toString() { throw "search"; } };
      #|  try { "abc".includes(throwingSearch); } catch (error) { result.push(error === "search"); }
      #|  var throwingPosition = { valueOf() { throw "position"; } };
      #|  try { "abc".includes("a", throwingPosition); } catch (error) { result.push(error === "position"); }
      #|  return result;
      #|}
    ),
  )
  expect_includes_result(
    catch_engine_error(() => {
      engine.call_json(
        "includesWithCoercion",
        [],
        policy=includes_guardrail_policy(1000L),
      )
    }),
    true,
  )
  json_inspect(
    engine.call_json("readEvents", []),
    content="thismatchsearchposition",
  )
  json_inspect(engine.call_json("precedence", []), content=[
    true, true, true, true,
  ])
}

///|
test "candidate String.includes preserves normal search boundaries" {
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".includes(\"a\"); } " +
    "function nearEndHit() { return \"abc\".includes(\"bc\"); } " +
    "function emptySearch() { return \"abc\".includes(\"\"); } " +
    "function clampedPosition() { return \"abc\".includes(\"a\", 99); } " +
    "function longNeedle() { return \"abc\".includes(\"abcd\"); }",
  )
  expect_includes_result(
    catch_engine_error(() => {
      engine.call_json("firstHit", [], policy=includes_guardrail_policy(1000L))
    }),
    true,
  )
  expect_includes_result(
    catch_engine_error(() => {
      engine.call_json(
        "nearEndHit",
        [],
        policy=includes_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_includes_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptySearch",
        [],
        policy=includes_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_includes_result(
    catch_engine_error(() => {
      engine.call_json(
        "clampedPosition",
        [],
        policy=includes_guardrail_policy(1000L),
      )
    }),
    false,
  )
  expect_includes_result(
    catch_engine_error(() => {
      engine.call_json(
        "longNeedle",
        [],
        policy=includes_guardrail_policy(1000L),
      )
    }),
    false,
  )
}

///|
test "candidate String.includes observes a late long-needle mismatch" {
  let engine = TestHost::new()
  engine.eval(
    "var haystack = \"x\".repeat(1000) + \"y\"; " +
    "var needle = \"x\".repeat(1000) + \"z\"; " +
    "function lateMismatch() { return haystack.includes(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "lateMismatch",
        [],
        policy=includes_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("late long-needle mismatch unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate String.includes faults Agent after exhaustion" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function includesMissing() { return large.includes(\"z\"); } " +
    "function smallIncludes() { return \"abc\".includes(\"bc\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "includesMissing",
        [],
        policy=includes_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large String.includes unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.call_json("smallIncludes", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval("function smallIncludes() { return \"abc\".includes(\"bc\"); }")
  json_inspect(fresh.call_json("smallIncludes", []), content=true)
}

///|
fn candidate_index_of_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid candidate indexOf execution policy")
  }
}

///|
fn expect_candidate_index_of_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Int32,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=Json::number(expected.to_double()))
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "candidate String.indexOf observes the bounded execution budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function indexOfMissing() { return large.indexOf(\"z\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "indexOfMissing",
        [],
        policy=candidate_index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected candidate String.indexOf to exhaust the budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate String.indexOf preserves boundaries and UTF-16 positions" {
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".indexOf(\"a\"); } " +
    "function nearEndHit() { return \"abc\".indexOf(\"bc\"); } " +
    "function emptySearch() { return \"abc\".indexOf(\"\", 99); } " +
    "function impossible() { return \"abc\".indexOf(\"abcd\"); } " +
    "function regexpSearch() { return \"abc\".indexOf(/b/); } " +
    "function utf16Position() { return \"😀x\".indexOf(\"x\"); }",
  )
  expect_candidate_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "firstHit",
        [],
        policy=candidate_index_of_guardrail_policy(1000L),
      )
    }),
    0,
  )
  expect_candidate_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "nearEndHit",
        [],
        policy=candidate_index_of_guardrail_policy(1000L),
      )
    }),
    1,
  )
  expect_candidate_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptySearch",
        [],
        policy=candidate_index_of_guardrail_policy(1000L),
      )
    }),
    3,
  )
  expect_candidate_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "impossible",
        [],
        policy=candidate_index_of_guardrail_policy(1000L),
      )
    }),
    -1,
  )
  expect_candidate_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "regexpSearch",
        [],
        policy=candidate_index_of_guardrail_policy(1000L),
      )
    }),
    -1,
  )
  expect_candidate_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "utf16Position",
        [],
        policy=candidate_index_of_guardrail_policy(1000L),
      )
    }),
    2,
  )
}

///|
test "candidate String.indexOf observes long common-prefix comparisons" {
  let engine = TestHost::new()
  engine.eval(
    "var haystack = \"a\".repeat(2000) + \"b\"; " +
    "var needle = \"a\".repeat(2000) + \"c\"; " +
    "function lateMismatch() { return haystack.indexOf(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "lateMismatch",
        [],
        policy=candidate_index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("long candidate String.indexOf unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate String.indexOf preserves coercion order and RegExp conversion" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var events = "";
      #|var receiver = { toString() { events = events + "this"; return "abc"; } };
      #|var search = { toString() { events = events + "search"; return "bc"; } };
      #|var position = { valueOf() { events = events + "position"; return 0; } };
      #|function indexWithCoercion() { return String.prototype.indexOf.call(receiver, search, position); }
      #|function readEvents() { return events; }
      #|function precedence() {
      #|  var result = [];
      #|  try { String.prototype.indexOf.call(null, "x"); } catch (error) { result.push(error instanceof TypeError); }
      #|  var throwingSearch = { toString() { throw "search"; } };
      #|  try { "abc".indexOf(throwingSearch); } catch (error) { result.push(error === "search"); }
      #|  var throwingPosition = { valueOf() { throw "position"; } };
      #|  try { "abc".indexOf("a", throwingPosition); } catch (error) { result.push(error === "position"); }
      #|  return result;
      #|}
    ),
  )
  expect_candidate_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "indexWithCoercion",
        [],
        policy=candidate_index_of_guardrail_policy(1000L),
      )
    }),
    1,
  )
  json_inspect(engine.call_json("readEvents", []), content="thissearchposition")
  json_inspect(engine.call_json("precedence", []), content=[true, true, true])
}

///|
test "candidate String.indexOf faults Agent after exhaustion" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function indexOfMissing() { return large.indexOf(\"z\"); } " +
    "function smallIndexOf() { return \"abc\".indexOf(\"bc\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "indexOfMissing",
        [],
        policy=candidate_index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large candidate String.indexOf unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.call_json("smallIndexOf", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval("function smallIndexOf() { return \"abc\".indexOf(\"bc\"); }")
  json_inspect(fresh.call_json("smallIndexOf", []), content=1)
}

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

///|
fn candidate_starts_with_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid candidate startsWith execution policy")
  }
}

///|
fn expect_candidate_starts_with_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Bool,
) -> Unit raise Error {
  match result {
    Ok(value) =>
      if expected {
        json_inspect(value, content=true)
      } else {
        json_inspect(value, content=false)
      }
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "candidate String.startsWith observes the bounded execution budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function startsWithLateMismatch() { return large.startsWith(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "startsWithLateMismatch",
        [],
        policy=candidate_starts_with_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected candidate String.startsWith to exhaust the budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate String.startsWith preserves comparison boundaries and position clamping" {
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".startsWith(\"a\"); } " +
    "function fullMatch() { return \"abc\".startsWith(\"abc\"); } " +
    "function firstMismatch() { return \"abc\".startsWith(\"z\"); } " +
    "function offsetMatch() { return \"abc\".startsWith(\"bc\", 1); } " +
    "function emptySearch() { return \"abc\".startsWith(\"\", 99); } " +
    "function negativePosition() { return \"abc\".startsWith(\"a\", -1); } " +
    "function positiveClamp() { return \"abc\".startsWith(\"a\", 99); } " +
    "function impossible() { return \"abc\".startsWith(\"abcd\"); }",
  )
  expect_candidate_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "firstHit",
        [],
        policy=candidate_starts_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_candidate_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "fullMatch",
        [],
        policy=candidate_starts_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_candidate_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "firstMismatch",
        [],
        policy=candidate_starts_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
  expect_candidate_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "offsetMatch",
        [],
        policy=candidate_starts_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_candidate_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptySearch",
        [],
        policy=candidate_starts_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_candidate_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "negativePosition",
        [],
        policy=candidate_starts_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_candidate_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "positiveClamp",
        [],
        policy=candidate_starts_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
  expect_candidate_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "impossible",
        [],
        policy=candidate_starts_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
}

///|
test "candidate String.startsWith preserves coercion and error precedence" {
  let engine = TestHost::new()
  engine.eval(
    (
      #|var events = "";
      #|var receiver = { toString() { events = events + "this"; return "abc"; } };
      #|var search = { toString() { events = events + "search"; return "a"; } };
      #|Object.defineProperty(search, Symbol.match, {
      #|  get() { events = events + "match"; return false; }
      #|});
      #|var position = { valueOf() { events = events + "position"; return 0; } };
      #|function startsWithWithCoercion() {
      #|  return String.prototype.startsWith.call(receiver, search, position);
      #|}
      #|function readEvents() { return events; }
      #|function precedence() {
      #|  var result = [];
      #|  try { String.prototype.startsWith.call(null, "x"); } catch (error) { result.push(error instanceof TypeError); }
      #|  try { "abc".startsWith(/x/); } catch (error) { result.push(error instanceof TypeError); }
      #|  var throwingSearch = { toString() { throw "search"; } };
      #|  try { "abc".startsWith(throwingSearch); } catch (error) { result.push(error === "search"); }
      #|  var throwingPosition = { valueOf() { throw "position"; } };
      #|  try { "abc".startsWith("a", throwingPosition); } catch (error) { result.push(error === "position"); }
      #|  return result;
      #|}
    ),
  )
  expect_candidate_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "startsWithWithCoercion",
        [],
        policy=candidate_starts_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  json_inspect(
    engine.call_json("readEvents", []),
    content="thismatchsearchposition",
  )
  json_inspect(engine.call_json("precedence", []), content=[
    true, true, true, true,
  ])
}

///|
test "candidate String.startsWith completes with sufficient budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function startsWithLateMismatch() { return large.startsWith(needle); }",
  )
  expect_candidate_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "startsWithLateMismatch",
        [],
        policy=candidate_starts_with_guardrail_policy(200000L),
      )
    }),
    false,
  )
}

///|
test "candidate String.startsWith faults Agent after exhaustion" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function startsWithLateMismatch() { return large.startsWith(needle); } " +
    "function smallStartsWith() { return \"abc\".startsWith(\"bc\", 1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "startsWithLateMismatch",
        [],
        policy=candidate_starts_with_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large candidate String.startsWith unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.call_json("smallStartsWith", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval(
    "function smallStartsWith() { return \"abc\".startsWith(\"bc\", 1); }",
  )
  json_inspect(fresh.call_json("smallStartsWith", []), content=true)
}

///|
fn candidate_ends_with_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid candidate endsWith execution policy")
  }
}

///|
fn expect_candidate_ends_with_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Bool,
) -> Unit raise Error {
  match result {
    Ok(value) =>
      if expected {
        json_inspect(value, content=true)
      } else {
        json_inspect(value, content=false)
      }
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "candidate String.endsWith observes the bounded execution budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function endsWithLateMismatch() { return large.endsWith(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "endsWithLateMismatch",
        [],
        policy=candidate_ends_with_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected candidate String.endsWith to exhaust the budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate String.endsWith preserves comparison boundaries" {
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".endsWith(\"c\"); } " +
    "function fullMatch() { return \"abc\".endsWith(\"abc\"); } " +
    "function firstMismatch() { return \"abc\".endsWith(\"z\"); } " +
    "function emptySearch() { return \"abc\".endsWith(\"\", 99); } " +
    "function negativePosition() { return \"abc\".endsWith(\"a\", -1); } " +
    "function positiveClamp() { return \"abc\".endsWith(\"c\", 99); } " +
    "function impossible() { return \"abc\".endsWith(\"abcd\"); }",
  )
  expect_candidate_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "firstHit",
        [],
        policy=candidate_ends_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_candidate_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "fullMatch",
        [],
        policy=candidate_ends_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_candidate_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "firstMismatch",
        [],
        policy=candidate_ends_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
  expect_candidate_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptySearch",
        [],
        policy=candidate_ends_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_candidate_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "negativePosition",
        [],
        policy=candidate_ends_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
  expect_candidate_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "positiveClamp",
        [],
        policy=candidate_ends_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_candidate_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "impossible",
        [],
        policy=candidate_ends_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
}

///|
test "candidate String.endsWith completes with sufficient budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function endsWithLateMismatch() { return large.endsWith(needle); }",
  )
  expect_candidate_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "endsWithLateMismatch",
        [],
        policy=candidate_ends_with_guardrail_policy(200000L),
      )
    }),
    false,
  )
}

///|
test "candidate String.endsWith faults Agent after exhaustion" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function endsWithLateMismatch() { return large.endsWith(needle); } " +
    "function smallEndsWith() { return \"abc\".endsWith(\"bc\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "endsWithLateMismatch",
        [],
        policy=candidate_ends_with_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large candidate String.endsWith unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.call_json("smallEndsWith", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval("function smallEndsWith() { return \"abc\".endsWith(\"bc\"); }")
  json_inspect(fresh.call_json("smallEndsWith", []), content=true)
}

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

///|
fn candidate_locale_compare_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid candidate localeCompare policy")
  }
}

///|
test "candidate String.localeCompare fails closed before opaque comparison" {
  let engine = TestHost::new()
  engine.eval(
    "var localeLeft = 'a'.repeat(2000) + 'b'; " +
    "var localeRight = 'a'.repeat(2000) + 'c'; " +
    "function compareLocaleLarge() { return localeLeft.localeCompare(localeRight); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "compareLocaleLarge",
        [],
        policy=candidate_locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("candidate localeCompare must fail closed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate String.localeCompare preserves unbounded ordering" {
  let engine = TestHost::new()
  engine.eval(
    "function compareLocaleValues() { return [" +
    "'a'.localeCompare('b'), " +
    "'b'.localeCompare('a'), " +
    "'a'.localeCompare('a')" +
    "]; }",
  )
  json_inspect(engine.call_json("compareLocaleValues", []), content=[-1, 1, 0])
}

///|
test "candidate String.localeCompare preserves coercion order" {
  let engine = TestHost::new()
  engine.eval(
    "var receiver = { toString() { console.log('r'); return 'a'; } }; " +
    "var argument = { toString() { console.log('a'); return 'b'; } }; " +
    "function compareCoercions() { " +
    "return String.prototype.localeCompare.call(receiver, argument); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "compareCoercions",
        [],
        policy=candidate_locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("candidate guard must follow both conversions")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["r", "a"])
}

///|
test "candidate String.localeCompare faults Agent after rejection" {
  let engine = TestHost::new()
  engine.eval(
    "var localeLeft = 'a'.repeat(2000) + 'b'; " +
    "var localeRight = 'a'.repeat(2000) + 'c'; " +
    "function compareLocaleLarge() { return localeLeft.localeCompare(localeRight); } " +
    "function compareLocaleSmall() { return 'a'.localeCompare('b'); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "compareLocaleLarge",
        [],
        policy=candidate_locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large candidate localeCompare unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.call_json("compareLocaleSmall", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval("function compareLocaleSmall() { return 'a'.localeCompare('b'); }")
  json_inspect(fresh.call_json("compareLocaleSmall", []), content=-1)
}

///|
test "candidate String.normalize rejects unobserved native progress" {
  let engine = TestHost::new()
  engine.eval(
    "function normalizeValue() { return ('a'.repeat(2000) + '\\u0301').normalize(); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "normalizeValue",
        [],
        policy=candidate_locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("candidate normalize must fail closed")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}
