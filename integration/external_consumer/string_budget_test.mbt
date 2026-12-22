///|
fn default_includes_guardrail_policy(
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
fn expect_default_includes_result(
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
test "default String.includes observes the bounded execution budget" {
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
        policy=default_includes_guardrail_policy(1000L),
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
test "default String.includes preserves coercion and error precedence" {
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
  expect_default_includes_result(
    catch_engine_error(() => {
      engine.call_json(
        "includesWithCoercion",
        [],
        policy=default_includes_guardrail_policy(1000L),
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
test "default String.includes preserves normal search boundaries" {
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".includes(\"a\"); } " +
    "function nearEndHit() { return \"abc\".includes(\"bc\"); } " +
    "function emptySearch() { return \"abc\".includes(\"\"); } " +
    "function clampedPosition() { return \"abc\".includes(\"a\", 99); } " +
    "function longNeedle() { return \"abc\".includes(\"abcd\"); }",
  )
  expect_default_includes_result(
    catch_engine_error(() => {
      engine.call_json(
        "firstHit",
        [],
        policy=default_includes_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_default_includes_result(
    catch_engine_error(() => {
      engine.call_json(
        "nearEndHit",
        [],
        policy=default_includes_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_default_includes_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptySearch",
        [],
        policy=default_includes_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_default_includes_result(
    catch_engine_error(() => {
      engine.call_json(
        "clampedPosition",
        [],
        policy=default_includes_guardrail_policy(1000L),
      )
    }),
    false,
  )
  expect_default_includes_result(
    catch_engine_error(() => {
      engine.call_json(
        "longNeedle",
        [],
        policy=default_includes_guardrail_policy(1000L),
      )
    }),
    false,
  )
}

///|
test "default String.includes observes a late long-needle mismatch" {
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
        policy=default_includes_guardrail_policy(1000L),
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
test "default String.includes faults Agent after exhaustion" {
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
        policy=default_includes_guardrail_policy(1000L),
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
fn index_of_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid indexOf execution policy")
  }
}

///|
test "default String.indexOf observes the bounded execution budget" {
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
        policy=index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("expected String.indexOf to exhaust the execution budget")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
fn expect_index_of_result(
  result : Result[Json, @js_engine.Diagnostic],
  expected : Int32,
) -> Unit raise Error {
  match result {
    Ok(value) => json_inspect(value, content=Json::number(expected.to_double()))
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "default String.indexOf preserves search boundaries and UTF-16 positions" {
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".indexOf(\"a\"); } " +
    "function nearEndHit() { return \"abc\".indexOf(\"bc\"); } " +
    "function miss() { return \"abc\".indexOf(\"z\"); } " +
    "function emptySearch() { return \"abc\".indexOf(\"\", 99); } " +
    "function impossible() { return \"abc\".indexOf(\"abcd\"); } " +
    "function clampedStart() { return \"abc\".indexOf(\"a\", 99); } " +
    "function negativeStart() { return \"abc\".indexOf(\"b\", -3); } " +
    "function regexpSearch() { return \"abc\".indexOf(/b/); } " +
    "function utf16Position() { return \"😀x\".indexOf(\"x\"); }",
  )
  expect_index_of_result(
    catch_engine_error(() => {
      engine.call_json("firstHit", [], policy=index_of_guardrail_policy(1000L))
    }),
    0,
  )
  expect_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "nearEndHit",
        [],
        policy=index_of_guardrail_policy(1000L),
      )
    }),
    1,
  )
  expect_index_of_result(
    catch_engine_error(() => {
      engine.call_json("miss", [], policy=index_of_guardrail_policy(1000L))
    }),
    -1,
  )
  expect_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptySearch",
        [],
        policy=index_of_guardrail_policy(1000L),
      )
    }),
    3,
  )
  expect_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "impossible",
        [],
        policy=index_of_guardrail_policy(1000L),
      )
    }),
    -1,
  )
  expect_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "clampedStart",
        [],
        policy=index_of_guardrail_policy(1000L),
      )
    }),
    -1,
  )
  expect_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "negativeStart",
        [],
        policy=index_of_guardrail_policy(1000L),
      )
    }),
    1,
  )
  expect_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "regexpSearch",
        [],
        policy=index_of_guardrail_policy(1000L),
      )
    }),
    -1,
  )
  expect_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "utf16Position",
        [],
        policy=index_of_guardrail_policy(1000L),
      )
    }),
    2,
  )
}

