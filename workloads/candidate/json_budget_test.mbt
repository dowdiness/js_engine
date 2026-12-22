///|
test "candidate JSON.parse stops bounded execution before native parsing" {
  let engine = TestHost::new()
  engine.eval(
    "var candidateJsonText = '\"' + 'a'.repeat(100000) + '\"'; " +
    "function candidateParseLarge() { " +
    "return JSON.parse(candidateJsonText); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "candidateParseLarge",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("candidate JSON.parse bypassed bounded execution control")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
test "candidate JSON.stringify stops bounded execution before native escaping" {
  let engine = TestHost::new()
  engine.eval(
    "var candidateStringValue = 'a'.repeat(100000); " +
    "function candidateStringifyLarge() { " +
    "return JSON.stringify(candidateStringValue); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "candidateStringifyLarge",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("candidate JSON.stringify bypassed bounded execution control")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="execution-limit")
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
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
  let engine = TestHost::new()
  engine.eval(
    "var candidateProxyEvents = ''; " +
    "var candidateProxyRecord = Proxy.revocable([], { get(t, k) { " +
    "if (k === 'toJSON') candidateProxyEvents += 't'; " +
    "return t[k]; } }); " +
    "var candidateRootProxy = candidateProxyRecord.proxy; " +
    "function candidateRevokeRootProxy(key, value) { " +
    "if (key === '') { candidateProxyRecord.revoke(); " +
    "return candidateRootProxy; } return value; } " +
    "function candidateStringifyRevokedProxy() { " +
    "return JSON.stringify(candidateRootProxy, " +
    "candidateRevokeRootProxy); } " +
    "function candidateReadProxyEvents() { " +
    "return candidateProxyEvents; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "candidateStringifyRevokedProxy",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) => fail("candidate revoked Proxy must report its IsArray TypeError")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
  json_inspect(
    engine.call_json("candidateReadProxyEvents", []),
    content="t",
  )
}

///|
test "candidate JSON.stringify treats callable Proxy as undefined without native progress" {
  let engine = TestHost::new()
  engine.eval(
    "var candidateCallableProxy = new Proxy(function() {}, {}); " +
    "function candidateStringifyCallableProxy() { " +
    "return JSON.stringify(candidateCallableProxy); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "candidateStringifyCallableProxy",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) =>
      fail("candidate callable Proxy must not enter native JSON progress")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="type-error")
      inspect(diagnostic.phase, content="conversion")
    }
  }
  let unbounded_kind = try {
    let _ = engine.call_json("candidateStringifyCallableProxy", [])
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
test "candidate JSON.stringify observes boxed String ToPrimitive before native escaping" {
  let bounded = TestHost::new()
  bounded.eval(
    "var candidateBoxReplacement = 'a'.repeat(100000); " +
    "var candidateBox = new String('original'); " +
    "candidateBox[Symbol.toPrimitive] = function(hint) { " +
    "console.log(hint); " +
    "return candidateBoxReplacement; }; " +
    "function candidateStringifyBox() { " +
    "return JSON.stringify(candidateBox); }",
  )
  match
    catch_engine_error(() => {
      bounded.call_json(
        "candidateStringifyBox",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) =>
      fail("candidate boxed String replacement must reach execution control")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(bounded.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(bounded.console.take_output(), content=["string"])

  let engine = TestHost::new()
  engine.eval(
    "var candidateBoxEvents = ''; " +
    "var candidateBoxReplacement = 'a'.repeat(100000); " +
    "var candidateBox = new String('original'); " +
    "candidateBox[Symbol.toPrimitive] = function(hint) { " +
    "candidateBoxEvents += hint; " +
    "return candidateBoxReplacement; }; " +
    "function candidateBoxUsesReplacement() { " +
    "return JSON.stringify(candidateBox) === " +
    "JSON.stringify(candidateBoxReplacement); } " +
    "function candidateReadBoxEvents() { " +
    "return candidateBoxEvents; } " +
    "var candidateThrowBox = new String('original'); " +
    "candidateThrowBox[Symbol.toPrimitive] = function(hint) { " +
    "candidateBoxEvents += hint; " +
    "throw new Error('boxed conversion'); }; " +
    "function candidateStringifyThrowBox() { " +
    "return JSON.stringify(candidateThrowBox); } " +
    "var candidateFallbackBoxEvents = ''; " +
    "var candidateFallbackBox = new String('original'); " +
    "candidateFallbackBox.toString = function() { " +
    "candidateFallbackBoxEvents += 't'; " +
    "return candidateBoxReplacement; }; " +
    "function candidateFallbackBoxUsesReplacement() { " +
    "return JSON.stringify(candidateFallbackBox) === " +
    "JSON.stringify(candidateBoxReplacement); } " +
    "function candidateReadFallbackBoxEvents() { " +
    "return candidateFallbackBoxEvents; }",
  )
  json_inspect(
    engine.call_json("candidateBoxUsesReplacement", []),
    content=true,
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "candidateStringifyThrowBox",
        [],
        policy=budget_policy(1000L),
      )
    }) {
    Ok(_) =>
      fail("candidate boxed String conversion throw must precede control")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
  json_inspect(
    engine.call_json("candidateReadBoxEvents", []),
    content="stringstring",
  )
  json_inspect(
    engine.call_json("candidateFallbackBoxUsesReplacement", []),
    content=true,
  )
  json_inspect(
    engine.call_json("candidateReadFallbackBoxEvents", []),
    content="t",
  )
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
    catch_engine_error(() => {
      engine.call_json("candidateParseReusableSmall", [])
    }) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval(
    "function candidateParseReusableSmall() { return JSON.parse('3'); }",
  )
  json_inspect(
    fresh.call_json("candidateParseReusableSmall", []),
    content=3,
  )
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
