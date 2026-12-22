///|
test "JSON.parse stops bounded execution before native parsing" {
  let engine = TestHost::new()
  engine.eval(
    "var jsonText = '\"' + 'a'.repeat(100000) + '\"'; " +
    "function parseLarge() { return JSON.parse(jsonText).length; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("parseLarge", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("JSON.parse silently bypassed bounded execution control")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "JSON.stringify stops bounded execution before native escaping" {
  let engine = TestHost::new()
  engine.eval(
    "var stringValue = 'a'.repeat(100000); " +
    "function stringifyLarge() { " +
    "return JSON.stringify(stringValue).length; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("stringifyLarge", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("JSON.stringify silently bypassed bounded execution control")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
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
      engine.call_json(
        "stringifyPrelude",
        [],
        policy=budget_policy(1000L),
      )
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
  let engine = TestHost::new()
  engine.eval(
    "var proxyEvents = ''; " +
    "var proxyRecord = Proxy.revocable([], { get(t, k) { " +
    "if (k === 'toJSON') proxyEvents += 't'; return t[k]; } }); " +
    "var rootProxy = proxyRecord.proxy; " +
    "function revokeRootProxy(key, value) { " +
    "if (key === '') { proxyRecord.revoke(); " +
    "return rootProxy; } return value; } " +
    "function stringifyRevokedProxy() { " +
    "return JSON.stringify(rootProxy, revokeRootProxy); } " +
    "function readProxyEvents() { return proxyEvents; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "stringifyRevokedProxy",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("revoked Proxy must report its IsArray TypeError")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
  json_inspect(engine.call_json("readProxyEvents", []), content="t")
}

///|
test "JSON.stringify treats callable Proxy as undefined without native progress" {
  let engine = TestHost::new()
  engine.eval(
    "var callableProxy = new Proxy(function() {}, {}); " +
    "function stringifyCallableProxy() { " +
    "return JSON.stringify(callableProxy); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "stringifyCallableProxy",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("callable Proxy must not enter native JSON progress")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="type-error")
      inspect(diagnostic.phase, content="conversion")
    }
  }
  let unbounded_kind = try {
    let _ = engine.call_json("stringifyCallableProxy", [])
    "completed"
  } catch {
    @js_engine.EngineError::TypeMismatch(..)
    | @js_engine.EngineError::ParseFailed(
      { kind: @js_engine.FailureKind::TypeError, .. },
    )
    | @js_engine.EngineError::Thrown(
      _,
      { kind: @js_engine.FailureKind::TypeError, .. },
    )
    | @js_engine.EngineError::Terminated(
      _,
      { kind: @js_engine.FailureKind::TypeError, .. },
    )
    | @js_engine.EngineError::HostFailed(
      _,
      { kind: @js_engine.FailureKind::TypeError, .. },
    )
    | @js_engine.EngineError::InvalidState(
      _,
      { kind: @js_engine.FailureKind::TypeError, .. },
    )
    | @js_engine.EngineError::ConversionFailed(
      { kind: @js_engine.FailureKind::TypeError, .. },
    ) => "type-error"
    _ => "other-error"
  }
  inspect(unbounded_kind, content="type-error")
}

///|
test "JSON.stringify observes boxed String ToPrimitive before native escaping" {
  let bounded = TestHost::new()
  bounded.eval(
    "var boxReplacement = 'a'.repeat(100000); " +
    "var box = new String('original'); " +
    "box[Symbol.toPrimitive] = function(hint) { " +
    "console.log(hint); return boxReplacement; }; " +
    "function stringifyBox() { return JSON.stringify(box); }",
  )
  match
    catch_engine_error(() => {
      bounded.call_json("stringifyBox", [], policy=budget_policy(1000L))
    }) {
    Ok(_) => fail("boxed String replacement must reach execution control")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(bounded.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(bounded.console.take_output(), content=["string"])

  let engine = TestHost::new()
  engine.eval(
    "var boxEvents = ''; " +
    "var boxReplacement = 'a'.repeat(100000); " +
    "var box = new String('original'); " +
    "box[Symbol.toPrimitive] = function(hint) { " +
    "boxEvents += hint; return boxReplacement; }; " +
    "function boxUsesReplacement() { " +
    "return JSON.stringify(box) === " +
    "JSON.stringify(boxReplacement); } " +
    "function readBoxEvents() { return boxEvents; } " +
    "var throwBox = new String('original'); " +
    "throwBox[Symbol.toPrimitive] = function(hint) { " +
    "boxEvents += hint; throw new Error('boxed conversion'); }; " +
    "function stringifyThrowBox() { " +
    "return JSON.stringify(throwBox); } " +
    "var fallbackBoxEvents = ''; " +
    "var fallbackBox = new String('original'); " +
    "fallbackBox.toString = function() { " +
    "fallbackBoxEvents += 't'; return boxReplacement; }; " +
    "function fallbackBoxUsesReplacement() { " +
    "return JSON.stringify(fallbackBox) === " +
    "JSON.stringify(boxReplacement); } " +
    "function readFallbackBoxEvents() { " +
    "return fallbackBoxEvents; }",
  )
  json_inspect(engine.call_json("boxUsesReplacement", []), content=true)
  match
    catch_engine_error(() => {
      engine.call_json(
        "stringifyThrowBox",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) =>
      fail("boxed String conversion throw must precede execution control")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
  json_inspect(
    engine.call_json("readBoxEvents", []),
    content="stringstring",
  )
  json_inspect(
    engine.call_json("fallbackBoxUsesReplacement", []),
    content=true,
  )
  json_inspect(
    engine.call_json("readFallbackBoxEvents", []),
    content="t",
  )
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
  engine.eval(
    "function stringifyNumber() { return JSON.stringify(1); }",
  )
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
      engine.call_json(
        "parseConversionThrows",
        [],
        policy=budget_policy(1000L),
      )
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
      engine.call_json(
        "parseReusableLarge",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("large JSON.parse unexpectedly completed")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match
    catch_engine_error(() => engine.call_json("parseReusableSmall", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval(
    "function parseReusableSmall() { return JSON.parse('3'); }",
  )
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
      engine.call_json(
        "stringifyContainer",
        [],
        policy=budget_policy(1000L),
      )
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
      engine.call_json(
        "emptyListStringify",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(value) => json_inspect(value, content="1")
    Err(diagnostic) => fail(diagnostic.message)
  }
  json_inspect(engine.call_json("readEmptyListEvents", []), content="t")
}
