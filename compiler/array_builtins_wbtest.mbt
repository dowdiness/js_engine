///|
fn issue891_default_run_for_wb(source : String) -> @runtime.Value raise Error {
  let (interp, _) = new_compiler_test_interpreter()
  interp.run(@parser.parse(source, goal=@token.Script).stmts)
}

///|
fn issue891_assert_evidence_for_wb(
  evidence : Ref[CandidateRouteEvidence],
) -> Unit raise Error {
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
// Issue #891: Array.prototype.forEach preserves an abrupt Proxy
// [[HasProperty]] completion while the candidate child is bytecode.
test "issue 891 candidate forEach preserves Proxy has abrupt completion" {
  let source =
    #|var events = [];
    #|var callbacks = 0;
    #|var target = [1, 2];
    #|var receiver = new Proxy(target, { get: function(t,k,r) { events.push("get:" + k); return Reflect.get(t,k,r); }, has: function(t,k) { events.push("has:" + k); throw new Error("has"); } });
    #|var each = Array.prototype.forEach;
    #|var run = function() { each.call(receiver, function() { callbacks = callbacks + 1; events.push("callback"); }); };
    #|var result = "none";
    #|try { run(); }
    #|catch (error) { result = error instanceof Error ? "Error:" + error.message : "other"; }
    #|(each === Array.prototype.forEach) + ":" + result + ":" + events.join(",") + ":" + callbacks;
  let default_value = issue891_default_run_for_wb(source)
  assert_eq(default_value.to_string(), "true:Error:has:get:length,has:0:0")
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "true:Error:has:get:length,has:0:0")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 forEach non-callable callback does not coerce after length" {
  let source =
    #|var events = [];
    #|var target = { length: 1 };
    #|var receiver = new Proxy(target, { get: function(t,k,r) { events.push("get:" + k); return Reflect.get(t,k,r); }, has: function(t,k) { events.push("has:" + k); return Reflect.has(t,k); } });
    #|var callbackTarget = {};
    #|Object.defineProperty(callbackTarget, Symbol.toPrimitive, { get: function() { events.push("primitive-get"); throw new Error("primitive"); } });
    #|Object.defineProperty(callbackTarget, "toString", { get: function() { events.push("toString-get"); throw new Error("toString"); } });
    #|Object.defineProperty(callbackTarget, "valueOf", { get: function() { events.push("valueOf-get"); throw new Error("valueOf"); } });
    #|var callback = new Proxy(callbackTarget, { get: function(t,k,r) { events.push(k === Symbol.toPrimitive ? "primitive-proxy-get" : k + "-proxy-get"); return Reflect.get(t,k,r); } });
    #|var run = function() { return Array.prototype.forEach.call(receiver, callback); };
    #|var result = "none";
    #|try { run(); }
    #|catch (error) { result = error instanceof TypeError ? "TypeError:" + error.message : "other"; }
    #|result + ":" + events.join(",");
  let default_value = issue891_default_run_for_wb(source)
  assert_eq(
    default_value.to_string(),
    "TypeError:callback is not a function:get:length",
  )
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(
    value.to_string(),
    "TypeError:callback is not a function:get:length",
  )
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach callback receives value index object and thisArg" {
  let source =
    #|var receiver = { 0: "a", 1: "b", length: 2 };
    #|var thisArg = { marker: "!" };
    #|var seen = [];
    #|var run = function() {
    #|  var ignored = Array.prototype.forEach.call(receiver, function(value, index, object) {
    #|    seen.push(value + index + (object === receiver) + this.marker);
    #|    return 99;
    #|  }, thisArg);
    #|  return seen.join(",") + ":" + (ignored === undefined);
    #|};
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "a0true!,b1true!:true")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach snapshots length and observes holes inheritance and mutation" {
  let source =
    #|var proto = { 1: "inherited" };
    #|var receiver = Object.create(proto);
    #|receiver.length = 4;
    #|receiver[0] = "a";
    #|receiver[2] = "c";
    #|var seen = [];
    #|var run = function() {
    #|  Array.prototype.forEach.call(receiver, function(value, index) {
    #|    seen.push(value + ":" + index);
    #|    if (index === 0) { receiver[3] = "d"; receiver[2] = "updated"; delete receiver[2]; }
    #|  });
    #|  return seen.join(",");
    #|};
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "a:0,inherited:1,d:3")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach observes shift without extending the snapshot" {
  let source =
    #|var receiver = [1, 2, 3];
    #|var seen = [];
    #|var run = function() {
    #|  Array.prototype.forEach.call(receiver, function(value, index) {
    #|    seen.push(value + ":" + index);
    #|    if (index === 0) receiver.shift();
    #|  });
    #|  return seen.join(",");
    #|};
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "1:0,3:1")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach preserves Proxy length has get callback order" {
  let source =
    #|var events = [];
    #|var target = { 0: "v", length: 1 };
    #|var receiver = new Proxy(target, {
    #|  get: function(t, key, receiver) { events.push("get:" + key); return Reflect.get(t, key, receiver); },
    #|  has: function(t, key) { events.push("has:" + key); return Reflect.has(t, key); }
    #|});
    #|var run = function() {
    #|  Array.prototype.forEach.call(receiver, function(value, index, object) {
    #|    events.push("callback:" + value + ":" + index + ":" + (object === receiver));
    #|  });
    #|  return events.join(",");
    #|};
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "get:length,has:0,get:0,callback:v:0:true")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach retains effects before abrupt Get" {
  let source =
    #|var events = [];
    #|var target = { length: 2 };
    #|Object.defineProperty(target, "0", { get: function() { events.push("get"); throw new Error("get"); } });
    #|var result = "none";
    #|var run = function() {
    #|  try { Array.prototype.forEach.call(target, function() { events.push("callback"); }); }
    #|  catch (error) { result = error instanceof Error ? error.message : "other"; }
    #|  return result + ":" + events.join(",");
    #|};
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "get:get")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach propagates abrupt length snapshot" {
  let source =
    #|var events = [];
    #|var receiver = {};
    #|Object.defineProperty(receiver, "length", { get: function() { events.push("length"); throw new Error("length"); } });
    #|var result = "none";
    #|var run = function() {
    #|  try { Array.prototype.forEach.call(receiver, function() { events.push("callback"); }); }
    #|  catch (error) { result = error instanceof Error ? error.message : "other"; }
    #|  return result + ":" + events.join(",");
    #|};
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "length:length")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach stops after callback abrupt completion" {
  let source =
    #|var events = [];
    #|var receiver = { 0: "a", 1: "b", length: 2 };
    #|var result = "none";
    #|var run = function() {
    #|  try { Array.prototype.forEach.call(receiver, function(value, index) { events.push(value + ":" + index); throw new Error("callback"); }); }
    #|  catch (error) { result = error instanceof Error ? error.message : "other"; }
    #|  return result + ":" + events.join(",");
    #|};
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "callback:a:0")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach reuses one Engine after abrupt and normal calls" {
  let source =
    #|var mode = 0;
    #|var seen = [];
    #|var receiver = { 0: "a", 1: "b", length: 2 };
    #|var run = function() {
    #|  Array.prototype.forEach.call(receiver, function(value, index) {
    #|    seen.push(value + ":" + index);
    #|    if (mode === 0) throw new Error("boom");
    #|  });
    #|};
    #|var first = "none";
    #|try { run(); } catch (error) { first = error instanceof Error ? error.message : "other"; }
    #|mode = 1;
    #|run();
    #|first + ":" + seen.join(",");
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "boom:a:0,a:0,b:1")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach callback queueMicrotask drains exactly once" {
  let source =
    #|var queued = 0;
    #|var receiver = { 0: 1, length: 1 };
    #|var run = function() {
    #|  Array.prototype.forEach.call(receiver, function() { queueMicrotask(function() { queued = queued + 1; }); });
    #|  return queued;
    #|};
    #|run();
  let (interp, _) = new_compiler_test_interpreter()
  let (value, evidence) = run_candidate_program_with_evidence(
    interp,
    @parser.parse(source, goal=@token.Script).stmts,
  )
  assert_eq(value.to_string(), "0")
  assert_eq(interp.agent.job_queue.length(), 1)
  interp.drain_jobs()
  assert_eq(interp.global.get("queued").to_string(), "1")
  assert_eq(interp.agent.job_queue.length(), 0)
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach supports deep finite callback re-entry" {
  let source =
    #|var active = 0;
    #|var maximum = 0;
    #|var receiver = { 0: 1, length: 1 };
    #|var run = function(depth) {
    #|  if (depth === 0) return;
    #|  Array.prototype.forEach.call(receiver, function() {
    #|    active = active + 1;
    #|    if (active > maximum) maximum = active;
    #|    run(depth - 1);
    #|    active = active - 1;
    #|  });
    #|};
    #|run(64);
    #|maximum;
  let value = run_executor_neutral_bytecode(
    @interpreter.new_interpreter(),
    source,
  )
  assert_eq(value.to_string(), "64")
}

