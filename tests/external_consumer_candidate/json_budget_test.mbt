///|
test "candidate JSON.parse stops bounded execution before native parsing" {
  @budget_suite.assert_json_parse_stops_bounded_execution_before_native_parsing()
}

///|
test "candidate JSON.stringify stops bounded execution before native escaping" {
  @budget_suite.assert_json_stringify_stops_bounded_execution_before_native_escaping()
}

///|
test "candidate JSON.stringify preserves root protocol ordering before execution control" {
  let engine = TestHost::new()
  engine.eval(
    "var candidateStringValue = 'a'.repeat(100000); " +
    "var candidateRoot = { toJSON() { console.log('t'); " +
    "return candidateStringValue; } }; " +
    "function candidateStringifyPrelude() { " +
    "return JSON.stringify(candidateRoot, function(key, value) { " +
    "console.log('r'); return value; }); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "candidateStringifyPrelude",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) =>
      fail("candidate root serialization bypassed bounded execution control")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["t", "r"])
}

///|
test "candidate JSON.stringify preserves revoked Proxy IsArray error precedence" {
  @budget_suite.assert_json_stringify_preserves_revoked_proxy_isarray_error_precedence()
}

///|
test "candidate JSON.stringify treats callable Proxy as undefined without native progress" {
  @budget_suite.assert_json_stringify_treats_callable_proxy_as_undefined_without_native_progress()
}

///|
test "candidate JSON.stringify observes boxed String ToPrimitive before native escaping" {
  @budget_suite.assert_json_stringify_observes_boxed_string_toprimitive_before_native_escaping()
}

///|
test "candidate JSON.stringify trivial primitive remains bounded" {
  let engine = TestHost::new()
  engine.eval(
    "function candidateStringifyNumber() { return JSON.stringify(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "candidateStringifyNumber",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(value) => json_inspect(value, content="1")
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "candidate JSON.parse execution-control stop faults Agent" {
  let engine = TestHost::new()
  engine.eval(
    "var candidateReusableText = '\"' + 'a'.repeat(100000) + '\"'; " +
    "function candidateParseReusableLarge() { " +
    "return JSON.parse(candidateReusableText); } " +
    "function candidateParseReusableSmall() { return JSON.parse('3'); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "candidateParseReusableLarge",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("candidate JSON.parse unexpectedly completed")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match
    catch_engine_error(() => engine.call_json("candidateParseReusableSmall", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval(
    "function candidateParseReusableSmall() { return JSON.parse('3'); }",
  )
  json_inspect(fresh.call_json("candidateParseReusableSmall", []), content=3)
}

///|
test "candidate JSON.stringify replacer list stops after length and before first Get" {
  let engine = TestHost::new()
  engine.eval(
    "var candidateListTarget = ['x']; " +
    "var candidateList = new Proxy(candidateListTarget, { get(t, k) { " +
    "if (k === 'length') console.log('l'); " +
    "if (k === '0') console.log('g'); return t[k]; } }); " +
    "var candidateListRoot = { toJSON() { " +
    "console.log('t'); return { x: 1 }; } }; " +
    "function candidateStringifyList() { " +
    "return JSON.stringify(candidateListRoot, candidateList); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "candidateStringifyList",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("candidate replacer-list traversal unexpectedly completed")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(engine.console.take_output(), content=["l"])
}

///|
test "candidate JSON.parse conversion throws before execution control" {
  let engine = TestHost::new()
  engine.eval(
    "var candidateBadParseInput = { " +
    "toString() { throw new Error('input'); } }; " +
    "function candidateParseConversionThrows() { " +
    "return JSON.parse(candidateBadParseInput); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "candidateParseConversionThrows",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) =>
      fail("candidate JSON.parse conversion must precede execution control")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
}
