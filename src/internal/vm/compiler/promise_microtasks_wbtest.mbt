///|
// a settled Promise must enqueue its selected reaction as a
// private executor callable while retaining the guest argument in the generic
// microtask carrier.  The current implementation uses an interpreter-native
// callback, so this intentionally fails until the managed reaction seam lands.
test "candidate queues a typed Promise reaction executor" {
  let (interp, _) = new_compiler_test_interpreter()
  let source =
    #|var seen = 0;
    #|Promise.resolve(1).then(function(value) { seen = value; });
  let (_, evidence) = run_candidate_program_with_evidence(
    interp,
    @parser.parse(source, goal=@token.Script).stmts,
  )
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(interp.agent.job_queue.length(), 1)
  let task = interp.agent.job_queue[0]
  match task.callback {
    @runtime.Object({ kind: Callable(@runtime.ExecutorCallable(_)), .. }) => ()
    _ => fail("Promise reaction queue entry must be an executor callable")
  }
  assert_eq(task.args.length(), 1)
  assert_eq(task.args[0].to_string(), "1")
}

///|
fn promise_candidate_run_and_drain_for_wb(
  source : String,
) -> (@runtime.Interpreter, Ref[CandidateRouteEvidence]) raise Error {
  let (interp, _) = new_compiler_test_interpreter()
  let (_, evidence) = run_candidate_program_with_evidence(
    interp,
    @parser.parse(source, goal=@token.Script).stmts,
  )
  interp.drain_jobs()
  (interp, evidence)
}

///|
fn promise_candidate_run_without_drain_for_wb(
  source : String,
) -> (@runtime.Interpreter, Ref[CandidateRouteEvidence]) raise Error {
  let (interp, _) = new_compiler_test_interpreter()
  let (_, evidence) = run_candidate_program_with_evidence(
    interp,
    @parser.parse(source, goal=@token.Script).stmts,
  )
  (interp, evidence)
}

///|
fn promise_global_string_for_wb(
  interp : @runtime.Interpreter,
  name : String,
) -> String raise Error {
  match interp.global.get(name) {
    @runtime.String_(value) => value
    value => fail("expected global string, got " + value.to_string())
  }
}