///|
test "issue 891 candidate forEach sibling map keeps its existing result path" {
  let source =
    #|var run = function() { return [1, 2].map(function(value) { return value + 1; }).join(","); };
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "2,3")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach excludes sibling some" {
  let source =
    #|var run = function() { return [1, 2].some(function(value) { return value === 1; }); };
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "true")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach excludes sibling every" {
  let source =
    #|var run = function() { return [1, 2].every(function(value) { return value === 1; }); };
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "false")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 candidate forEach excludes sibling filter" {
  let source =
    #|var run = function() { return [1, 2].filter(function(value) { return value === 1; }).length; };
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "1")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 callback depth rejection precedes callback body" {
  let (interp, _) = new_compiler_test_interpreter()
  let _ = run_executor_neutral_bytecode(
    interp,
    "var events = []; var receiver = { 0: 1, length: 1 }; " +
    "function callback() { events.push('body'); } " +
    "function run() { Array.prototype.forEach.call(receiver, callback); }",
  )
  let policy = match
    @runtime.ExecutionPolicy::new(10000L, 0L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      let _ = run_executor_neutral_bytecode(interp, "run();")
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(@runtime.JsException(value)) =>
      assert_true(@runtime.is_engine_stack_depth_error(value))
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("stack-depth-limit"),
      )
    None => fail("callback depth must be rejected")
  }
  assert_eq(interp.global.get("events").to_string(), "")
}

