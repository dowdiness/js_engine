///|
pub fn setup_residual_string_host() -> TestHost raise Error {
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
pub fn assert_string_includes_observes_the_bounded_execution_budget() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function includesMissing() { return large.includes(\"z\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("includesMissing", [], policy=budget_policy(1000L))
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
pub fn assert_string_includes_preserves_coercion_and_error_precedence() -> Unit raise Error {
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
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("includesWithCoercion", [], policy=budget_policy(1000L))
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
pub fn assert_string_includes_preserves_normal_search_boundaries() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "function firstHit() { return \"abc\".includes(\"a\"); } " +
    "function nearEndHit() { return \"abc\".includes(\"bc\"); } " +
    "function emptySearch() { return \"abc\".includes(\"\"); } " +
    "function clampedPosition() { return \"abc\".includes(\"a\", 99); } " +
    "function longNeedle() { return \"abc\".includes(\"abcd\"); }",
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("firstHit", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("nearEndHit", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("emptySearch", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("clampedPosition", [], policy=budget_policy(1000L))
    }),
    false,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("longNeedle", [], policy=budget_policy(1000L))
    }),
    false,
  )
}

///|
pub fn assert_string_includes_observes_a_late_long_needle_mismatch() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var haystack = \"x\".repeat(1000) + \"y\"; " +
    "var needle = \"x\".repeat(1000) + \"z\"; " +
    "function lateMismatch() { return haystack.includes(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("lateMismatch", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("late long-needle mismatch unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
pub fn assert_string_includes_faults_agent_after_exhaustion() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function includesMissing() { return large.includes(\"z\"); } " +
    "function smallIncludes() { return \"abc\".includes(\"bc\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("includesMissing", [], policy=budget_policy(1000L))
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
pub fn assert_string_indexof_observes_the_bounded_execution_budget() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function indexOfMissing() { return large.indexOf(\"z\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("indexOfMissing", [], policy=budget_policy(1000L))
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
pub fn assert_string_indexof_preserves_coercion_order_and_regexp_conversion() -> Unit raise Error {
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
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("indexWithCoercion", [], policy=budget_policy(1000L))
    }),
    1,
  )
  json_inspect(engine.call_json("readEvents", []), content="thissearchposition")
  json_inspect(engine.call_json("precedence", []), content=[true, true, true])
}

///|
pub fn assert_string_indexof_faults_agent_after_exhaustion() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function indexOfMissing() { return large.indexOf(\"z\"); } " +
    "function smallIndexOf() { return \"abc\".indexOf(\"bc\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("indexOfMissing", [], policy=budget_policy(1000L))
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
pub fn assert_string_lastindexof_observes_the_bounded_execution_budget() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function lastIndexOfMissing() { return large.lastIndexOf(\"z\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("lastIndexOfMissing", [], policy=budget_policy(1000L))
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
pub fn assert_string_lastindexof_interrupts_long_common_prefix_comparisons() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var haystack = \"a\".repeat(2000) + \"b\"; " +
    "var needle = \"a\".repeat(2000) + \"c\"; " +
    "function lateMismatch() { return haystack.lastIndexOf(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("lateMismatch", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("long String.lastIndexOf comparison unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
pub fn assert_string_lastindexof_preserves_coercion_order_and_reuse() -> Unit raise Error {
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
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("lastWithCoercion", [], policy=budget_policy(1000L))
    }),
    1,
  )
  json_inspect(engine.call_json("readEvents", []), content="thissearchposition")
  json_inspect(engine.call_json("precedence", []), content=[true, true, true])
  match
    catch_engine_error(() => {
      engine.call_json("smallLastIndexOf", [], policy=budget_policy(1000L))
    }) {
    Ok(value) => json_inspect(value, content=1)
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
pub fn assert_string_lastindexof_faults_agent_after_exhaustion() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"x\".repeat(100000); " +
    "function largeLastIndexOf() { return large.lastIndexOf(\"z\"); } " +
    "function smallLastIndexOf() { return \"abc\".lastIndexOf(\"bc\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("largeLastIndexOf", [], policy=budget_policy(1000L))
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
pub fn assert_string_startswith_preserves_comparison_boundaries_and_position_clamping() -> Unit raise Error {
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
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("firstHit", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("fullMatch", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("firstMismatch", [], policy=budget_policy(1000L))
    }),
    false,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("offsetMismatch", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("emptySearch", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("negativePosition", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("positiveClamp", [], policy=budget_policy(1000L))
    }),
    false,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("impossible", [], policy=budget_policy(1000L))
    }),
    false,
  )
}

///|
pub fn assert_string_startswith_preserves_coercion_and_error_precedence() -> Unit raise Error {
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
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json(
        "startsWithWithCoercion",
        [],
        policy=budget_policy(1000L),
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
pub fn assert_string_startswith_completes_with_sufficient_budget() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function startsWithLateMismatch() { return large.startsWith(needle); }",
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json(
        "startsWithLateMismatch",
        [],
        policy=budget_policy(200000L),
      )
    }),
    false,
  )
}

///|
pub fn assert_string_startswith_faults_agent_after_exhaustion() -> Unit raise Error {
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
        policy=budget_policy(1000L),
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
pub fn assert_string_endswith_preserves_comparison_boundaries() -> Unit raise Error {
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
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("firstHit", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("fullMatch", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("firstMismatch", [], policy=budget_policy(1000L))
    }),
    false,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("emptySearch", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("negativePosition", [], policy=budget_policy(1000L))
    }),
    false,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("positiveClamp", [], policy=budget_policy(1000L))
    }),
    true,
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json("impossible", [], policy=budget_policy(1000L))
    }),
    false,
  )
}

