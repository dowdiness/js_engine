///|
test "Agent and Realm evaluate scripts, share Job Queue, and isolate globals" {
  let agent = @js_engine.Agent()
  let realm_a = agent.create_realm()
  let realm_b = agent.create_realm()
  ignore(realm_a.eval("globalThis.tag = 'A';"))
  ignore(realm_b.eval("globalThis.tag = 'B';"))
  assert_eq(realm_a["tag"].as_string(), "A")
  assert_eq(realm_b["tag"].as_string(), "B")

  // Cross-realm Promise jobs share one Agent Job Queue
  ignore(
    realm_a.eval(
      "const order = []; globalThis.order = order; Promise.resolve().then(() => order.push('A1'));",
    ),
  )
  ignore(
    realm_b.eval(
      "const order = []; globalThis.order = order; Promise.resolve().then(() => order.push('B1'));",
    ),
  )
  assert_true(agent.has_pending_jobs())
  assert_false(agent.drain_jobs())
  assert_false(agent.has_pending_jobs())
  json_inspect(realm_a["order"].to_json(), content=["A1"])
  json_inspect(realm_b["order"].to_json(), content=["B1"])
}

///|
test "Script parse and evaluate lifecycle is reusable" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  ignore(realm.eval("let count = 0;"))
  let script = realm.parse_script("count += 1; count", name="inc.js")
  assert_eq(realm.evaluate_script(script).as_int(), 1)
  assert_eq(realm.evaluate_script(script).as_int(), 2)
  assert_eq(realm.evaluate_script(script).as_int(), 3)
}

///|
test "Module parse, link, evaluate, and namespace via HostHooks" {
  let ns = test_run_modules([
    ("./math.js", "export function add(a, b) { return a + b; }"),
    (
      "./main.js", "import { add } from './math.js'; export const sum = add(19, 23);",
    ),
  ])
  assert_eq(ns["sum"].as_int(), 42)
}

///|
test "IntoValue, FromValue, call, call_as, call_method, and construct" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  ignore(
    realm.eval(
      (
        #|function multiply(a, b) { return a * b; }
        #|var box = { factor: 3, scale(x) { return this.factor * x; } };
        #|var Point = class Point { constructor(x, y) { this.x = x; this.y = y; } };
      ),
    ),
  )
  let product : Int32 = realm["multiply"].call_as([6, 7])
  assert_eq(product, 42)
  let scaled = realm["box"].call_method("scale", [14])
  assert_eq(scaled.as_int(), 42)
  let pt = realm["Point"].construct([3, 4])
  assert_eq(pt["x"].as_int(), 3)
  assert_eq(pt["y"].as_int(), 4)
  json_inspect(pt.own_keys(), content=["x", "y"])
}

///|
test "define_function and CallContext bridge host callbacks and JS exceptions" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  realm.define_function("hostAdd", fn(ctx, args) raise {
    let a = args[0].as_int()
    let b = args[1].as_int()
    @js_engine.IntoValue::into_value(a + b, ctx.realm())
  })
  assert_eq(realm.eval("hostAdd(20, 22)").as_int(), 42)

  // Throwing a JS value from a host callback is catchable by JS try/catch
  realm.define_function("hostThrow", fn(ctx, args) raise {
    ctx.throw_value(args[0])
    ctx.realm().undefined()
  })
  assert_eq(
    realm.eval("try { hostThrow('boom'); 'none' } catch (e) { e }").as_string(),
    "boom",
  )
}

///|
test "ForeignValue rejected when mixing Values across Agents" {
  let agent_a = @js_engine.Agent()
  let realm_a = agent_a.create_realm()
  let agent_b = @js_engine.Agent()
  let realm_b = agent_b.create_realm()
  let obj_b = realm_b.create_object()
  let result : Result[Unit, @js_engine.EngineError] = try {
    realm_a["foreign"] = obj_b
    Ok(())
  } catch {
    err => Err(err)
  }
  assert_true(result is Err(@js_engine.EngineError::ForeignValue))
}

///|
test "Agent close transitions to Closed and rejects subsequent operations" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  assert_eq(agent.state(), @js_engine.AgentState::Available)
  agent.close()
  assert_eq(agent.state(), @js_engine.AgentState::Closed)
  let res : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("1 + 1"),
  ) catch {
    err => Err(err)
  }
  assert_true(res is Err(@js_engine.EngineError::InvalidState(Closed, _)))
}