///|
test "issue 891 sparse loop budget rejects before any callback" {
  let source =
    #|var callbacks = 0;
    #|var receiver = { length: 100 };
    #|var run = function() {
    #|  Array.prototype.forEach.call(receiver, function() { callbacks = callbacks + 1; });
    #|};
    #|run();
  let (interp, _) = new_compiler_test_interpreter()
  let policy = match
    @runtime.ExecutionPolicy::new(20L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      let _ = run_candidate_program_with_evidence(
        interp,
        @parser.parse(source, goal=@token.Script).stmts,
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("sparse loop budget must be rejected")
  }
  assert_eq(interp.global.get("callbacks").to_string(), "0")
}

///|
test "issue 891 large finite sparse array-like yields without host recursion" {
  let source =
    #|var callbacks = 0;
    #|var receiver = { length: 1000000 };
    #|var run = function() {
    #|  Array.prototype.forEach.call(receiver, function() { callbacks = callbacks + 1; });
    #|  return callbacks;
    #|};
    #|run();
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "0")
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 exact identity excludes a replaced forEach" {
  let source =
    #|var original = Array.prototype.forEach;
    #|var receiver = { length: 1 };
    #|Array.prototype.forEach = function() { return "replacement"; };
    #|var run = function() {
    #|  var replacement = Array.prototype.forEach.call(receiver, function() {});
    #|  var intrinsic = original.call(receiver, function() {});
    #|  return replacement + ":" + (intrinsic === undefined);
    #|};
    #|run();
  let default_value = issue891_default_run_for_wb(source)
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "replacement:true")
  assert_eq(default_value.to_string(), value.to_string())
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "issue 891 forEach callback captured through Proxy-backed with uses managed binding" {
  let source =
    #|var events = [];
    #|var target = { captured: 7 };
    #|var scope = new Proxy(target, {
    #|  has: function(t, key) { events.push(key === "captured" ? "has" : "other"); return Reflect.has(t, key); },
    #|  get: function(t, key, receiver) { events.push(key === Symbol.unscopables ? "unscopables" : "get"); return Reflect.get(t, key, receiver); }
    #|});
    #|var callback;
    #|with (scope) { callback = function(value) { this.seen = captured + value; }; }
    #|events = [];
    #|var run = function() { [1].forEach(callback, target); };
    #|run();
    #|String(target.seen) + ":" + events.join(",");
  let (value, evidence) = candidate_run_with_evidence_for_wb(source)
  assert_eq(value.to_string(), "8:has,unscopables,has,get")
  issue891_assert_evidence_for_wb(evidence)
}