///|
pub fn assert_string_endswith_completes_with_sufficient_budget() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function endsWithLateMismatch() { return large.endsWith(needle); }",
  )
  expect_bool_result(
    catch_engine_error(() => {
      engine.call_json(
        "endsWithLateMismatch",
        [],
        policy=budget_policy(200000L),
      )
    }),
    false,
  )
}

///|
pub fn assert_string_endswith_faults_agent_after_exhaustion() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function endsWithLateMismatch() { return large.endsWith(needle); } " +
    "function smallEndsWith() { return \"abc\".endsWith(\"bc\"); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("endsWithLateMismatch", [], policy=budget_policy(1000L))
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
pub fn assert_residual_string_methods_observe_code_unit_and_output_budget() -> Unit raise Error {
  let budget = budget_policy(1000L)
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
    let engine = setup_residual_string_host()
    assert_budget_limit(
      catch_engine_error(() => engine.call_json(fn_name, [], policy=budget)),
      label,
    )
    assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  }
  let small_engine = setup_residual_string_host()
  match
    catch_engine_error(() => {
      small_engine.call_json("runSmall", [], policy=budget)
    }) {
    Ok(value) => json_inspect(value, content=["hi", "AB", "00x"])
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
pub fn assert_string_localecompare_fails_closed_before_opaque_comparison() -> Unit raise Error {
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
    Err(_) => fail("expected a valid entry policy")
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
pub fn assert_string_localecompare_preserves_unbounded_ordering() -> Unit raise Error {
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
pub fn assert_string_localecompare_faults_agent_after_rejection() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var localeLeft = 'a'.repeat(2000) + 'b'; " +
    "var localeRight = 'a'.repeat(2000) + 'c'; " +
    "function compareLocaleLarge() { return localeLeft.localeCompare(localeRight); } " +
    "function compareLocaleSmall() { return 'a'.localeCompare('b'); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("compareLocaleLarge", [], policy=budget_policy(1000L))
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
pub fn assert_string_normalize_rejects_unobserved_native_progress() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "function normalizeValue() { return ('a'.repeat(2000) + '\\u0301').normalize(); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("normalizeValue", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("normalize must fail closed before native normalization")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
pub fn assert_string_indexof_preserves_boundaries_and_utf16_positions() -> Unit raise Error {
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
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("firstHit", [], policy=budget_policy(1000L))
    }),
    0,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("nearEndHit", [], policy=budget_policy(1000L))
    }),
    1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("miss", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("emptySearch", [], policy=budget_policy(1000L))
    }),
    3,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("impossible", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("clampedStart", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("negativeStart", [], policy=budget_policy(1000L))
    }),
    1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("regexpSearch", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("utf16Position", [], policy=budget_policy(1000L))
    }),
    2,
  )
}

///|
pub fn assert_string_indexof_interrupts_long_common_prefix_comparisons() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var haystack = \"a\".repeat(2000) + \"b\"; " +
    "var needle = \"a\".repeat(2000) + \"c\"; " +
    "function lateMismatch() { return haystack.indexOf(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("lateMismatch", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("long String.indexOf comparison unexpectedly completed")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
pub fn assert_string_lastindexof_preserves_boundaries_and_utf16_positions() -> Unit raise Error {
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
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("firstHit", [], policy=budget_policy(1000L))
    }),
    0,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("nearEndHit", [], policy=budget_policy(1000L))
    }),
    4,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("miss", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("emptySearch", [], policy=budget_policy(1000L))
    }),
    0,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("emptyClamped", [], policy=budget_policy(1000L))
    }),
    3,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("impossible", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("negativeStart", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("positiveClamp", [], policy=budget_policy(1000L))
    }),
    0,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("regexpSearch", [], policy=budget_policy(1000L))
    }),
    -1,
  )
  expect_int32_result(
    catch_engine_error(() => {
      engine.call_json("utf16Position", [], policy=budget_policy(1000L))
    }),
    2,
  )
}

///|
pub fn assert_string_startswith_observes_the_bounded_execution_budget() -> Unit raise Error {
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
        policy=budget_policy(1000L),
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
pub fn assert_string_endswith_observes_the_bounded_execution_budget() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var large = \"a\".repeat(100000) + \"b\"; " +
    "var needle = \"a\".repeat(100000) + \"c\"; " +
    "function endsWithLateMismatch() { return large.endsWith(needle); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("endsWithLateMismatch", [], policy=budget_policy(1000L))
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
pub fn assert_string_localecompare_preserves_coercion_order() -> Unit raise Error {
  let engine = TestHost::new()
  engine.eval(
    "var receiver = { toString() { console.log('r'); return 'a'; } }; " +
    "var argument = { toString() { console.log('a'); return 'b'; } }; " +
    "function compareCoercions() { " +
    "return String.prototype.localeCompare.call(receiver, argument); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("compareCoercions", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("localeCompare guard must run after both conversions")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["r", "a"])
}