///|
test "ExecutionPolicy enforces step budget and interruption" {
  let interruption = @js_engine.InterruptionHandle()
  let policy = match @js_engine.ExecutionPolicy::new(200L, 100L, interruption) {
    Ok(p) => p
    Err(_) => fail("valid policy")
  }
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let res : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm.eval("while (true) {}", policy~),
  ) catch {
    err => Err(err)
  }
  match res {
    Err(@js_engine.EngineError::Terminated(_, diag)) =>
      assert_eq(diag.kind, @js_engine.FailureKind::ExecutionLimit)
    _ => fail("expected Terminated(ExecutionLimit)")
  }
}

///|
priv struct PolicyRejectHooks {
  rejections : Array[@js_engine.RejectionOperation]
  block_eval : Bool
}

///|
impl @js_engine.HostHooks for PolicyRejectHooks with fn promise_rejection_tracker(
  self,
  _promise,
  operation,
) {
  self.rejections.push(operation)
}

///|
impl @js_engine.HostHooks for PolicyRejectHooks with fn ensure_can_compile_strings(
  self,
  _realm,
) raise {
  if self.block_eval {
    fail("CSP blocks dynamic code generation")
  }
}

///|
test "HostHooks promise_rejection_tracker and ensure_can_compile_strings fire" {
  let hooks : PolicyRejectHooks = { rejections: [], block_eval: true, }
  let agent = @js_engine.Agent(hooks~)
  let realm = agent.create_realm()
  ignore(realm.eval("Promise.reject(new Error('unhandled'));"))
  ignore(agent.drain_jobs())
  assert_true(hooks.rejections.length() >= 1)
  assert_true(hooks.rejections[0] == @js_engine.RejectionOperation::Reject)

  let blocked = realm.eval(
    "try { eval('1+1'); 'allowed' } catch (e) { e.name }",
  )
  assert_eq(blocked.as_string(), "EvalError")
}

///|
test "define_global reports GlobalConflict and to_json reports ConversionFailed" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  realm.define_global("CONFIG", 1)
  let conflict : Result[Unit, @js_engine.EngineError] = Ok(
    realm.define_global("CONFIG", 2),
  ) catch {
    e => Err(e)
  }
  assert_true(conflict is Err(@js_engine.EngineError::GlobalConflict(_)))

  let fn_val = realm.eval("() => 1")
  let conv : Result[Json, @js_engine.EngineError] = Ok(fn_val.to_json()) catch {
    e => Err(e)
  }
  assert_true(conv is Err(@js_engine.EngineError::ConversionFailed(_)))
}

///|
test "generic indexing, eval_as/get_as, Option/Map/Unit FromValue/IntoValue, and ArrayView slices" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()

  // Generic #alias("_[_]=_") accepts any IntoValue directly
  let obj = realm.create_object()
  obj["count"] = 42
  obj["label"] = "ok"
  obj["missing"] = (None : Int32?)
  obj["present"] = (Some("yes") : String?)
  realm["cfg"] = obj
  realm["flag"] = true

  let count : Int32 = obj.get_as("count")
  assert_eq(count, 42)
  let label : String = obj.get_as("label")
  assert_eq(label, "ok")
  let missing : Int32? = obj.get_as("missing")
  assert_eq(missing, None)
  let present : String? = obj.get_as("present")
  assert_eq(present, Some("yes"))
  let flag : Bool = realm.eval_as("flag")
  assert_eq(flag, true)

  // FromValue for Unit and Option[T] on null/undefined
  let void_res : Unit = realm.eval_as("undefined")
  assert_eq(void_res, ())
  let null_opt : String? = realm.eval_as("null")
  assert_eq(null_opt, None)

  // FromValue for Map[String, Int32]
  let scores : Map[String, Int32] = realm.eval_as("({ a: 1, b: 2 })")
  assert_eq(scores.get("a"), Some(1))
  assert_eq(scores.get("b"), Some(2))

  // ArrayView slice forwarding without copy
  let sum_fn = realm.eval("(x, y) => x + y")
  let all_args : Array[&@js_engine.IntoValue] = [0, 10, 32]
  let total : Int32 = sum_fn.call_as(all_args[1:])
  assert_eq(total, 42)

  // Polymorphic CallContext::throw_value returns Value directly without dummy return
  let err_ctor = realm["Error"]
  realm.define_function("boom", fn(ctx, _args) raise {
    let err = ctx.construct(err_ctor, ["boom"])
    ctx.throw_value(err)
  })
  let caught : String = realm.eval_as(
    "try { boom(); 'none' } catch (e) { e.message }",
  )
  assert_eq(caught, "boom")
}