///|
test "candidate Array.includes interruption starts Bytecode only" {
  let interp = @interpreter.new_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var sparse = Array(100000); " +
      "function missing() { return sparse.includes(1); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse("missing();", goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("Array.includes traversal must be interruptible")
  }
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate Array.includes function remains bytecode-eligible" {
  let source = "var sparse = Array(100000); " +
    "function missing() { return sparse.includes(1); } " +
    "missing();"
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  guard program.root.children.length() == 1 else {
    fail("Array.includes fixture must contain one function candidate")
  }
  match program.root.children[0].selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) =>
      fail("Array.includes function lost bytecode eligibility")
  }
}

///|
test "candidate generic Array.includes caller remains bytecode-eligible" {
  let source =
    #|var later = { length: 2, 0: 0, 1: 0 };
    #|function mutation() {
    #|  return Array.prototype.includes.call(later, 1);
    #|}
    #|mutation();
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let mut found = false
  for child in program.root.children {
    match child.name {
      Some("mutation") => {
        found = true
        match child.selection {
          UseBytecode(_) => ()
          UseTreeWalker(_) =>
            fail("generic Array.includes caller lost bytecode eligibility")
        }
      }
      _ => ()
    }
  }
  assert_true(found)
}

///|
test "candidate Array.indexOf interruption starts Bytecode only" {
  let interp = @interpreter.new_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var sparse = Array(100000); " +
      "function missing() { return sparse.indexOf(1); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse("missing();", goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("Array.indexOf traversal must be interruptible")
  }
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate Array.indexOf function remains bytecode-eligible" {
  let source = "var sparse = Array(100000); " +
    "function missing() { return sparse.indexOf(1); } " +
    "missing();"
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  guard program.root.children.length() == 1 else {
    fail("Array.indexOf fixture must contain one function candidate")
  }
  match program.root.children[0].selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) => fail("Array.indexOf function lost bytecode eligibility")
  }
}

///|
test "candidate generic Array.indexOf caller remains bytecode-eligible" {
  let source =
    #|var later = { length: 2, 0: 0, 1: 0 };
    #|function mutation() {
    #|  return Array.prototype.indexOf.call(later, 1);
    #|}
    #|mutation();
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let mut found = false
  for child in program.root.children {
    match child.name {
      Some("mutation") => {
        found = true
        match child.selection {
          UseBytecode(_) => ()
          UseTreeWalker(_) =>
            fail("generic Array.indexOf caller lost bytecode eligibility")
        }
      }
      _ => ()
    }
  }
  assert_true(found)
}

///|
test "candidate Array.lastIndexOf interruption starts Bytecode only" {
  let interp = @interpreter.new_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      "var sparse = Array(100000); " +
      "function missing() { return sparse.lastIndexOf(1); }",
    ),
  )
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse("missing();", goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("Array.lastIndexOf traversal must be interruptible")
  }
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate Array.lastIndexOf function remains bytecode-eligible" {
  let source = "var sparse = Array(100000); " +
    "function missing() { return sparse.lastIndexOf(1); } " +
    "missing();"
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  guard program.root.children.length() == 1 else {
    fail("Array.lastIndexOf fixture must contain one function candidate")
  }
  match program.root.children[0].selection {
    UseBytecode(_) => ()
    UseTreeWalker(_) =>
      fail("Array.lastIndexOf function lost bytecode eligibility")
  }
}

///|
test "candidate generic Array.lastIndexOf caller remains bytecode-eligible" {
  let source =
    #|var later = { length: 2, 0: 0, 1: 0 };
    #|function mutation() {
    #|  return Array.prototype.lastIndexOf.call(later, 1);
    #|}
    #|mutation();
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  let mut found = false
  for child in program.root.children {
    match child.name {
      Some("mutation") => {
        found = true
        match child.selection {
          UseBytecode(_) => ()
          UseTreeWalker(_) =>
            fail("generic Array.lastIndexOf caller lost bytecode eligibility")
        }
      }
      _ => ()
    }
  }
  assert_true(found)
}

