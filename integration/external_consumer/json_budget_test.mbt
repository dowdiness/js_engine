///|
fn issue_976_policy() -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      1000L,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid issue-976 execution policy")
  }
}

///|
test "JSON.parse stops bounded execution before native parsing" {
  let engine = TestHost::new()
  engine.eval(
    "var issue976JsonText = '\"' + 'a'.repeat(100000) + '\"'; " +
    "function issue976ParseLarge() { return JSON.parse(issue976JsonText).length; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("issue976ParseLarge", [], policy=issue_976_policy())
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
    "var issue976StringValue = 'a'.repeat(100000); " +
    "function issue976StringifyLarge() { " +
    "return JSON.stringify(issue976StringValue).length; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("issue976StringifyLarge", [], policy=issue_976_policy())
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
    "var issue976PrebuiltParseText = '\"' + 'a'.repeat(100000) + '\"'; " +
    "var issue976ParseInput = { toString() { " +
    "console.log('s'); return issue976PrebuiltParseText; } }; " +
    "function issue976ParsePrelude() { " +
    "return JSON.parse(issue976ParseInput, function() { " +
    "console.log('r'); return 0; }); }",
  )
  let stopped = match
    catch_engine_error(() => {
      engine.call_json("issue976ParsePrelude", [], policy=issue_976_policy())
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
    "var issue976PrebuiltStringValue = 'a'.repeat(100000); " +
    "var issue976Root = { toJSON() { console.log('t'); " +
    "return issue976PrebuiltStringValue; } }; " +
    "function issue976StringifyPrelude() { " +
    "return JSON.stringify(issue976Root, function(key, value) { " +
    "console.log('r'); return value; }); }",
  )
  let stopped = match
    catch_engine_error(() => {
      engine.call_json(
        "issue976StringifyPrelude",
        [],
        policy=issue_976_policy(),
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
    "var issue976ProxyEvents = ''; " +
    "var issue976ProxyRecord = Proxy.revocable([], { get(t, k) { " +
    "if (k === 'toJSON') issue976ProxyEvents += 't'; return t[k]; } }); " +
    "var issue976RootProxy = issue976ProxyRecord.proxy; " +
    "function issue976RevokeRootProxy(key, value) { " +
    "if (key === '') { issue976ProxyRecord.revoke(); " +
    "return issue976RootProxy; } return value; } " +
    "function issue976StringifyRevokedProxy() { " +
    "return JSON.stringify(issue976RootProxy, issue976RevokeRootProxy); } " +
    "function issue976ReadProxyEvents() { return issue976ProxyEvents; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976StringifyRevokedProxy",
        [],
        policy=issue_976_policy(),
      )
    }) {
    Ok(_) => fail("revoked Proxy must report its IsArray TypeError")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
  json_inspect(engine.call_json("issue976ReadProxyEvents", []), content="t")
}

///|
test "JSON.stringify treats callable Proxy as undefined without native progress" {
  let engine = TestHost::new()
  engine.eval(
    "var issue976CallableProxy = new Proxy(function() {}, {}); " +
    "function issue976StringifyCallableProxy() { " +
    "return JSON.stringify(issue976CallableProxy); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976StringifyCallableProxy",
        [],
        policy=issue_976_policy(),
      )
    }) {
    Ok(_) => fail("callable Proxy must not enter native JSON progress")
    Err(diagnostic) => {
      inspect(diagnostic.kind, content="type-error")
      inspect(diagnostic.phase, content="conversion")
    }
  }
  let unbounded_kind = try {
    let _ = engine.call_json("issue976StringifyCallableProxy", [])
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
    "var issue976BoxReplacement = 'a'.repeat(100000); " +
    "var issue976Box = new String('original'); " +
    "issue976Box[Symbol.toPrimitive] = function(hint) { " +
    "console.log(hint); return issue976BoxReplacement; }; " +
    "function issue976StringifyBox() { return JSON.stringify(issue976Box); }",
  )
  match
    catch_engine_error(() => {
      bounded.call_json("issue976StringifyBox", [], policy=issue_976_policy())
    }) {
    Ok(_) => fail("boxed String replacement must reach execution control")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(bounded.agent.state(), @js_engine.AgentState::Faulted)
  json_inspect(bounded.console.take_output(), content=["string"])

  let engine = TestHost::new()
  engine.eval(
    "var issue976BoxEvents = ''; " +
    "var issue976BoxReplacement = 'a'.repeat(100000); " +
    "var issue976Box = new String('original'); " +
    "issue976Box[Symbol.toPrimitive] = function(hint) { " +
    "issue976BoxEvents += hint; return issue976BoxReplacement; }; " +
    "function issue976BoxUsesReplacement() { " +
    "return JSON.stringify(issue976Box) === " +
    "JSON.stringify(issue976BoxReplacement); } " +
    "function issue976ReadBoxEvents() { return issue976BoxEvents; } " +
    "var issue976ThrowBox = new String('original'); " +
    "issue976ThrowBox[Symbol.toPrimitive] = function(hint) { " +
    "issue976BoxEvents += hint; throw new Error('boxed conversion'); }; " +
    "function issue976StringifyThrowBox() { " +
    "return JSON.stringify(issue976ThrowBox); } " +
    "var issue976FallbackBoxEvents = ''; " +
    "var issue976FallbackBox = new String('original'); " +
    "issue976FallbackBox.toString = function() { " +
    "issue976FallbackBoxEvents += 't'; return issue976BoxReplacement; }; " +
    "function issue976FallbackBoxUsesReplacement() { " +
    "return JSON.stringify(issue976FallbackBox) === " +
    "JSON.stringify(issue976BoxReplacement); } " +
    "function issue976ReadFallbackBoxEvents() { " +
    "return issue976FallbackBoxEvents; }",
  )
  json_inspect(engine.call_json("issue976BoxUsesReplacement", []), content=true)
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976StringifyThrowBox",
        [],
        policy=issue_976_policy(),
      )
    }) {
    Ok(_) =>
      fail("boxed String conversion throw must precede execution control")
    Err(diagnostic) => inspect(diagnostic.kind, content="javascript-exception")
  }
  json_inspect(
    engine.call_json("issue976ReadBoxEvents", []),
    content="stringstring",
  )
  json_inspect(
    engine.call_json("issue976FallbackBoxUsesReplacement", []),
    content=true,
  )
  json_inspect(
    engine.call_json("issue976ReadFallbackBoxEvents", []),
    content="t",
  )
}