///|
test "default String.indexOf interrupts long common-prefix comparisons" {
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
        policy=index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("long String.indexOf comparison unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "default String.indexOf completes with sufficient budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function indexOfMissing() { return large.indexOf(\"z\"); }",
  )
  expect_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "indexOfMissing",
        [],
        policy=index_of_guardrail_policy(200000L),
      )
    }),
    -1,
  )
}

///|
test "default String.indexOf preserves coercion order and RegExp conversion" {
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
  expect_index_of_result(
    catch_engine_error(() => {
      engine.call_json(
        "indexWithCoercion",
        [],
        policy=index_of_guardrail_policy(1000L),
      )
    }),
    1,
  )
  json_inspect(engine.call_json("readEvents", []), content="thissearchposition")
  json_inspect(engine.call_json("precedence", []), content=[true, true, true])
}

///|
test "default String.indexOf faults Agent after exhaustion" {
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
        policy=index_of_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large String.indexOf unexpectedly completed")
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

///|
fn starts_with_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid startsWith execution policy")
  }
}

///|
test "RED: default String.startsWith search must reach execution limit" {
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
        policy=starts_with_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("startsWith search must be interruptible")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}

///|
fn expect_starts_with_result(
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
test "default String.startsWith preserves comparison boundaries and position clamping" {
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".startsWith(\"a\"); } " +
    "function fullMatch() { return \"abc\".startsWith(\"abc\"); } " +
    "function firstMismatch() { return \"abc\".startsWith(\"z\"); } " +
    "function offsetMismatch() { return \"abc\".startsWith(\"bc\", 1); } " +
    "function emptySearch() { return \"abc\".startsWith(\"\", 99); } " +
    "function negativePosition() { return \"abc\".startsWith(\"a\", -1); } " +
    "function positiveClamp() { return \"abc\".startsWith(\"a\", 99); } " +
    "function impossible() { return \"abc\".startsWith(\"abcd\"); }",
  )
  expect_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "firstHit",
        [],
        policy=starts_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "fullMatch",
        [],
        policy=starts_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "firstMismatch",
        [],
        policy=starts_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
  expect_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "offsetMismatch",
        [],
        policy=starts_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptySearch",
        [],
        policy=starts_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "negativePosition",
        [],
        policy=starts_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "positiveClamp",
        [],
        policy=starts_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
  expect_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "impossible",
        [],
        policy=starts_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
}

///|
test "default String.startsWith preserves coercion and error precedence" {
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
  expect_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "startsWithWithCoercion",
        [],
        policy=starts_with_guardrail_policy(1000L),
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
test "default String.startsWith completes with sufficient budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function startsWithLateMismatch() { return large.startsWith(needle); }",
  )
  expect_starts_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "startsWithLateMismatch",
        [],
        policy=starts_with_guardrail_policy(200000L),
      )
    }),
    false,
  )
}

///|
test "default String.startsWith faults Agent after exhaustion" {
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
        policy=starts_with_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large String.startsWith unexpectedly completed")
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
fn ends_with_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid endsWith execution policy")
  }
}

///|
fn expect_ends_with_result(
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
test "default String.endsWith search reaches execution limit" {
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
        policy=ends_with_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("endsWith search must be interruptible")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}

///|
test "default String.endsWith preserves comparison boundaries" {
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
  expect_ends_with_result(
    catch_engine_error(() => {
      engine.call_json("firstHit", [], policy=ends_with_guardrail_policy(1000L))
    }),
    true,
  )
  expect_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "fullMatch",
        [],
        policy=ends_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "firstMismatch",
        [],
        policy=ends_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
  expect_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "emptySearch",
        [],
        policy=ends_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "negativePosition",
        [],
        policy=ends_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
  expect_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "positiveClamp",
        [],
        policy=ends_with_guardrail_policy(1000L),
      )
    }),
    true,
  )
  expect_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "impossible",
        [],
        policy=ends_with_guardrail_policy(1000L),
      )
    }),
    false,
  )
}

///|
test "default String.endsWith completes with sufficient budget" {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function endsWithLateMismatch() { return large.endsWith(needle); }",
  )
  expect_ends_with_result(
    catch_engine_error(() => {
      engine.call_json(
        "endsWithLateMismatch",
        [],
        policy=ends_with_guardrail_policy(200000L),
      )
    }),
    false,
  )
}