///|
test "Agent::with_policy, Agent::check_budget, multi-realm drain_jobs, and generic CallContext::set" {
  let agent = @js_engine.Agent()
  let realm_a = agent.create_realm()
  let realm_b = agent.create_realm()

  // Generic CallContext::set accepts MoonBit IntoValue directly
  realm_a.define_function("tag", fn(ctx, args) raise {
    let target = args[0]
    ctx.set(target, "tagged", true)
    ctx.set(target, "count", 7)
    target
  })
  let tagged_count : Int32 = realm_a.eval_as("tag({}).count")
  assert_eq(tagged_count, 7)

  // Agent::with_policy shares one step budget across multiple Realms + check_budget
  let policy = @js_engine.ExecutionPolicy::new(
    50L,
    64L,
    @js_engine.InterruptionHandle(),
  ).unwrap()
  let shared_total : Int32 = agent.with_policy(policy, fn() raise @js_engine.EngineError {
    agent.check_budget()
    let a : Int32 = realm_a.eval_as("10 + 5")
    let b : Int32 = realm_b.eval_as("20 + 7")
    a + b
  })
  assert_eq(shared_total, 42)

  // Agent::drain_jobs attributes a thrown microtask error to the enqueuing Realm
  let fail_b = realm_b.eval("() => { throw new Error('from-realm-b'); }")
  realm_b.enqueue_job(fail_b)
  let mut caught_msg = ""
  ignore(agent.drain_jobs()) catch {
    @js_engine.Thrown(val, _diag) => caught_msg = val.get_as("message")
    other => fail("unexpected error: \{other}")
  }
  assert_eq(caught_msg, "from-realm-b")
}

///|
test "IntoValue and FromValue for Bytes and BytesView round-trip via ArrayBuffer" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let payload : Bytes = b"\x01\x02\x7f\xff"
  realm["buf"] = payload
  realm["slice"] = payload[1:3]
  assert_eq((realm.eval_as("buf instanceof ArrayBuffer") : Bool), true)
  assert_eq((realm.eval_as("buf.byteLength") : Int32), 4)
  assert_eq(
    (realm.eval_as("Array.from(new Uint8Array(buf)).join(',')") : String),
    "1,2,127,255",
  )
  assert_eq(
    (realm.eval_as("Array.from(new Uint8Array(slice)).join(',')") : String),
    "2,127",
  )
  // Mutate in JS and read back as MoonBit Bytes
  ignore(realm.eval("new Uint8Array(buf)[0] = 0x2a"))
  let out : Bytes = realm.global_this().get_as("buf")
  assert_eq(out, b"\x2a\x02\x7f\xff")
  // Non-ArrayBuffer raises TypeMismatch
  let mut mismatch = false
  ignore((realm.eval_as("123") : Bytes)) catch {
    @js_engine.TypeMismatch(_) => mismatch = true
    other => fail("expected TypeMismatch, got: \{other}")
  }
  assert_true(mismatch)
}