///|
test "candidate thenable jobs run after the current script" {
  let source =
    #|var log = "";
    #|var thenable = { then: function(resolve) { log = log + "t"; resolve(); } };
    #|Promise.resolve(thenable);
    #|log = log + "s";
  let (interp, evidence) = promise_candidate_run_without_drain_for_wb(source)
  assert_eq(promise_global_string_for_wb(interp, "log"), "s")
  assert_eq(interp.agent.job_queue.length(), 1)
  let task = interp.agent.job_queue[0]
  match task.callback {
    @runtime.Object({ kind: Callable(@runtime.ExecutorCallable(_)), .. }) => ()
    _ => fail("thenable job must be a private executor callable")
  }
  assert_eq(task.args.length(), 0)
  interp.drain_jobs()
  assert_eq(promise_global_string_for_wb(interp, "log"), "st")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate thenable job preserves sibling FIFO" {
  let source =
    #|var log = "";
    #|var thenable = { then: function(resolve) { log = log + "t"; resolve(); } };
    #|Promise.resolve(thenable).then(function() { log = log + "r"; });
    #|Promise.resolve().then(function() { log = log + "s"; });
  let (interp, evidence) = promise_candidate_run_without_drain_for_wb(source)
  assert_eq(promise_global_string_for_wb(interp, "log"), "")
  assert_eq(interp.agent.job_queue.length(), 2)
  interp.drain_jobs()
  assert_eq(promise_global_string_for_wb(interp, "log"), "tsr")
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate thenable job creates resolving functions in the then realm" {
  let source =
    #|var r = $262.createRealm();
    #|var foreignFunctionProto = r.evalScript("Function.prototype");
    #|var localFunctionProto = Function.prototype;
    #|var thenable = r.evalScript("({ calls: 0, then: function(resolve, reject) { this.calls += 1; this.resolve = resolve; this.reject = reject; resolve('ok'); resolve('late'); reject('bad'); } })");
    #|var settled = "";
    #|Promise.resolve(thenable).then(function(value) { settled = "fulfilled:" + value; }, function(reason) { settled = "rejected:" + reason; });
    #|var snapshot = "";
    #|queueMicrotask(function() { queueMicrotask(function() { snapshot = thenable.calls + ":" + (Object.getPrototypeOf(thenable.resolve) === foreignFunctionProto) + ":" + (Object.getPrototypeOf(thenable.resolve) === localFunctionProto) + ":" + (Object.getPrototypeOf(thenable.reject) === foreignFunctionProto) + ":" + (Object.getPrototypeOf(thenable.reject) === localFunctionProto) + ":" + settled; }); });
  let (interp, evidence) = promise_candidate_run_and_drain_for_wb(source)
  assert_eq(
    promise_global_string_for_wb(interp, "snapshot"),
    "1:true:false:true:false:fulfilled:ok",
  )
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate thenable job follows proxy and revoked realm rules" {
  let source =
    #|var r = $262.createRealm();
    #|var foreignFunctionProto = r.evalScript("Function.prototype");
    #|var localFunctionProto = Function.prototype;
    #|var foreignThen = r.evalScript("(function(resolve) { this.resolve = resolve; resolve('proxy'); })");
    #|var proxiedThenable = { then: new Proxy(foreignThen, {}) };
    #|var proxied = "";
    #|Promise.resolve(proxiedThenable).then(function(value) { proxied = (Object.getPrototypeOf(proxiedThenable.resolve) === foreignFunctionProto) + ":" + (Object.getPrototypeOf(proxiedThenable.resolve) === localFunctionProto) + ":" + value; });
    #|var revocable = Proxy.revocable(foreignThen, {});
    #|var revokedThenable = { then: revocable.proxy };
    #|revocable.revoke();
    #|var revoked = "";
    #|Promise.resolve(revokedThenable).catch(function(error) { revoked = error instanceof TypeError ? "type-error" : "wrong"; });
    #|var snapshot = "";
    #|queueMicrotask(function() { queueMicrotask(function() { snapshot = proxied + ":" + revoked; }); });
  let (interp, evidence) = promise_candidate_run_and_drain_for_wb(source)
  assert_eq(
    promise_global_string_for_wb(interp, "snapshot"),
    "true:false:proxy:type-error",
  )
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate reaction frame preserves FIFO and deep chaining" {
  let source =
    #|var events = "";
    #|Promise.resolve(1).then(function(value) { events = events + "a" + value; });
    #|Promise.resolve(2).then(function(value) { events = events + "b" + value; });
    #|Promise.resolve(3)
    #|  .then(function(value) { return value + 1; })
    #|  .then(function(value) { return value + 1; })
    #|  .then(function(value) { events = events + "c" + value; });
  let (interp, evidence) = promise_candidate_run_and_drain_for_wb(source)
  assert_eq(promise_global_string_for_wb(interp, "events"), "a1b2c5")
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate managed resolution is first-call-wins" {
  let source =
    #|var resolve;
    #|var reject;
    #|var result = "";
    #|var p = new Promise(function(r, j) { resolve = r; reject = j; });
    #|resolve(1);
    #|reject(2);
    #|resolve(3);
    #|p.then(function(value) { result = "fulfilled:" + value; }, function(error) { result = "rejected:" + error; });
  let (interp, evidence) = promise_candidate_run_and_drain_for_wb(source)
  assert_eq(promise_global_string_for_wb(interp, "result"), "fulfilled:1")
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate managed resolution assimilates thenable failures" {
  let source =
    #|var getterResult = "";
    #|var callResult = "";
    #|Promise.resolve({ get then() { throw "getter"; } }).catch(function(error) { getterResult = error; });
    #|Promise.resolve({ then: function() { throw "call"; } }).catch(function(error) { callResult = error; });
  let (interp, evidence) = promise_candidate_run_and_drain_for_wb(source)
  assert_eq(promise_global_string_for_wb(interp, "getterResult"), "getter")
  assert_eq(promise_global_string_for_wb(interp, "callResult"), "call")
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate managed resolution settles thenables once" {
  let source =
    #|var twice = "";
    #|var resolveReject = "";
    #|var resolveThrow = "";
    #|var getterCount = 0;
    #|var callCount = 0;
    #|Promise.resolve({ then: function(resolve, reject) { resolve(1); resolve(2); reject(3); } }).then(function(value) { twice = "value:" + value; }, function(error) { twice = "error:" + error; });
    #|Promise.resolve({ then: function(resolve, reject) { resolve(4); reject(5); } }).then(function(value) { resolveReject = "value:" + value; }, function(error) { resolveReject = "error:" + error; });
    #|Promise.resolve({ then: function(resolve) { resolve(6); throw "ignored"; } }).then(function(value) { resolveThrow = "value:" + value; }, function(error) { resolveThrow = "error:" + error; });
    #|var thenable = { get then() { getterCount += 1; return function(resolve) { callCount += 1; resolve(7); }; } };
    #|Promise.resolve(thenable);
  let (interp, evidence) = promise_candidate_run_and_drain_for_wb(source)
  assert_eq(promise_global_string_for_wb(interp, "twice"), "value:1")
  assert_eq(promise_global_string_for_wb(interp, "resolveReject"), "value:4")
  assert_eq(promise_global_string_for_wb(interp, "resolveThrow"), "value:6")
  match interp.global.get("getterCount") {
    @runtime.Number(value) => assert_eq(value, 1.0)
    value => fail("expected one then getter, got " + value.to_string())
  }
  match interp.global.get("callCount") {
    @runtime.Number(value) => assert_eq(value, 1.0)
    value => fail("expected one then call, got " + value.to_string())
  }
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate managed resolution handles self and callable Proxy" {
  let source =
    #|var resolve;
    #|var selfResult = "";
    #|var proxyResult = "";
    #|var p = new Promise(function(r) { resolve = r; });
    #|resolve(p);
    #|p.catch(function(error) { selfResult = error instanceof TypeError ? "self" : "wrong"; });
    #|var thenable = new Proxy(function(r) { r(9); }, {});
    #|Promise.resolve({ then: thenable }).then(function(value) { proxyResult = String(value); });
  let (interp, evidence) = promise_candidate_run_and_drain_for_wb(source)
  assert_eq(promise_global_string_for_wb(interp, "selfResult"), "self")
  assert_eq(promise_global_string_for_wb(interp, "proxyResult"), "9")
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate reaction frame covers missing handlers and throws" {
  let source =
    #|var fulfilled = "";
    #|var rejected = "";
    #|var thrown = "";
    #|Promise.resolve(4).then().then(function(value) { fulfilled = String(value); });
    #|Promise.reject("bad").then(undefined, function(error) { rejected = error; });
    #|Promise.resolve(5).then(function() { throw "handler"; }).catch(function(error) { thrown = error; });
  let (interp, evidence) = promise_candidate_run_and_drain_for_wb(source)
  assert_eq(promise_global_string_for_wb(interp, "fulfilled"), "4")
  assert_eq(promise_global_string_for_wb(interp, "rejected"), "bad")
  assert_eq(promise_global_string_for_wb(interp, "thrown"), "handler")
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate custom species capabilities receive normal and abrupt jobs" {
  let source =
    #|var calls = "";
    #|function Species(executor) {
    #|  executor(
    #|    function(value) { calls = calls + "resolve:" + value + ";"; },
    #|    function(reason) { calls = calls + "reject:" + reason + ";"; }
    #|  );
    #|  return {};
    #|}
    #|var holder = {};
    #|holder[Symbol.species] = Species;
    #|var normal = Promise.resolve(1);
    #|normal.constructor = holder;
    #|normal.then(function(value) { return value + 1; });
    #|var abrupt = Promise.resolve(2);
    #|abrupt.constructor = holder;
    #|abrupt.then(function() { throw "handler"; });
  let (interp, evidence) = promise_candidate_run_and_drain_for_wb(source)
  assert_eq(
    promise_global_string_for_wb(interp, "calls"),
    "resolve:2;reject:handler;",
  )
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate custom resolve failure consumes only the selected job" {
  let source =
    #|var events = [];
    #|function Species(executor) {
    #|  executor(
    #|    function(value) { events.push("resolve"); throw "resolve-failure"; },
    #|    function(reason) { events.push("reject"); }
    #|  );
    #|  return {};
    #|}
    #|var holder = {};
    #|holder[Symbol.species] = Species;
    #|var p = Promise.resolve(1);
    #|p.constructor = holder;
    #|p.then(function(value) { events.push("handler"); return value; });
    #|queueMicrotask(function() { events.push("suffix"); });
  let (interp, evidence) = promise_candidate_run_without_drain_for_wb(source)
  let failure = try {
    interp.drain_jobs()
    "no failure"
  } catch {
    @runtime.JsException(_) => "guest"
    error => "runtime:" + error.to_string()
  }
  assert_eq(failure, "guest")
  match interp.global.get("events") {
    @runtime.Array(events) =>
      assert_eq(events.elements.map(value => value.to_string()), [
        "handler", "resolve",
      ])
    value => fail("expected event array, got " + value.to_string())
  }
  assert_eq(interp.agent.job_queue.length(), 1)
  interp.drain_jobs()
  match interp.global.get("events") {
    @runtime.Array(events) =>
      assert_eq(events.elements.map(value => value.to_string()), [
        "handler", "resolve", "suffix",
      ])
    value => fail("expected retained suffix array, got " + value.to_string())
  }
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate custom reject failure remains a guest throw" {
  let source =
    #|var events = [];
    #|function Species(executor) {
    #|  executor(
    #|    function(value) { events.push("resolve"); },
    #|    function(reason) { events.push("reject"); throw "reject-failure"; }
    #|  );
    #|  return {};
    #|}
    #|var holder = {};
    #|holder[Symbol.species] = Species;
    #|var p = Promise.resolve(1);
    #|p.constructor = holder;
    #|p.then(function(value) { events.push("handler"); throw "handler-failure"; });
    #|queueMicrotask(function() { events.push("suffix"); });
  let (interp, evidence) = promise_candidate_run_without_drain_for_wb(source)
  let failure = try {
    interp.drain_jobs()
    "no failure"
  } catch {
    @runtime.JsException(_) => "guest"
    error => "runtime:" + error.to_string()
  }
  assert_eq(failure, "guest")
  match interp.global.get("events") {
    @runtime.Array(events) =>
      assert_eq(events.elements.map(value => value.to_string()), [
        "handler", "reject",
      ])
    value => fail("expected custom reject effects, got " + value.to_string())
  }
  assert_eq(interp.agent.job_queue.length(), 1)
  interp.drain_jobs()
  match interp.global.get("events") {
    @runtime.Array(events) =>
      assert_eq(events.elements.map(value => value.to_string()), [
        "handler", "reject", "suffix",
      ])
    value => fail("expected retained suffix, got " + value.to_string())
  }
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate handler throw retains mutation and dependent enqueue" {
  let source =
    #|var events = [];
    #|Promise.resolve().then(function() { events.push("before"); throw "boom"; }).catch(function(error) { events.push("caught:" + error); });
    #|Promise.resolve().then(function() { events.push("sibling"); });
  let (interp, evidence) = promise_candidate_run_and_drain_for_wb(source)
  match interp.global.get("events") {
    @runtime.Array(events) =>
      assert_eq(events.elements.map(value => value.to_string()), [
        "before", "sibling", "caught:boom",
      ])
    value => fail("expected retained handler effects, got " + value.to_string())
  }
  assert_eq(interp.agent.job_queue.length(), 0)
  assert_true(evidence.val.summary.bytecode_starts > 1)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
fn assert_microtask_clean_route(
  evidence : Ref[CandidateRouteEvidence],
) -> Unit raise {
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
fn microtask_event_activation_id(event : CandidateRouteEvent) -> Int32 {
  match event {
    CandidateRoutePreparedEvent(event) => event.activation_id
    CandidateRouteStartedEvent(event) => event.activation_id
    CandidateRouteCompletedEvent(event) => event.activation_id
  }
}

///|
fn assert_microtask_complete_lifecycle(
  events : Array[CandidateRouteEvent],
  activation_id : Int32,
) -> Unit raise {
  let offset = activation_id * 3
  assert_true(events[offset] is CandidateRoutePreparedEvent(_))
  assert_true(events[offset + 1] is CandidateRouteStartedEvent(_))
  assert_true(events[offset + 2] is CandidateRouteCompletedEvent(_))
  assert_eq(microtask_event_activation_id(events[offset]), activation_id)
  assert_eq(microtask_event_activation_id(events[offset + 1]), activation_id)
  assert_eq(microtask_event_activation_id(events[offset + 2]), activation_id)
}

///|
test "canonical microtask source keeps its accepted hash" {
  let source_hash = @crypto.bytes_to_hex_string(
    @crypto.sha256(@encoding.encode(UTF8, @workloads.MICROTASK_DRAIN_200_SRC)),
  )
  assert_eq(
    source_hash, "2501874aef97eb3ba53a551e16df551478f17fbe30453d32f96b1d363886782f",
  )
  assert_eq(@workloads.MICROTASK_DRAIN_200_OUTPUT, "200")
}

///|
test "graduates canonical microtask_drain_200 and reuses Engine" {
  let source = @workloads.MICROTASK_DRAIN_200_SRC
  let program = prepare_candidate_program(
    @parser.parse(source, goal=@token.Script).stmts,
  )
  assert_true(program.root.selection is UseBytecode(ManagedSuspension))
  assert_eq(program.root.children.length(), 2)
  for child in program.root.children {
    assert_true(child.selection is UseBytecode(ManagedSuspension))
  }

  let (interp, host) = new_compiler_test_interpreter()
  let (_, evidence) = run_candidate_program_with_summary(
    interp,
    @parser.parse(source, goal=@token.Script).stmts,
  )
  assert_eq(evidence.val.events.length(), 0)
  assert_eq(evidence.val.summary.bytecode_starts, 1)
  assert_eq(evidence.val.summary.normal_completions, 1)
  assert_eq(interp.agent.job_queue.length(), 200)
  assert_eq(host.pending_timer_count(), 1)
  interp.drain_jobs()
  assert_eq(interp.global.get("counter").to_string(), "200")
  assert_eq(evidence.val.summary.bytecode_starts, 201)
  assert_eq(evidence.val.summary.normal_completions, 201)
  assert_eq(interp.agent.job_queue.length(), 0)
  assert_eq(host.pending_timer_count(), 1)
  host.run_timers(interp)
  assert_eq(host.output, ["200"])
  assert_eq(interp.agent.job_queue.length(), 0)
  assert_eq(host.pending_timer_count(), 0)
  assert_eq(evidence.val.summary.verified_decisions, 202)
  assert_eq(evidence.val.summary.bytecode_starts, 202)
  assert_eq(evidence.val.summary.normal_completions, 202)
  assert_eq(evidence.val.summary.abrupt_completions, 0)
  assert_eq(evidence.val.summary.maximum_concurrent_activations, 1)
  assert_microtask_clean_route(evidence)

  let reuse_source =
    #|Promise.resolve().then(function() { counter = counter + 1; });
  let (_, reuse_evidence) = run_candidate_program_with_summary(
    interp,
    @parser.parse(reuse_source, goal=@token.Script).stmts,
  )
  assert_eq(reuse_evidence.val.summary.bytecode_starts, 1)
  assert_eq(reuse_evidence.val.summary.normal_completions, 1)
  assert_eq(interp.agent.job_queue.length(), 1)
  assert_eq(host.pending_timer_count(), 0)
  interp.drain_jobs()
  assert_eq(interp.global.get("counter").to_string(), "201")
  assert_eq(interp.agent.job_queue.length(), 0)
  assert_eq(host.pending_timer_count(), 0)
  assert_eq(reuse_evidence.val.summary.bytecode_starts, 2)
  assert_eq(reuse_evidence.val.summary.normal_completions, 2)
  assert_eq(reuse_evidence.val.summary.maximum_concurrent_activations, 1)
  assert_microtask_clean_route(reuse_evidence)
}

///|
test "preserves mixed microtask FIFO before timer checkpoint" {
  let source =
    #|var events = "";
    #|queueMicrotask(function() { events = events + "A"; });
    #|Promise.resolve().then(function() {
    #|  events = events + "B";
    #|  queueMicrotask(function() { events = events + "D"; });
    #|});
    #|queueMicrotask(function() { events = events + "C"; });
    #|setTimeout(function() { events = events + "T"; }, 0);
  let (interp, host) = new_compiler_test_interpreter()
  let (_, evidence) = run_candidate_program_with_evidence(
    interp,
    @parser.parse(source, goal=@token.Script).stmts,
  )
  assert_eq(interp.agent.job_queue.length(), 3)
  assert_eq(host.pending_timer_count(), 1)
  interp.drain_jobs()
  assert_eq(interp.global.get("events").to_string(), "ABCD")
  assert_eq(interp.agent.job_queue.length(), 0)
  assert_eq(host.pending_timer_count(), 1)
  host.run_timers(interp)
  assert_eq(interp.global.get("events").to_string(), "ABCDT")
  assert_eq(host.pending_timer_count(), 0)
  assert_eq(evidence.val.summary.bytecode_starts, 6)
  assert_eq(evidence.val.summary.normal_completions, 6)
  assert_eq(evidence.val.summary.maximum_concurrent_activations, 1)
  assert_eq(evidence.val.events.length(), 18)
  for activation_id in 0..<6 {
    assert_microtask_complete_lifecycle(evidence.val.events, activation_id)
  }
  assert_microtask_clean_route(evidence)
}

///|
test "drains a finite 1000 stage Promise reaction chain" {
  let source =
    #|var chainValue = 0;
    #|var chain = Promise.resolve(0);
    #|for (var i = 0; i < 1000; i++) {
    #|  chain = chain.then(function(value) { return value + 1; });
    #|}
    #|chain.then(function(value) { chainValue = value; });
  let (interp, host) = new_compiler_test_interpreter()
  let (_, evidence) = run_candidate_program_with_summary(
    interp,
    @parser.parse(source, goal=@token.Script).stmts,
  )
  assert_eq(evidence.val.events.length(), 0)
  assert_eq(evidence.val.summary.bytecode_starts, 1)
  assert_eq(evidence.val.summary.normal_completions, 1)
  assert_eq(interp.agent.job_queue.length(), 1)
  interp.drain_jobs()
  assert_eq(interp.global.get("chainValue").to_string(), "1000")
  assert_eq(interp.agent.job_queue.length(), 0)
  assert_eq(host.pending_timer_count(), 0)
  assert_eq(evidence.val.summary.verified_decisions, 1002)
  assert_eq(evidence.val.summary.bytecode_starts, 1002)
  assert_eq(evidence.val.summary.normal_completions, 1002)
  assert_eq(evidence.val.summary.abrupt_completions, 0)
  assert_eq(evidence.val.summary.maximum_concurrent_activations, 1)
  assert_microtask_clean_route(evidence)
}

///|
fn assert_candidate_promise_guard(
  interp : @runtime.Interpreter,
  call_source : String,
) -> Unit raise Error {
  guard @runtime.ExecutionPolicy::new(
      1000L,
      100L,
      @runtime.InterruptionHandle(),
    )
    is Ok(policy) else {
    fail("expected a valid Promise combinator guard policy")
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
  guard caught is Some(error) else {
    fail("Promise combinator native work must exhaust bounded budget")
  }
  assert_eq(
    @runtime.execution_control_failure_code(error),
    Some("execution-limit"),
  )
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
fn assert_candidate_promise_finite(
  interp : @runtime.Interpreter,
  call_source : String,
) -> Unit raise Error {
  guard @runtime.ExecutionPolicy::new(
      1000L,
      100L,
      @runtime.InterruptionHandle(),
    )
    is Ok(policy) else {
    fail("expected a valid Promise combinator policy")
  }
  let evidence : Ref[CandidateRouteEvidence] = {
    val: CandidateRouteEvidence(trace=true),
  }
  interp.with_execution_policy(policy, () => {
    ignore(
      run_candidate_program_with_recorder(
        interp,
        @parser.parse(call_source, goal=@token.Script).stmts,
        evidence,
      ),
    )
  })
  assert_true(evidence.val.summary.bytecode_starts > 0)
  assert_eq(evidence.val.summary.tree_starts, 0)
  assert_eq(evidence.val.summary.fallback_violations, 0)
  assert_eq(evidence.val.summary.replay_violations, 0)
  assert_eq(evidence.val.summary.active_activations, 0)
}

///|
test "candidate Promise combinator guards preserve Bytecode route integrity" {
  let interp = new_compiler_wbtest_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      (
        #|var largeArray = new Array(100000);
        #|function all() { return Promise.all(largeArray); }
        #|function race() { return Promise.race(largeArray); }
        #|function allSettled() {
        #|  return Promise.allSettled(largeArray);
        #|}
        #|function any() { return Promise.any(largeArray); }
      ),
    ),
  )
  for call_source in ["all();", "race();", "allSettled();", "any();"] {
    assert_candidate_promise_guard(interp, call_source)
  }
}

///|
test "candidate Promise combinators complete finite iterables on Bytecode route" {
  let interp = @builtins.new_interpreter()
  ignore(
    run_executor_neutral_bytecode(
      interp,
      (
        #|var smallArray = [1, 2];
        #|var finiteLog = [];
        #|function finiteAll() {
        #|  return Promise.all(smallArray).then(v => finiteLog.push('all:' + v.join(',')));
        #|}
        #|function finiteRace() {
        #|  return Promise.race(smallArray).then(v => finiteLog.push('race:' + v));
        #|}
        #|function finiteAllSettled() {
        #|  return Promise.allSettled(smallArray).then(v => finiteLog.push('settled:' + v.length));
        #|}
        #|function finiteAny() {
        #|  return Promise.any(smallArray).then(v => finiteLog.push('any:' + v));
        #|}
      ),
    ),
  )
  for
    call_source in [
      "finiteAll();", "finiteRace();", "finiteAllSettled();", "finiteAny();",
    ] {
    assert_candidate_promise_finite(interp, call_source)
  }
  interp.drain_jobs()
  let result = run_executor_neutral_bytecode(interp, "finiteLog.join('|');")
  inspect(result, content="all:1,2|race:1|settled:2|any:1")
}
