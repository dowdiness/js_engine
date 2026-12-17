///|
fn issue_976_candidate_policy() -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      1000L,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid candidate JSON execution policy")
  }
}

///|
test "candidate JSON.parse stops bounded execution before native parsing" {
  let engine = TestHost::new()
  engine.eval(
    "var issue976CandidateJsonText = '\"' + 'a'.repeat(100000) + '\"'; " +
    "function issue976CandidateParseLarge() { " +
    "return JSON.parse(issue976CandidateJsonText); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976CandidateParseLarge",
        [],
        policy=issue_976_candidate_policy(),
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
    "var issue976CandidateStringValue = 'a'.repeat(100000); " +
    "function issue976CandidateStringifyLarge() { " +
    "return JSON.stringify(issue976CandidateStringValue); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976CandidateStringifyLarge",
        [],
        policy=issue_976_candidate_policy(),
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
    "var issue976CandidateStringValue = 'a'.repeat(100000); " +
    "var issue976CandidateRoot = { toJSON() { console.log('t'); " +
    "return issue976CandidateStringValue; } }; " +
    "function issue976CandidateStringifyPrelude() { " +
    "return JSON.stringify(issue976CandidateRoot, function(key, value) { " +
    "console.log('r'); return value; }); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976CandidateStringifyPrelude",
        [],
        policy=issue_976_candidate_policy(),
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
    "var issue976CandidateProxyEvents = ''; " +
    "var issue976CandidateProxyRecord = Proxy.revocable([], { get(t, k) { " +
    "if (k === 'toJSON') issue976CandidateProxyEvents += 't'; " +
    "return t[k]; } }); " +
    "var issue976CandidateRootProxy = issue976CandidateProxyRecord.proxy; " +
    "function issue976CandidateRevokeRootProxy(key, value) { " +
    "if (key === '') { issue976CandidateProxyRecord.revoke(); " +
    "return issue976CandidateRootProxy; } return value; } " +
    "function issue976CandidateStringifyRevokedProxy() { " +
    "return JSON.stringify(issue976CandidateRootProxy, " +
    "issue976CandidateRevokeRootProxy); } " +
    "function issue976CandidateReadProxyEvents() { " +
    "return issue976CandidateProxyEvents; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976CandidateStringifyRevokedProxy",
        [],
        policy=issue_976_candidate_policy(),
      )
    }) {
    Ok(_) => fail("candidate revoked Proxy must report its IsArray TypeError")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
  json_inspect(
    engine.call_json("issue976CandidateReadProxyEvents", []),
    content="t",
  )
}