///|
fn issue968_policy(step_budget : Int64) -> @runtime.ExecutionPolicy raise Error {
  match
    @runtime.ExecutionPolicy::new(
      step_budget,
      100L,
      @runtime.InterruptionHandle(),
    ) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded Array policy")
  }
}

///|
fn issue968_setup_source() -> String {
  (
    #|var values = Array(5000);
    #|for (var i = 0; i < 5000; i++) values[i] = i;
    #|var arrayLike = { length: 5000 };
    #|function joinLarge() { return values.join(); }
    #|function sliceLarge() { return values.slice(); }
    #|function concatLarge() { return values.concat(values); }
    #|function localeLarge() { return values.toLocaleString(); }
    #|function mapLarge() { return values.map(function(value) { return value; }); }
    #|function filterLarge() { return values.filter(function() { return false; }); }
    #|function reduceLarge() { return values.reduce(function(acc, value) { return acc + value; }, 0); }
    #|function reduceRightLarge() { return values.reduceRight(function(acc, value) { return acc + value; }, 0); }
    #|function findLarge() { return values.find(function() { return false; }); }
    #|function findIndexLarge() { return values.findIndex(function() { return false; }); }
    #|function findLastLarge() { return values.findLast(function() { return false; }); }
    #|function findLastIndexLarge() { return values.findLastIndex(function() { return false; }); }
    #|function everyLarge() { return values.every(function() { return true; }); }
    #|function someLarge() { return values.some(function() { return false; }); }
    #|function pushLarge() { return values.push.apply(values, values); }
    #|function shiftLarge() { return values.shift(); }
    #|function unshiftLarge() { return values.unshift.apply(values, values); }
    #|function reverseLarge() { return values.slice().reverse(); }
    #|function fillLarge() { return values.slice().fill(7); }
    #|function spliceLarge() { return values.slice().splice(100, 1000, 7); }
    #|function copyWithinLarge() { return values.slice().copyWithin(1, 0); }
    #|function toReversedLarge() { return values.toReversed(); }
    #|function toSplicedLarge() { return values.toSpliced(100, 1000, 7); }
    #|function withLarge() { return values.with(100, 7); }
    #|function arrayOfLarge() { return Array.of.apply(null, values); }
    #|function arrayConstructorLarge() { return Array.apply(null, values); }
    #|function fromArrayLikeLarge() { return Array.from(arrayLike); }
  )
}

