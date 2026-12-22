///|
test "JSON.parse stops bounded execution before native parsing" {
  @budget_suite.assert_json_parse_stops_bounded_execution_before_native_parsing()
}

///|
test "JSON.stringify stops bounded execution before native escaping" {
  @budget_suite.assert_json_stringify_stops_bounded_execution_before_native_escaping()
}

///|
test "JSON.parse coerces input before the execution-control boundary" {
  let engine = TestHost::new()
  engine.eval(
    "var prebuiltParseText = '\"' + 'a'.repeat(100000) + '\"'; " +
    "var parseInput = { toString() { " +
    "console.log('s'); return prebuiltParseText; } }; " +
    "function parsePrelude() { " +
    "return JSON.parse(parseInput, function() { " +
    "console.log('r'); return 0; }); }",
  )
  let stopped = match
    catch_engine_error(() => {
      engine.call_json("parsePrelude", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => false
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      true
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["s"])
  assert_true(stopped)
}

///|
test "JSON.stringify runs root protocol before the execution-control boundary" {
  let engine = TestHost::new()
  engine.eval(
    "var prebuiltStringValue = 'a'.repeat(100000); " +
    "var root = { toJSON() { console.log('t'); " +
    "return prebuiltStringValue; } }; " +
    "function stringifyPrelude() { " +
    "return JSON.stringify(root, function(key, value) { " +
    "console.log('r'); return value; }); }",
  )
  let stopped = match
    catch_engine_error(() => {
      engine.call_json("stringifyPrelude", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => false
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      true
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["t", "r"])
  assert_true(stopped)
}

///|
test "JSON.stringify preserves revoked Proxy IsArray error precedence" {
  @budget_suite.assert_json_stringify_preserves_revoked_proxy_isarray_error_precedence()
}

///|
test "JSON.stringify treats callable Proxy as undefined without native progress" {
  @budget_suite.assert_json_stringify_treats_callable_proxy_as_undefined_without_native_progress()
}

///|
test "JSON.stringify observes boxed String ToPrimitive before native escaping" {
  @budget_suite.assert_json_stringify_observes_boxed_string_toprimitive_before_native_escaping()
}

///|
test "JSON.stringify replacer list stops before first element Get" {
  let engine = TestHost::new()
  engine.eval(
    "var listTarget = ['x']; " +
    "var list = new Proxy(listTarget, { get(t, k) { " +
    "if (k === 'length') console.log('l'); " +
    "if (k === '0') console.log('g'); return t[k]; } }); " +
    "var listRoot = { toJSON() { console.log('t'); " +
    "return { x: 1 }; } }; " +
    "function stringifyList() { " +
    "return JSON.stringify(listRoot, list); }",
  )
  let stopped = match
    catch_engine_error(() => {
      engine.call_json("stringifyList", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => false
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      true
    }
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["l"])
  assert_true(stopped)
}

///|
test "JSON.stringify trivial primitive remains bounded without native-progress control" {
  let engine = TestHost::new()
  engine.eval("function stringifyNumber() { return JSON.stringify(1); }")
  match
    catch_engine_error(() => {
      engine.call_json("stringifyNumber", [], policy=budget_policy(1000L))
    }) {
    Ok(value) => json_inspect(value, content="1")
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "JSON.parse conversion throws before the execution-control boundary" {
  let engine = TestHost::new()
  engine.eval(
    "var badParseInput = { toString() { throw new Error('input'); } }; " +
    "function parseConversionThrows() { " +
    "return JSON.parse(badParseInput); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("parseConversionThrows", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("JSON.parse conversion must precede execution control")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
}

///|
test "JSON.parse rejection faults Agent" {
  let engine = TestHost::new()
  engine.eval(
    "var reusableParseText = 'a'.repeat(100000); " +
    "function parseReusableLarge() { " +
    "return JSON.parse('\"' + reusableParseText + '\"'); } " +
    "function parseReusableSmall() { return JSON.parse('3'); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("parseReusableLarge", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("large JSON.parse unexpectedly completed")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match catch_engine_error(() => engine.call_json("parseReusableSmall", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval("function parseReusableSmall() { return JSON.parse('3'); }")
  json_inspect(fresh.call_json("parseReusableSmall", []), content=3)
}

///|
test "JSON.stringify root container stops bounded execution before traversal" {
  let engine = TestHost::new()
  engine.eval(
    "var largeJsonArray = Array(100000); " +
    "function stringifyContainer() { " +
    "return JSON.stringify(largeJsonArray); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("stringifyContainer", [], policy=budget_policy(1000L))
    }) {
    Ok(_) =>
      fail(
        "JSON.stringify container traversal bypassed bounded execution control",
      )
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
}

///|
test "JSON.stringify empty replacer list keeps its fast path" {
  let engine = TestHost::new()
  engine.eval(
    "var emptyListEvents = ''; " +
    "var emptyListRoot = { toJSON() { " +
    "emptyListEvents += 't'; return 1; } }; " +
    "function emptyListStringify() { " +
    "return JSON.stringify(emptyListRoot, []); } " +
    "function readEmptyListEvents() { return emptyListEvents; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("emptyListStringify", [], policy=budget_policy(1000L))
    }) {
    Ok(value) => json_inspect(value, content="1")
    Err(diagnostic) => fail(diagnostic.message)
  }
  json_inspect(engine.call_json("readEmptyListEvents", []), content="t")
}
