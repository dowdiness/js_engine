///|
test "own-key materialization respects the bounded call budget" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let source =
    #|var source = {};
    #|for (var i = 0; i < 5000; i++) source["key" + i] = i;
    #|function enumerate() { return Reflect.ownKeys(source).length; }
  let _ = realm.eval(source)
  let policy = match
    @js_engine.ExecutionPolicy::new(
      1000L,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  try {
    let result = realm["enumerate"].call([], policy~).to_json()
    fail("own-key materialization completed: " + result.stringify())
  } catch {
    err => {
      let diagnostic = match err {
        @js_engine.EngineError::Terminated(_, d)
        | @js_engine.EngineError::Thrown(_, d)
        | @js_engine.EngineError::ParseFailed(d)
        | @js_engine.EngineError::HostFailed(_, d)
        | @js_engine.EngineError::InvalidState(_, d) => d
        _ => raise err
      }
      assert_eq(diagnostic.kind, @js_engine.FailureKind::ExecutionLimit)
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
}

///|
fn own_key_consumer_policy() -> @js_engine.ExecutionPolicy raise Error {
  match
    @js_engine.ExecutionPolicy::new(
      1000L,
      100L,
      @js_engine.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid own-key consumer policy")
  }
}

///|
test "public own-key consumers expose bounded progress across prepared sources" {
  let setup =
    #|function makeLargeObject() {
    #|  var result = {};
    #|  for (var i = 0; i < 5000; i++) result["key" + i] = i;
    #|  return result;
    #|}
    #|function makeDefinitions() {
    #|  var result = {};
    #|  for (var i = 0; i < 5000; i++) result["key" + i] = {
    #|    value: i, enumerable: true, configurable: true, writable: true
    #|  };
    #|  return result;
    #|}
    #|function makeSymbolObject() {
    #|  var result = {};
    #|  for (var i = 0; i < 2000; i++) result[Symbol("symbol" + i)] = i;
    #|  return result;
    #|}
    #|var source = makeLargeObject();
    #|var definitions = makeDefinitions();
    #|var symbolSource = makeSymbolObject();
    #|var sparseSource = new Array(5000);
    #|sparseSource[4999] = 1;
    #|var asciiSource = "a".repeat(5000);
    #|var typedSource = new Uint8Array(5000);
    #|var freezeTarget = makeLargeObject();
    #|var sealTarget = makeLargeObject();
    #|var frozenTarget = makeLargeObject();
    #|var sealedTarget = makeLargeObject();
    #|Object.freeze(frozenTarget);
    #|Object.seal(sealedTarget);
    #|function keysLarge() { return Object.keys(source).length; }
    #|function valuesLarge() { return Object.values(source).length; }
    #|function entriesLarge() { return Object.entries(source).length; }
    #|function ownNamesLarge() { return Object.getOwnPropertyNames(source).length; }
    #|function ownSymbolsLarge() { return Object.getOwnPropertySymbols(symbolSource).length; }
    #|function descriptorsLarge() {
    #|  return Object.getOwnPropertyNames(Object.getOwnPropertyDescriptors(source)).length;
    #|}
    #|function definePropertiesLarge() {
    #|  var target = {};
    #|  Object.defineProperties(target, definitions);
    #|  return target.key4999;
    #|}
    #|function assignLarge() {
    #|  var target = {};
    #|  Object.assign(target, source);
    #|  return target.key4999;
    #|}
    #|function enumerateLarge() { return Reflect.ownKeys(source).length; }
    #|function restLarge() {
    #|  var { ...copy } = source;
    #|  return copy.key4999;
    #|}
    #|function spreadLarge() {
    #|  var copy = { ...source };
    #|  return copy.key4999;
    #|}
    #|function forInLarge() {
    #|  for (var key in source) return 1;
    #|  return 0;
    #|}
    #|function freezeLarge() { return Object.freeze(freezeTarget) === freezeTarget; }
    #|function sealLarge() { return Object.seal(sealTarget) === sealTarget; }
    #|function isFrozenLarge() { return Object.isFrozen(frozenTarget); }
    #|function isSealedLarge() { return Object.isSealed(sealedTarget); }
    #|function sparseOwnKeysLarge() { return Reflect.ownKeys(sparseSource).length; }
    #|function asciiNamesLarge() { return Object.getOwnPropertyNames(asciiSource).length; }
    #|function typedOwnKeysLarge() { return Reflect.ownKeys(typedSource).length; }
    #|function afterOwnKeyLimit() { return 1; }
  let baseline_agent = @js_engine.Agent()
  let baseline_realm = baseline_agent.create_realm()
  ignore(baseline_realm.eval(setup))
  json_inspect(
    baseline_realm["enumerateLarge"].call([]).to_json(),
    content=5000,
  )
  let cases = [
    ("keys", "keysLarge"),
    ("values", "valuesLarge"),
    ("entries", "entriesLarge"),
    ("own-names", "ownNamesLarge"),
    ("own-symbols", "ownSymbolsLarge"),
    ("descriptors", "descriptorsLarge"),
    ("define-properties", "definePropertiesLarge"),
    ("assign", "assignLarge"),
    ("reflect-own-keys", "enumerateLarge"),
    ("rest", "restLarge"),
    ("spread", "spreadLarge"),
    ("for-in", "forInLarge"),
    ("freeze", "freezeLarge"),
    ("seal", "sealLarge"),
    ("is-frozen", "isFrozenLarge"),
    ("is-sealed", "isSealedLarge"),
    ("sparse-array", "sparseOwnKeysLarge"),
    ("ascii-string", "asciiNamesLarge"),
    ("typed-array", "typedOwnKeysLarge"),
  ]
  let outcomes : Array[String] = []
  let mut last_faulted : @js_engine.Realm? = None
  for case in cases {
    let (label, function_name) = case
    let agent = @js_engine.Agent()
    let realm = agent.create_realm()
    ignore(realm.eval(setup))
    let outcome = try {
      let value = realm[function_name]
        .call([], policy=own_key_consumer_policy())
        .to_json()
      label + "=completed:" + value.stringify()
    } catch {
      err => {
        let diagnostic = match err {
          @js_engine.EngineError::Terminated(_, d)
          | @js_engine.EngineError::Thrown(_, d)
          | @js_engine.EngineError::ParseFailed(d)
          | @js_engine.EngineError::HostFailed(_, d)
          | @js_engine.EngineError::InvalidState(_, d) => d
          _ => raise err
        }
        assert_eq(agent.state(), @js_engine.AgentState::Faulted)
        let pending = if diagnostic.pending_jobs is @js_engine.PendingJobs::None {
          "none"
        } else {
          "present"
        }
        label + "=" + diagnostic.kind.to_string() + ":" + pending
      }
    }
    outcomes.push(outcome)
    last_faulted = Some(realm)
  }
  let faulted_realm = last_faulted.unwrap()
  let reuse = try {
    let value = faulted_realm["afterOwnKeyLimit"]
      .call([], policy=own_key_consumer_policy())
      .to_json()
    "reuse=" + value.stringify()
  } catch {
    @js_engine.EngineError::InvalidState(Faulted, diagnostic) =>
      "faulted=" + diagnostic.kind.to_string()
    err => raise err
  }
  outcomes.push(reuse)
  let expected = cases.map(case => case.0 + "=execution-limit:none")
  expected.push("faulted=invalid-state")
  assert_eq(outcomes.join("|"), expected.join("|"))
}

///|
test "Object.assign charges each source argument before conversion" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let _ = realm.eval("var assignNative = Object.assign;")
  let args : Array[&@js_engine.IntoValue] = [Json::object({})]
  for _ in 0..<5000 {
    args.push(Json::null())
  }
  try {
    let value = realm["assignNative"]
      .call(args, policy=own_key_consumer_policy())
      .to_json()
    fail("Object.assign source traversal completed: " + value.stringify())
  } catch {
    err => {
      let diagnostic = match err {
        @js_engine.EngineError::Terminated(_, d)
        | @js_engine.EngineError::Thrown(_, d)
        | @js_engine.EngineError::ParseFailed(d)
        | @js_engine.EngineError::HostFailed(_, d)
        | @js_engine.EngineError::InvalidState(_, d) => d
        _ => raise err
      }
      assert_eq(diagnostic.kind, @js_engine.FailureKind::ExecutionLimit)
      assert_eq(diagnostic.integrity, @js_engine.EngineIntegrity::Discard)
      assert_true(diagnostic.pending_jobs is @js_engine.PendingJobs::None)
    }
  }
  assert_eq(agent.state(), @js_engine.AgentState::Faulted)
  let fresh_agent = @js_engine.Agent()
  let fresh_realm = fresh_agent.create_realm()
  let _ = fresh_realm.eval("var assignNative = Object.assign;")
  let value = fresh_realm["assignNative"]
    .call([Json::object({}), Json::null()], policy=own_key_consumer_policy())
    .to_json()
  json_inspect(value, content={})
}