///|
fn issue968_assert_candidate_limit(
  interp : @interpreter.Interpreter,
  call_source : String,
) -> Unit raise Error {
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(issue968_policy(1000L), () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse(call_source, goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None =>
      fail(
        "residual Array work completed under the element budget: " + call_source,
      )
  }
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate residual Array methods observe each logical unit" {
  let calls = [
    "joinLarge();", "sliceLarge();", "concatLarge();", "localeLarge();", "mapLarge();",
    "filterLarge();", "reduceLarge();", "reduceRightLarge();", "findLarge();", "findIndexLarge();",
    "findLastLarge();", "findLastIndexLarge();", "everyLarge();", "someLarge();",
    "pushLarge();", "shiftLarge();", "unshiftLarge();", "reverseLarge();", "fillLarge();",
    "spliceLarge();", "copyWithinLarge();", "toReversedLarge();", "toSplicedLarge();",
    "withLarge();", "arrayOfLarge();", "arrayConstructorLarge();", "fromArrayLikeLarge();",
  ]
  for call_source in calls {
    let interp = @interpreter.new_interpreter()
    ignore(run_executor_neutral_bytecode(interp, issue968_setup_source()))
    issue968_assert_candidate_limit(interp, call_source)
  }
}

///|
fn issue968_native_index_callback(
  trace : Ref[Array[Int32]],
  result : @runtime.Value,
) -> @runtime.Value {
  @runtime.make_native_func(name="issue968NativeIndexCallback", args => {
    if args.length() > 1 {
      match args[1] {
        @runtime.Value::Number(index) => trace.val.push(index.to_int())
        _ => ()
      }
    }
    result
  })
}

///|
fn issue968_native_reducer(trace : Ref[Array[Int32]]) -> @runtime.Value {
  @runtime.make_native_func(name="issue968NativeReducer", args => {
    if args.length() > 2 {
      match args[2] {
        @runtime.Value::Number(index) => trace.val.push(index.to_int())
        _ => ()
      }
    }
    @runtime.Value::Number(0.0)
  })
}

///|
fn issue968_assert_native_prefix(
  trace : Ref[Array[Int32]],
  reverse : Bool,
) -> Unit raise Error {
  assert_true(trace.val.length() > 0)
  assert_true(trace.val.length() < 5000)
  let mut expected = if reverse { 4999 } else { 0 }
  for index in trace.val {
    assert_eq(index, expected)
    if reverse {
      expected -= 1
    } else {
      expected += 1
    }
  }
}

///|
test "reverse observes upper index before its native getter" {
  let events : Ref[Array[String]] = { val: [], }
  let arm : Ref[Bool] = { val: false, }
  let destination : Ref[String] = { val: "untouched", }
  let interp = @interpreter.new_interpreter()
  interp.global.def_builtin(
    "issue968ReverseLowerGetter",
    @runtime.make_native_func(name="issue968ReverseLowerGetter", _args => {
      events.val.push("lower")
      arm.val = true
      @runtime.Value::Number(0.0)
    }),
  )
  interp.global.def_builtin(
    "issue968ReverseUpperGetter",
    @runtime.make_native_func(name="issue968ReverseUpperGetter", _args => {
      events.val.push("upper")
      @runtime.Value::Number(1.0)
    }),
  )
  interp.global.def_builtin(
    "issue968ReverseLowerSetter",
    @runtime.make_native_func(name="issue968ReverseLowerSetter", _args => {
      events.val.push("lower-set")
      destination.val = "written"
      @runtime.Value::Undefined
    }),
  )
  interp.global.def_builtin(
    "issue968ReverseUpperSetter",
    @runtime.make_native_func(name="issue968ReverseUpperSetter", _args => {
      events.val.push("upper-set")
      destination.val = "written"
      @runtime.Value::Undefined
    }),
  )
  interp.set_execution_control_observer(
    Some(signal => {
      match signal {
        @runtime.ExecutionControlSignal::Activation
        | @runtime.ExecutionControlSignal::Release => return
        _ => ()
      }
      events.val.push("observe")
      if arm.val {
        raise @errors.TypeError(message="upper observation")
      }
    }),
  )
  ignore(
    interp.run(
      @parser.parse(
        "var observed = Array(2);" +
        "Object.defineProperty(observed, '0', { configurable: true, get: issue968ReverseLowerGetter, set: issue968ReverseLowerSetter });" +
        "Object.defineProperty(observed, '1', { configurable: true, get: issue968ReverseUpperGetter, set: issue968ReverseUpperSetter });",
        goal=@token.Script,
      ).stmts,
    ),
  )
  events.val = []
  let observed = interp.global.get("observed")
  let reverse = interp.get_property(observed, "reverse", @token.Loc::default())
  let completion : Error? = try {
    ignore(interp.call_value(reverse, observed, [], @token.Loc::default()))
    None
  } catch {
    error => Some(error)
  }
  match completion {
    Some(error) => assert_true(error.to_string().contains("upper observation"))
    None => fail("reverse completed before observing the upper index")
  }
  assert_true(events.val.contains("lower"))
  assert_true(!events.val.contains("upper"))
  assert_eq(destination.val, "untouched")
  assert_true(!events.val.contains("lower-set"))
  assert_true(!events.val.contains("upper-set"))
}

///|
test "candidate Array callbacks charge native host calls without guest overhead" {
  let interp = @interpreter.new_interpreter()
  let trace : Ref[Array[Int32]] = { val: [], }
  interp.global.def_builtin(
    "issue968NativeIndexCallback",
    issue968_native_index_callback(trace, @runtime.Value::Bool(false)),
  )
  interp.global.def_builtin(
    "issue968NativeReducer",
    issue968_native_reducer(trace),
  )
  for
    (call_source, reverse) in [
      ("values.map(issue968NativeIndexCallback);", false),
      ("values.filter(issue968NativeIndexCallback);", false),
      ("values.find(issue968NativeIndexCallback);", false),
      ("values.findIndex(issue968NativeIndexCallback);", false),
      ("values.findLast(issue968NativeIndexCallback);", true),
      ("values.findLastIndex(issue968NativeIndexCallback);", true),
      ("values.some(issue968NativeIndexCallback);", false),
    ] {
    trace.val = []
    ignore(run_executor_neutral_bytecode(interp, issue968_setup_source()))
    issue968_assert_candidate_limit(interp, call_source)
    issue968_assert_native_prefix(trace, reverse)
  }
  for
    (call_source, reverse) in [
      ("values.reduce(issue968NativeReducer, 0);", false),
      ("values.reduceRight(issue968NativeReducer, 0);", true),
    ] {
    trace.val = []
    ignore(run_executor_neutral_bytecode(interp, issue968_setup_source()))
    issue968_assert_candidate_limit(interp, call_source)
    issue968_assert_native_prefix(trace, reverse)
  }
}

///|
fn issue968_mutator_setup_source() -> String {
  (
    #|var values = Array(5000);
    #|for (var i = 0; i < 5000; i++) values[i] = i;
    #|var mutatorTarget = Array(5000);
    #|for (var j = 0; j < 5000; j++) mutatorTarget[j] = j;
    #|mutatorTarget[0] = 9000;
    #|mutatorTarget[1] = 9001;
    #|mutatorTarget[4999] = 9999;
    #|function mutatorPush() { return mutatorTarget.push.apply(mutatorTarget, values); }
    #|function mutatorShift() { return mutatorTarget.shift(); }
    #|function mutatorUnshift() { return mutatorTarget.unshift.apply(mutatorTarget, values); }
    #|function mutatorReverse() { return mutatorTarget.reverse(); }
    #|function mutatorFill() { return mutatorTarget.fill(7); }
    #|function mutatorSplice() { return mutatorTarget.splice(0, 0, 7); }
    #|function mutatorCopyWithin() { return mutatorTarget.copyWithin(1, 0); }
    #|function mutatorState() { return mutatorTarget[0] + ":" + mutatorTarget[4999]; }
  )
}

///|
test "candidate Array mutators stop before the full destination state" {
  let cases = [
    ("mutatorPush();", "9000:9999"),
    ("mutatorShift();", "9001:9999"),
    ("mutatorUnshift();", "9000:9999"),
    ("mutatorFill();", "7:9999"),
    ("mutatorSplice();", "9000:4998"),
    ("mutatorCopyWithin();", "9000:4998"),
  ]
  for (call_source, expected_state) in cases {
    let interp = @interpreter.new_interpreter()
    ignore(
      run_executor_neutral_bytecode(interp, issue968_mutator_setup_source()),
    )
    issue968_assert_candidate_limit(interp, call_source)
    let actual_state = interp
      .run(@parser.parse("mutatorState();", goal=@token.Script).stmts)
      .to_string()
    if actual_state != expected_state {
      fail(call_source + ": " + actual_state + " != " + expected_state)
    }
  }
  let interp = @interpreter.new_interpreter()
  ignore(run_executor_neutral_bytecode(interp, issue968_mutator_setup_source()))
  issue968_assert_candidate_limit(interp, "mutatorReverse();")
}

///|
test "Tree Array order observes before indexed getter work" {
  let trace : Ref[Array[String]] = { val: [], }
  let interp = @interpreter.new_interpreter()
  interp.set_execution_control_observer(
    Some(signal => {
      match signal {
        @runtime.ExecutionControlSignal::Activation
        | @runtime.ExecutionControlSignal::Release => return
        _ => ()
      }
      trace.val.push("observe")
    }),
  )
  ignore(
    interp.run(
      @parser.parse(
        "var observed = Array(1); Object.defineProperty(observed, '0', {" +
        "get: function() { issue968Log(); return 1; }});",
        goal=@token.Script,
      ).stmts,
    ),
  )
  trace.val = []
  interp.global.def_builtin(
    "issue968Log",
    @runtime.make_native_func(name="issue968Log", _args => {
      trace.val.push("get")
      @runtime.Value::Number(1.0)
    }),
  )
  assert_eq(
    interp
    .run(@parser.parse("observed.join();", goal=@token.Script).stmts)
    .to_string(),
    "1",
  )
  let mut getter_index = -1
  for i, event in trace.val {
    if event == "get" {
      getter_index = i
      break
    }
  }
  assert_true(getter_index > 0)
  for i in 0..<getter_index {
    assert_eq(trace.val[i], "observe")
  }
}

///|
test "Array holes and early errors keep method-specific semantics" {
  let trace : Ref[Array[String]] = { val: [], }
  let interp = @interpreter.new_interpreter()
  interp.set_execution_control_observer(
    Some(signal => {
      match signal {
        @runtime.ExecutionControlSignal::Activation
        | @runtime.ExecutionControlSignal::Release => return
        _ => ()
      }
      trace.val.push("observe")
    }),
  )
  let result = interp.run(
    @parser.parse("var sparse = Array(3);", goal=@token.Script).stmts,
  )
  ignore(result)
  trace.val = []
  let sparse = interp.global.get("sparse")
  let join = interp.get_property(sparse, "join", @token.Loc::default())
  assert_eq(
    interp
    .call_value(
      join,
      sparse,
      [@runtime.Value::String_("|")],
      @token.Loc::default(),
    )
    .to_string(),
    "||",
  )
  assert_eq(trace.val.length(), 3)
  trace.val = []
  let empty = @runtime.make_array([])
  let empty_join = interp.get_property(empty, "join", @token.Loc::default())
  assert_eq(
    interp.call_value(empty_join, empty, [], @token.Loc::default()).to_string(),
    "",
  )
  assert_eq(trace.val.length(), 0)
  let empty_map = interp.get_property(empty, "map", @token.Loc::default())
  let completion : Result[@runtime.Value, Error] = interp.with_execution_policy(
    issue968_policy(1L),
    () => {
      Ok(
        interp.call_value(
          empty_map,
          empty,
          [@runtime.Value::Number(0.0)],
          @token.Loc::default(),
        ),
      ) catch {
        error => Err(error)
      }
    },
  )
  match completion {
    Err(error) => {
      assert_eq(@runtime.execution_control_failure_code(error), None)
      assert_true(error.to_string().contains("TypeError"))
    }
    Ok(_) => fail("empty Array callback validation did not throw")
  }
}

///|
fn assert_candidate_array_complex_guard_969(
  interp : @interpreter.Interpreter,
  call_source : String,
) -> Unit raise Error {
  let policy = match
    @runtime.ExecutionPolicy::new(1000L, 100L, @runtime.InterruptionHandle()) {
    Ok(policy) => policy
    Err(_) => fail("expected a valid bounded Array guard policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  let caught : Error? = interp.with_execution_policy(policy, () => {
    try {
      ignore(
        run_candidate_program_with_recorder(
          interp,
          @parser.parse(call_source, goal=@token.Script).stmts,
          evidence,
        ),
      )
      None
    } catch {
      error => Some(error)
    }
  })
  match caught {
    Some(error) =>
      assert_eq(
        @runtime.execution_control_failure_code(error),
        Some("execution-limit"),
      )
    None => fail("Array complex native work must fail closed")
  }
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate Array complex guards reject before native work" {
  let interp = @interpreter.new_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      (
        #|var sparse = Array(100000);
        #|function sortLarge() { sparse.sort(); return 1; }
        #|function toSortLarge() { return sparse.toSorted().length; }
        #|function flattenLarge() { return sparse.flat().length; }
        #|function flatMapLarge() { return sparse.flatMap(Array).length; }
        #|var iterator = {
        #|  next: function() { return { done: true, value: 0 }; },
        #|  return: function() { return {}; }
        #|};
        #|var source = {};
        #|source[Symbol.iterator] = function() { return iterator; };
        #|function fromEmptyIterator() { return Array.from(source).length; }
      ),
    ),
  )
  for
    call_source in [
      "sortLarge();", "toSortLarge();", "flattenLarge();", "flatMapLarge();", "fromEmptyIterator();",
    ] {
    assert_candidate_array_complex_guard_969(interp, call_source)
  }
}
