///|
priv struct PromiseTrackerHooks {
  operations : Array[@js_engine.RejectionOperation]
  observed_reasons : Array[String]
}

///|
impl @js_engine.HostHooks for PromiseTrackerHooks with fn promise_rejection_tracker(
  self,
  promise,
  operation,
) {
  self.operations.push(operation)
  if (promise.promise_state() catch { _ => None }) is Some(Rejected(reason)) {
    self.observed_reasons.push(reason.to_string())
  }
}

///|
priv suberror PromiseInspectionAbort {
  PromiseInspectionAbort(String)
}

///|
test "Value::promise_state observes Pending, Fulfilled, and Rejected across explicit drain_jobs" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()

  // Immediately settled Promises
  let resolved = realm.eval("Promise.resolve(42)")
  guard resolved.promise_state() is Some(Fulfilled(v)) else {
    fail("expected Fulfilled")
  }
  assert_eq(v.as_int(), 42)
  assert_eq(resolved.promise_state().unwrap().to_string(), "Promise { 42 }")

  let rejected = realm.eval("Promise.reject('boom')")
  guard rejected.promise_state() is Some(Rejected(reason)) else {
    fail("expected Rejected")
  }
  assert_eq(reason.as_string(), "boom")
  assert_eq(
    rejected.promise_state().unwrap().to_string(),
    "Promise { <rejected> boom }",
  )

  // Async function pending until drain_jobs()
  let chained = realm.eval(
    (
      #|async function doubleAsync(x) {
      #|  await Promise.resolve();
      #|  return x * 2;
      #|}
      #|doubleAsync(21);
    ),
  )
  assert_true(chained.promise_state() is Some(Pending))
  assert_eq(
    chained.promise_state().unwrap().to_string(),
    "Promise { <pending> }",
  )
  assert_true(agent.has_pending_jobs())

  ignore(agent.drain_jobs())
  guard chained.promise_state() is Some(Fulfilled(doubled)) else {
    fail("expected Fulfilled after drain_jobs")
  }
  assert_eq(doubled.as_int(), 42)

  // Deferred rejection resolved later
  let deferred_rej = realm.eval(
    (
      #|let failLater;
      #|const p = new Promise((_, reject) => { failLater = reject; });
      #|p;
    ),
  )
  assert_true(deferred_rej.promise_state() is Some(Pending))
  ignore(realm.eval("failLater({ code: 503 });"))
  guard deferred_rej.promise_state() is Some(Rejected(err_obj)) else {
    fail("expected Rejected after failLater")
  }
  assert_eq(err_obj.get_as("code"), 503)
}

///|
test "Value::promise_state runs no guest code, invokes no getters/thenables, and drains no jobs" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()

  // Pending job side-effect must not run during inspection
  let pending = realm.eval(
    (
      #|let sideEffects = 0;
      #|const p = Promise.resolve(1).then((x) => {
      #|  sideEffects += 1;
      #|  return x + 1;
      #|});
      #|Object.defineProperty(p, "then", {
      #|  get() {
      #|    sideEffects += 100;
      #|    throw new Error("getter must not run");
      #|  },
      #|});
      #|p;
    ),
  )
  assert_true(agent.has_pending_jobs())
  assert_true(pending.promise_state() is Some(Pending))
  assert_true(pending.promise_state() is Some(Pending))
  assert_true(agent.has_pending_jobs())
  let effects_before : Int32 = realm.eval_as("sideEffects")
  assert_eq(effects_before, 0)

  // Non-Promises, ordinary objects, and thenables return None without executing JS
  let non_promises : Array[@js_engine.Value] = [
    realm.undefined(),
    realm.null(),
    realm.eval("true"),
    realm.eval("123"),
    realm.eval("'hello'"),
    realm.eval("Symbol('s')"),
    realm.eval("[1, 2, 3]"),
    realm.eval("() => 1"),
    realm.eval("({ a: 1 })"),
    realm.eval("({ then(resolve) { sideEffects += 1000; resolve(99); } })"),
    realm.eval(
      "({ get then() { sideEffects += 10000; throw new Error('boom'); } })",
    ),
  ]
  for v in non_promises {
    assert_true(v.promise_state() is None)
  }
  let effects_after_non_promises : Int32 = realm.eval_as("sideEffects")
  assert_eq(effects_after_non_promises, 0)
  assert_true(agent.has_pending_jobs())
}

///|
test "Value::promise_state preserves settled value and reason identity across repeated reads" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()

  let fulfilled_obj = realm.eval(
    "globalThis.payload = { id: 7 }; Promise.resolve(payload)",
  )
  guard fulfilled_obj.promise_state() is Some(Fulfilled(v1)) else {
    fail("expected Fulfilled")
  }
  guard fulfilled_obj.promise_state() is Some(Fulfilled(v2)) else {
    fail("expected Fulfilled on second read")
  }
  let payload = realm["payload"]
  assert_true(v1.strict_equal(v2))
  assert_true(v1.strict_equal(payload))

  let rejected_obj = realm.eval(
    "globalThis.err = new Error('fail'); Promise.reject(err)",
  )
  guard rejected_obj.promise_state() is Some(Rejected(r1)) else {
    fail("expected Rejected")
  }
  guard rejected_obj.promise_state() is Some(Rejected(r2)) else {
    fail("expected Rejected on second read")
  }
  let err = realm["err"]
  assert_true(r1.strict_equal(r2))
  assert_true(r1.strict_equal(err))

  // NaN and -0 identity via SameValue
  let neg_zero = realm.eval("Promise.resolve(-0)")
  guard neg_zero.promise_state() is Some(Fulfilled(nz1)) else {
    fail("expected Fulfilled(-0)")
  }
  guard neg_zero.promise_state() is Some(Fulfilled(nz2)) else {
    fail("expected Fulfilled(-0) on second read")
  }
  assert_true(nz1.same_value(nz2))
  let pos_zero = realm.eval("0")
  assert_false(nz1.same_value(pos_zero))
}