///|
test "JSON.stringify replacer list stops before first element Get" {
  let engine = TestHost::new()
  engine.eval(
    "var issue976ListTarget = ['x']; " +
    "var issue976List = new Proxy(issue976ListTarget, { get(t, k) { " +
    "if (k === 'length') console.log('l'); " +
    "if (k === '0') console.log('g'); return t[k]; } }); " +
    "var issue976ListRoot = { toJSON() { console.log('t'); " +
    "return { x: 1 }; } }; " +
    "function issue976StringifyList() { " +
    "return JSON.stringify(issue976ListRoot, issue976List); }",
  )
  let stopped = match
    catch_engine_error(() => {
      engine.call_json("issue976StringifyList", [], policy=issue_976_policy())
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
    "function issue976StringifyNumber() { return JSON.stringify(1); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json("issue976StringifyNumber", [], policy=issue_976_policy())
    }) {
    Ok(value) => json_inspect(value, content="1")
    Err(diagnostic) => fail(diagnostic.message)
  }
}

///|
test "JSON.parse conversion throws before the execution-control boundary" {
  let engine = TestHost::new()
  engine.eval(
    "var issue976BadParseInput = { toString() { throw new Error('input'); } }; " +
    "function issue976ParseConversionThrows() { " +
    "return JSON.parse(issue976BadParseInput); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976ParseConversionThrows",
        [],
        policy=issue_976_policy(),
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
    "var issue976ReusableParseText = 'a'.repeat(100000); " +
    "function issue976ParseReusableLarge() { " +
    "return JSON.parse('\"' + issue976ReusableParseText + '\"'); } " +
    "function issue976ParseReusableSmall() { return JSON.parse('3'); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976ParseReusableLarge",
        [],
        policy=issue_976_policy(),
      )
    }) {
    Ok(_) => fail("large JSON.parse unexpectedly completed")
    Err(diagnostic) => inspect(diagnostic.kind, content="execution-limit")
  }
  assert_eq(engine.agent.state(), @js_engine.AgentState::Faulted)
  match
    catch_engine_error(() => engine.call_json("issue976ParseReusableSmall", [])) {
    Ok(_) => fail("expected faulted Agent to reject follow-up call")
    Err(diagnostic) => inspect(diagnostic.kind, content="invalid-state")
  }
  let fresh = TestHost::new()
  fresh.eval(
    "function issue976ParseReusableSmall() { return JSON.parse('3'); }",
  )
  json_inspect(fresh.call_json("issue976ParseReusableSmall", []), content=3)
}

///|
test "JSON.stringify root container stops bounded execution before traversal" {
  let engine = TestHost::new()
  engine.eval(
    "var issue976LargeJsonArray = Array(100000); " +
    "function issue976StringifyContainer() { " +
    "return JSON.stringify(issue976LargeJsonArray); }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976StringifyContainer",
        [],
        policy=issue_976_policy(),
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
    "var issue976EmptyListEvents = ''; " +
    "var issue976EmptyListRoot = { toJSON() { " +
    "issue976EmptyListEvents += 't'; return 1; } }; " +
    "function issue976EmptyListStringify() { " +
    "return JSON.stringify(issue976EmptyListRoot, []); } " +
    "function issue976ReadEmptyListEvents() { return issue976EmptyListEvents; }",
  )
  match
    catch_engine_error(() => {
      engine.call_json(
        "issue976EmptyListStringify",
        [],
        policy=issue_976_policy(),
      )
    }) {
    Ok(value) => json_inspect(value, content="1")
    Err(diagnostic) => fail(diagnostic.message)
  }
  json_inspect(engine.call_json("issue976ReadEmptyListEvents", []), content="t")
}