///|
test "candidate JSON.stringify treats callable Proxy as undefined without native progress" {
  let engine = TestHost::new()
  engine.eval(
    "var issue976CandidateCallableProxy = new Proxy(function() {}, {}); " +
    "function issue976CandidateStringifyCallableProxy() { " +
    "return JSON.stringify(issue976CandidateCallableProxy); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976CandidateStringifyCallableProxy",
        [],
        policy=issue_976_candidate_policy(),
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
    let _ = engine.call_json("issue976CandidateStringifyCallableProxy", [])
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
    "var issue976CandidateBoxReplacement = 'a'.repeat(100000); " +
    "var issue976CandidateBox = new String('original'); " +
    "issue976CandidateBox[Symbol.toPrimitive] = function(hint) { " +
    "console.log(hint); " +
    "return issue976CandidateBoxReplacement; }; " +
    "function issue976CandidateStringifyBox() { " +
    "return JSON.stringify(issue976CandidateBox); }",
  )
  match
    catch_engine_error(() => {
      bounded.call_json(
        "issue976CandidateStringifyBox",
        [],
        policy=issue_976_candidate_policy(),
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
    "var issue976CandidateBoxEvents = ''; " +
    "var issue976CandidateBoxReplacement = 'a'.repeat(100000); " +
    "var issue976CandidateBox = new String('original'); " +
    "issue976CandidateBox[Symbol.toPrimitive] = function(hint) { " +
    "issue976CandidateBoxEvents += hint; " +
    "return issue976CandidateBoxReplacement; }; " +
    "function issue976CandidateBoxUsesReplacement() { " +
    "return JSON.stringify(issue976CandidateBox) === " +
    "JSON.stringify(issue976CandidateBoxReplacement); } " +
    "function issue976CandidateReadBoxEvents() { " +
    "return issue976CandidateBoxEvents; } " +
    "var issue976CandidateThrowBox = new String('original'); " +
    "issue976CandidateThrowBox[Symbol.toPrimitive] = function(hint) { " +
    "issue976CandidateBoxEvents += hint; " +
    "throw new Error('boxed conversion'); }; " +
    "function issue976CandidateStringifyThrowBox() { " +
    "return JSON.stringify(issue976CandidateThrowBox); } " +
    "var issue976CandidateFallbackBoxEvents = ''; " +
    "var issue976CandidateFallbackBox = new String('original'); " +
    "issue976CandidateFallbackBox.toString = function() { " +
    "issue976CandidateFallbackBoxEvents += 't'; " +
    "return issue976CandidateBoxReplacement; }; " +
    "function issue976CandidateFallbackBoxUsesReplacement() { " +
    "return JSON.stringify(issue976CandidateFallbackBox) === " +
    "JSON.stringify(issue976CandidateBoxReplacement); } " +
    "function issue976CandidateReadFallbackBoxEvents() { " +
    "return issue976CandidateFallbackBoxEvents; }",
  )
  json_inspect(
    engine.call_json("issue976CandidateBoxUsesReplacement", []),
    content=true,
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976CandidateStringifyThrowBox",
        [],
        policy=issue_976_candidate_policy(),
      )
    }) {
    Ok(_) =>
      fail("candidate boxed String conversion throw must precede control")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
  json_inspect(
    engine.call_json("issue976CandidateReadBoxEvents", []),
    content="stringstring",
  )
  json_inspect(
    engine.call_json("issue976CandidateFallbackBoxUsesReplacement", []),
    content=true,
  )
  json_inspect(
    engine.call_json("issue976CandidateReadFallbackBoxEvents", []),
    content="t",
  )
}

///|
test "candidate JSON.stringify trivial primitive remains bounded" {
  let engine = TestHost::new()
  engine.eval(
    "function issue976CandidateStringifyNumber() { return JSON.stringify(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976CandidateStringifyNumber",
        [],
        policy=issue_976_candidate_policy(),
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
    "var issue976CandidateReusableText = '\"' + 'a'.repeat(100000) + '\"'; " +
    "function issue976CandidateParseReusableLarge() { " +
    "return JSON.parse(issue976CandidateReusableText); } " +
    "function issue976CandidateParseReusableSmall() { return JSON.parse('3'); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976CandidateParseReusableLarge",
        [],
        policy=issue_976_candidate_policy(),
      )
    }) {
    Ok(_) => fail("candidate JSON.parse unexpectedly completed")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match
    catch_engine_error(() => {
      engine.call_json("issue976CandidateParseReusableSmall", [])
    }) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval(
    "function issue976CandidateParseReusableSmall() { return JSON.parse('3'); }",
  )
  json_inspect(
    fresh.call_json("issue976CandidateParseReusableSmall", []),
    content=3,
  )
}

///|
test "candidate JSON.stringify replacer list stops after length and before first Get" {
  let engine = TestHost::new()
  engine.eval(
    "var issue976CandidateListTarget = ['x']; " +
    "var issue976CandidateList = new Proxy(issue976CandidateListTarget, { get(t, k) { " +
    "if (k === 'length') console.log('l'); " +
    "if (k === '0') console.log('g'); return t[k]; } }); " +
    "var issue976CandidateListRoot = { toJSON() { " +
    "console.log('t'); return { x: 1 }; } }; " +
    "function issue976CandidateStringifyList() { " +
    "return JSON.stringify(issue976CandidateListRoot, issue976CandidateList); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976CandidateStringifyList",
        [],
        policy=issue_976_candidate_policy(),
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
    "var issue976CandidateBadParseInput = { " +
    "toString() { throw new Error('input'); } }; " +
    "function issue976CandidateParseConversionThrows() { " +
    "return JSON.parse(issue976CandidateBadParseInput); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976CandidateParseConversionThrows",
        [],
        policy=issue_976_candidate_policy(),
      )
    }) {
    Ok(_) =>
      fail("candidate JSON.parse conversion must precede execution control")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
}