///|
test "Value::promise_state does not mark rejection handled or emit extra tracker notifications" {
  let hooks : PromiseTrackerHooks = { operations: [], observed_reasons: [], }
  let agent = @js_engine.Agent(hooks~)
  let realm = agent.create_realm()

  let rejected = realm.eval("Promise.reject('unhandled-reason')")
  assert_eq(hooks.operations.length(), 1)
  assert_true(hooks.operations[0] == @js_engine.RejectionOperation::Reject)
  assert_eq(hooks.observed_reasons, ["unhandled-reason"])

  // Repeated inspection must not mark is_handled or emit Handle/Reject
  guard rejected.promise_state() is Some(Rejected(r1)) else {
    fail("expected Rejected")
  }
  guard rejected.promise_state() is Some(Rejected(r2)) else {
    fail("expected Rejected")
  }
  assert_eq(r1.as_string(), "unhandled-reason")
  assert_true(r1.strict_equal(r2))
  assert_eq(hooks.operations.length(), 1)

  // Later attaching a JS .catch() handler still transitions is_handled and notifies Handle
  realm["rejectedPromise"] = rejected
  ignore(realm.eval("rejectedPromise.catch(() => {});"))
  assert_eq(hooks.operations.length(), 2)
  assert_true(hooks.operations[1] == @js_engine.RejectionOperation::Handle)
}

///|
test "Value::promise_state rejects Closed and Faulted Agents with InvalidState" {
  // Closed Agent
  let agent1 = @js_engine.Agent()
  let realm1 = agent1.create_realm()
  let p1 = realm1.eval("Promise.resolve(1)")
  agent1.close()

  let closed_res : Result[@js_engine.PromiseState?, @js_engine.EngineError] = Ok(
    p1.promise_state(),
  ) catch {
    e => Err(e)
  }
  guard closed_res is Err(InvalidState(@js_engine.AgentState::Closed, diag)) else {
    fail("expected InvalidState(Closed)")
  }
  assert_eq(diag.operation, @js_engine.Operation::InspectPromise)
  assert_eq(diag.integrity, @js_engine.EngineIntegrity::Discard)

  // Faulted Agent
  let agent2 = @js_engine.Agent()
  let realm2 = agent2.create_realm()
  let p2 = realm2.eval("Promise.resolve(2)")
  realm2.define_function("abortHost", fn(ctx, _args) raise {
    ctx.terminate(PromiseInspectionAbort("fatal"))
  })
  let term_res : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm2.eval("abortHost()"),
  ) catch {
    e => Err(e)
  }
  assert_true(term_res is Err(Terminated(_, _)))
  assert_eq(agent2.state(), @js_engine.AgentState::Faulted)

  let faulted_res : Result[@js_engine.PromiseState?, @js_engine.EngineError] = Ok(
    p2.promise_state(),
  ) catch {
    e => Err(e)
  }
  guard faulted_res is Err(InvalidState(@js_engine.AgentState::Faulted, diag2)) else {
    fail("expected InvalidState(Faulted)")
  }
  assert_eq(diag2.operation, @js_engine.Operation::InspectPromise)
  assert_eq(diag2.integrity, @js_engine.EngineIntegrity::Discard)
}

///|
test "Value::promise_state preserves cross-Realm ownership on same Agent and rejects foreign Agent" {
  let agent = @js_engine.Agent()
  let realm1 = agent.create_realm()
  let realm2 = agent.create_realm()

  let p_from_r2 = realm2.eval(
    (
      #|async function produce() {
      #|  await Promise.resolve();
      #|  return { origin: "realm2" };
      #|}
      #|produce();
    ),
  )
  realm1["sharedPromise"] = p_from_r2
  let p_from_r1 = realm1["sharedPromise"]

  assert_true(p_from_r1.promise_state() is Some(Pending))
  assert_true(p_from_r2.promise_state() is Some(Pending))

  ignore(agent.drain_jobs())

  guard p_from_r1.promise_state() is Some(Fulfilled(v_r1)) else {
    fail("expected Fulfilled from realm1 handle")
  }
  guard p_from_r2.promise_state() is Some(Fulfilled(v_r2)) else {
    fail("expected Fulfilled from realm2 handle")
  }
  assert_true(v_r1.strict_equal(v_r2))
  assert_eq(v_r1.get_as("origin"), "realm2")

  // Same-Agent cross-Realm use is allowed
  realm2["received"] = v_r1
  let same_identity : Bool = realm2.eval_as("received.origin === 'realm2'")
  assert_true(same_identity)

  // Passing the settled Value into a different Agent is rejected as ForeignValue
  let other_agent = @js_engine.Agent()
  let other_realm = other_agent.create_realm()
  let foreign_res : Result[Unit, @js_engine.EngineError] = Ok(
    other_realm.set("stolen", v_r1),
  ) catch {
    e => Err(e)
  }
  assert_true(foreign_res is Err(ForeignValue))
}
