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
  @budget_suite.assert_json_stringify_preserves_root_protocol_ordering_before_execution_control()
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
  @budget_suite.assert_json_stringify_replacer_list_stops_before_first_get()
}

///|
test "JSON.stringify trivial primitive remains bounded without native-progress control" {
  @budget_suite.assert_json_stringify_trivial_primitive_remains_bounded()
}

///|
test "JSON.parse conversion throws before the execution-control boundary" {
  @budget_suite.assert_json_parse_conversion_throws_before_execution_control()
}

///|
test "JSON.parse rejection faults Agent" {
  @budget_suite.assert_json_parse_execution_control_stop_faults_agent()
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