///|
test "budget, depth, and interruption terminations keep Agent Available with Unknown integrity" {
  // Step budget exhaustion
  let budget_agent = @js_engine.Agent()
  let budget_realm = budget_agent.create_realm()
  let budget_policy = @js_engine.ExecutionPolicy::new(
    50L,
    64L,
    @js_engine.InterruptionHandle(),
  ).unwrap()
  let budget_res : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    budget_realm.eval("while (true) {}", policy=budget_policy),
  ) catch {
    err => Err(err)
  }
  match budget_res {
    Err(@js_engine.EngineError::Terminated(_, diag)) => {
      assert_eq(diag.kind, @js_engine.FailureKind::ExecutionLimit)
      assert_eq(diag.integrity, @js_engine.EngineIntegrity::Unknown)
      assert_eq(diag.retained_effects, @js_engine.RetainedEffects::MayRemain)
    }
    _ => fail("expected Terminated(ExecutionLimit)")
  }
  assert_eq(budget_agent.state(), @js_engine.AgentState::Available)
  assert_true(budget_agent.terminal_cause() is None)
  // Mechanically callable on the same Agent (not Faulted), though unsafe to rely on
  let next_val : Int32 = budget_realm.eval_as("1 + 1")
  assert_eq(next_val, 2)

  // Stack-depth limit
  let depth_agent = @js_engine.Agent()
  let depth_realm = depth_agent.create_realm()
  let depth_policy = @js_engine.ExecutionPolicy::new(
    10000L,
    5L,
    @js_engine.InterruptionHandle(),
  ).unwrap()
  let depth_res : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    depth_realm.eval(
      "function f(n) { return n === 0 ? 0 : 1 + f(n - 1); } f(64);",
      policy=depth_policy,
    ),
  ) catch {
    err => Err(err)
  }
  match depth_res {
    Err(@js_engine.EngineError::Terminated(_, diag)) => {
      assert_eq(diag.kind, @js_engine.FailureKind::StackDepthLimit)
      assert_eq(diag.integrity, @js_engine.EngineIntegrity::Unknown)
      assert_eq(diag.retained_effects, @js_engine.RetainedEffects::MayRemain)
    }
    _ => fail("expected Terminated(StackDepthLimit)")
  }
  assert_eq(depth_agent.state(), @js_engine.AgentState::Available)
  assert_true(depth_agent.terminal_cause() is None)

  // Pre-requested interruption
  let int_agent = @js_engine.Agent()
  let int_realm = int_agent.create_realm()
  let interruption = @js_engine.InterruptionHandle()
  interruption.request()
  let int_policy = @js_engine.ExecutionPolicy::new(100L, 64L, interruption).unwrap()
  let int_res : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    int_realm.eval("1 + 1", policy=int_policy),
  ) catch {
    err => Err(err)
  }
  match int_res {
    Err(@js_engine.EngineError::Terminated(_, diag)) => {
      assert_eq(diag.kind, @js_engine.FailureKind::Interrupted)
      assert_eq(diag.integrity, @js_engine.EngineIntegrity::Unknown)
      assert_eq(diag.retained_effects, @js_engine.RetainedEffects::MayRemain)
    }
    _ => fail("expected Terminated(Interrupted)")
  }
  assert_eq(int_agent.state(), @js_engine.AgentState::Available)
  assert_true(int_agent.terminal_cause() is None)
}

///|
test "host callback failure faults Agent across all Realms and rejects subsequent operations" {
  let agent = @js_engine.Agent()
  let realm_a = agent.create_realm()
  let realm_b = agent.create_realm()
  realm_a.define_function("hostBoom", fn(_ctx, _args) raise {
    fail("host callback failed")
  })
  let res : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm_a.eval("hostBoom()"),
  ) catch {
    err => Err(err)
  }
  match res {
    Err(@js_engine.EngineError::HostFailed(_, diag)) => {
      assert_eq(diag.kind, @js_engine.FailureKind::HostFailure)
      assert_eq(diag.integrity, @js_engine.EngineIntegrity::Discard)
      assert_eq(diag.retained_effects, @js_engine.RetainedEffects::MayRemain)
    }
    _ => fail("expected HostFailed")
  }
  assert_eq(agent.state(), @js_engine.AgentState::Faulted)
  assert_true(agent.terminal_cause() is Some(_))

  let next_a : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm_a.eval("1 + 1"),
  ) catch {
    err => Err(err)
  }
  assert_true(next_a is Err(@js_engine.EngineError::InvalidState(Faulted, _)))

  let next_b : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm_b.eval("1 + 1"),
  ) catch {
    err => Err(err)
  }
  assert_true(next_b is Err(@js_engine.EngineError::InvalidState(Faulted, _)))
}

///|
test "ctx.terminate faults Agent across all Realms with Discard integrity" {
  let agent = @js_engine.Agent()
  let realm_a = agent.create_realm()
  let realm_b = agent.create_realm()
  realm_a.define_function("hostStop", fn(ctx, _args) raise {
    ctx.terminate(Failure::Failure("explicit host termination"))
  })
  let res : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm_a.eval("hostStop()"),
  ) catch {
    err => Err(err)
  }
  match res {
    Err(@js_engine.EngineError::Terminated(_, diag)) => {
      assert_eq(diag.kind, @js_engine.FailureKind::ExecutionTermination)
      assert_eq(diag.integrity, @js_engine.EngineIntegrity::Discard)
      assert_eq(diag.retained_effects, @js_engine.RetainedEffects::MayRemain)
    }
    _ => fail("expected Terminated(ExecutionTermination)")
  }
  assert_eq(agent.state(), @js_engine.AgentState::Faulted)
  assert_true(agent.terminal_cause() is Some(_))

  let next_b : Result[@js_engine.Value, @js_engine.EngineError] = Ok(
    realm_b.eval("1 + 1"),
  ) catch {
    err => Err(err)
  }
  assert_true(next_b is Err(@js_engine.EngineError::InvalidState(Faulted, _)))
}