///|
test "default String.endsWith faults Agent after exhaustion" {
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
        policy=ends_with_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large String.endsWith unexpectedly completed")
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
fn default_issue_974_policy(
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
fn assert_default_issue_974_limit(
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
fn setup_issue_974() -> TestHost raise Error {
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
test "default residual String methods observe code-unit and output budget" {
  let budget = default_issue_974_policy(1000L)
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
    let engine = setup_issue_974()
    assert_default_issue_974_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_issue_974()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=["hi", "AB", "00x"])
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
fn locale_compare_guardrail_policy(
  step_budget : Int64,
) -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      step_budget,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid localeCompare execution policy")
  }
}

///|
test "default String.localeCompare fails closed before opaque comparison" {
  let engine = TestHost::new()
  engine.eval(
    "var localeLeft = 'a'.repeat(2000) + 'b'; " +
    "var localeRight = 'a'.repeat(2000) + 'c'; " +
    "function compareLocaleLarge() { " +
    "return localeLeft.localeCompare(localeRight); }",
  )
  let policy = match
    @js_engine.ExecutionPolicy::new(
      1000L,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid issue-975 entry policy")
  }
  match
    catch_engine_error(() => engine.call_json("compareLocaleLarge", [], policy~)) {
    Ok(_) => fail("localeCompare must fail closed before opaque comparison")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      inspect(diagnostic.operation, content="call")
      inspect(diagnostic.phase, content="execute")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "default String.localeCompare preserves unbounded ordering" {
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
test "default String.localeCompare faults Agent after rejection" {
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
        policy=locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("large localeCompare unexpectedly completed")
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
test "default String.localeCompare coerces receiver and argument before guard" {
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
        policy=locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("localeCompare guard must run after both conversions")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["r", "a"])
}

///|
test "default String.localeCompare conversion throws precede the guard" {
  let engine = TestHost::new()
  engine.eval(
    "var receiver = { toString() { throw 'receiver-conversion'; } }; " +
    "var argument = { toString() { throw 'argument-conversion'; } }; " +
    "function receiverThrows() { " +
    "return String.prototype.localeCompare.call(receiver, 'b'); } " +
    "function argumentThrows() { " +
    "return 'a'.localeCompare(argument); }",
  )
  for function_name in ["receiverThrows", "argumentThrows"] {
    match
      catch_engine_error(() => {
        engine.call_json(
          function_name,
          [],
          policy=locale_compare_guardrail_policy(1000L),
        )
      }) {
      Ok(_) => fail("conversion throw must precede localeCompare guard")
      Err(diagnostic) =>
        inspect(diagnostic.kind, content="javascript-exception")
    }
  }
}

///|
test "default String.normalize rejects unobserved native progress" {
  let engine = TestHost::new()
  engine.eval(
    "function normalizeValue() { return ('a'.repeat(2000) + '\\u0301').normalize(); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "normalizeValue",
        [],
        policy=locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("normalize must fail closed before native normalization")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "default String.normalize validates form before bounded guard" {
  let engine = TestHost::new()
  engine.eval("function normalizeValue() { return 'abc'.normalize('BAD'); }")
  match
    catch_engine_error(() => {
      engine.call_json(
        "normalizeValue",
        [],
        policy=locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("invalid normalize form must reject")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
}

///|
test "default String.normalize receiver coercion precedes bounded guard" {
  let engine = TestHost::new()
  engine.eval(
    "var receiver = { toString() { console.log('r'); return 'abc'; } }; " +
    "function normalizeValue() { return String.prototype.normalize.call(receiver); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "normalizeValue",
        [],
        policy=locale_compare_guardrail_policy(1000L),
      )
    }) {
    Ok(_) => fail("normalize must fail closed after receiver coercion")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["r"])
}

///|
test "default String RegExp symbol protocols remain custom-dispatchable" {
  let engine = TestHost::new()
  engine.eval(
    "var custom = {}; " +
    "custom[Symbol.matchAll] = function(value) { return 'custom:' + value; }; " +
    "custom[Symbol.search] = function(value) { return 'search:' + value; }; " +
    "function customProtocols() { return [" +
    "String.prototype.matchAll.call('subject', custom), " +
    "String.prototype.search.call('subject', custom)" +
    "]; }",
  )
  json_inspect(engine.call_json("customProtocols", []), content=[
    "custom:subject", "search:subject",
  ])
}
