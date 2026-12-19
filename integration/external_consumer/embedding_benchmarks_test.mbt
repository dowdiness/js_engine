// Cross-target embedding benchmarks (Issue #1137).
//
// All 19 embedding benchmark rows live here in `integration/external_consumer`:
//   - Indices 0..2 (`make embedding-baseline`): one-shot vs. persistent rule
//     usage baselines (measure different usage envelopes; do not divide one by
//     the other to claim a speedup).
//   - Indices 2..19: startup, deterministic script loading (parse vs. eval),
//     interop, and pinned Hono 4.12.31 application workloads.
//
// Hosting in `integration/external_consumer` enforces strictly public
// `dowdiness/js_engine` facade usage, shares `HONO_4_12_31_BUNDLE`, `WEB_SHIM`,
// and `HONO_DIRECT_PROMISE_SCENARIO` directly with `hono_acceptance_test.mbt`,
// and leaves `moon test` unaffected (`@bench.T` entries run only under
// `moon bench`).

// ============================================================================
// Usage baselines (indices 0..2; run individually with `make embedding-baseline`)
// ============================================================================

///|
const EMBEDDING_RULE_SOURCE =
  #|let evaluationCount = 0;
  #|function allow(request) {
  #|  evaluationCount += 1;
  #|  const allowed = request.role === "admin" || request.action === "read";
  #|  return { allowed, evaluationCount };
  #|}

///|
const EMBEDDING_ONE_SHOT_SOURCE =
  #|let evaluationCount = 0;
  #|function allow(request) {
  #|  evaluationCount += 1;
  #|  const allowed = request.role === "admin" || request.action === "read";
  #|  return { allowed, evaluationCount };
  #|}
  #|allow({ role: "member", action: "read" }).evaluationCount;

///|
fn run_one_shot(source : String) -> String raise @js_engine.EngineError {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let (_, timers) = @web_apis.install_all(realm)
  let result = realm.eval(source)
  ignore(agent.drain_jobs())
  timers.run_all()
  result.to_string()
}

///|
fn embedding_rule_request() -> Json {
  Json::object({
    "role": Json::string("member"),
    "action": Json::string("read"),
  })
}

///|
fn load_embedding_rule_realm() -> @js_engine.Realm raise @js_engine.EngineError {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  ignore(realm.eval(EMBEDDING_RULE_SOURCE))
  realm
}

///|
/// One-shot trusted-rule execution baseline.
///
/// Includes fresh runtime construction, builtin + Web API setup, parse,
/// evaluation, and display-string conversion. Excludes MoonBit process startup.
test "embedding/one_shot/run_rule" (b : @bench.T) {
  assert_eq(run_one_shot(EMBEDDING_ONE_SHOT_SOURCE), "1")
  b.bench(
    fn() {
      let result = run_one_shot(EMBEDDING_ONE_SHOT_SOURCE) catch {
        err => abort("[embedding/one_shot/run_rule] \{err}")
      }
      b.keep(result)
    },
    count=10,
  )
}

///|
/// Repeated persistent Engine call baseline.
///
/// Engine construction and rule-source evaluation happen before timing. Each
/// measured operation converts one fixed MoonBit Json request into JavaScript,
/// calls the synchronous rule, mutates Engine-owned state, and converts the
/// plain-object result back to Json.
test "embedding/persistent/call_json_rule" (b : @bench.T) {
  let precheck = load_embedding_rule_realm()
  let request = embedding_rule_request()
  let first = precheck["allow"].call([request]).to_json()
  assert_eq(first.stringify(), "{\"allowed\":true,\"evaluationCount\":1}")
  let realm = load_embedding_rule_realm()
  let allow = realm["allow"]
  b.bench(
    fn() {
      let result = allow.call([request]).to_json() catch {
        err => abort("[embedding/persistent/call_json_rule] \{err}")
      }
      b.keep(result)
    },
    count=10,
  )
}

// ============================================================================
// Workload generators & helpers
// ============================================================================

///|
/// Build a deterministic ASCII JavaScript IIFE whose exact UTF-8 byte length is
/// `target_bytes`. Each chunk invokes a small arrow closure that allocates an
/// object and contributes 1 to the checksum, keeping repeated `evaluate_script`
/// calls free of top-level lexical binding collisions.
fn make_deterministic_script(target_bytes : Int32) -> (String, Int32) {
  let prefix = "(() => {\nlet acc = 0;\n"
  let suffix = "return acc;\n})();\n"
  let buf = StringBuilder(capacity=target_bytes)
  buf.write_string(prefix)
  let mut count = 0
  let mut used = prefix.length() + suffix.length()
  while true {
    let chunk = "acc += ((x) => { const cfg = { id: \{count}, tag: \"mod-\{count}\", flag: true }; const v = (x + cfg.id) - cfg.id + (cfg.flag ? 1 : 0); return v; })(0);\n"
    if used + chunk.length() + 4 > target_bytes {
      break
    }
    buf.write_string(chunk)
    used = used + chunk.length()
    count = count + 1
  }
  let pad = target_bytes - used
  if pad >= 3 {
    buf.write_string("//")
    for _ in 0..<(pad - 3) {
      buf.write_char('x')
    }
    buf.write_char('\n')
  } else {
    for _ in 0..<pad {
      buf.write_char(' ')
    }
  }
  buf.write_string(suffix)
  let source = buf.to_string()
  guard source.length() == target_bytes else {
    abort(
      "make_deterministic_script size mismatch: expected \{target_bytes}, got \{source.length()}",
    )
  }
  (source, count)
}

///|
/// Build a deterministic plain JSON object payload with `item_count` entries.
fn make_json_payload(item_count : Int32) -> Json {
  let items : Array[Json] = []
  for i in 0..<item_count {
    items.push(
      Json::object({
        "id": Json::number(i.to_double()),
        "role": Json::string(if i % 2 == 0 { "member" } else { "admin" }),
        "action": Json::string("read"),
        "active": Json::boolean(i % 3 != 0),
        "tag": Json::string("item-\{i}-payload-v1"),
      }),
    )
  }
  Json::object({
    "version": Json::number(1.0),
    "count": Json::number(item_count.to_double()),
    "items": Json::array(items),
  })
}

///|
fn bench_parse_script(
  b : @bench.T,
  name : String,
  target_bytes : Int32,
  count : UInt32,
) -> Unit raise {
  let (source, expected) = make_deterministic_script(target_bytes)
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let parsed = realm.parse_script(source)
  assert_eq(realm.evaluate_script(parsed).as_int(), expected)
  b.bench(
    fn() {
      let s = realm.parse_script(source) catch {
        err => abort("[\{name}] \{err}")
      }
      b.keep(s)
    },
    count~,
  )
}

///|
fn bench_eval_script(
  b : @bench.T,
  name : String,
  target_bytes : Int32,
  count : UInt32,
) -> Unit raise {
  let (source, expected) = make_deterministic_script(target_bytes)
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let parsed = realm.parse_script(source)
  assert_eq(realm.evaluate_script(parsed).as_int(), expected)
  b.bench(
    fn() {
      let v = realm.evaluate_script(parsed) catch {
        err => abort("[\{name}] \{err}")
      }
      b.keep(v)
    },
    count~,
  )
}

///|
fn bench_json_roundtrip(
  b : @bench.T,
  name : String,
  item_count : Int32,
) -> Unit raise {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let id = realm.eval("x => x")
  let payload = make_json_payload(item_count)
  assert_eq(id.call([payload]).to_json().stringify(), payload.stringify())
  b.bench(
    fn() {
      let out = id.call([payload]).to_json() catch {
        err => abort("[\{name}] \{err}")
      }
      b.keep(out)
    },
    count=10,
  )
}

///|
fn setup_hono_agent() -> (@js_engine.Agent, @js_engine.Realm, @js_engine.Value) raise @js_engine.EngineError {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  ignore(realm.eval(WEB_SHIM))
  ignore(realm.eval(HONO_4_12_31_BUNDLE))
  ignore(realm.eval(HONO_DIRECT_PROMISE_SCENARIO))
  let handle = realm.eval(
    "(url) => { globalThis.__honoOrder.length = 0; return globalThis.__honoApp.request(url); }",
  )
  (agent, realm, handle)
}

///|
fn run_hono_request(
  agent : @js_engine.Agent,
  handle : @js_engine.Value,
) -> (Int32, String) raise @js_engine.EngineError {
  let response_promise = handle.call(["http://localhost/hello/Ada?lang=moon"])
  ignore(agent.drain_jobs())
  guard response_promise.promise_state() is Some(Fulfilled(response)) else {
    abort("Hono request Promise did not fulfill")
  }
  let status : Int32 = response.get_as("status")
  let body_promise = response.call_method("text", [])
  guard body_promise.promise_state() is Some(Fulfilled(body)) else {
    abort("Hono response.text() Promise did not fulfill")
  }
  (status, body.as_string())
}

// ============================================================================
// Startup (excludes MoonBit process startup)
// ============================================================================

///|
test "embedding/startup/agent_new" (b : @bench.T) {
  assert_eq(@js_engine.Agent().state(), @js_engine.AgentState::Available)
  b.bench(
    fn() {
      let agent = @js_engine.Agent()
      b.keep(agent)
    },
    count=10,
  )
}

///|
test "embedding/startup/first_realm" (b : @bench.T) {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  ignore(realm.global_this())
  b.bench(
    fn() {
      let a = @js_engine.Agent()
      let r = a.create_realm() catch {
        err => abort("[embedding/startup/first_realm] \{err}")
      }
      b.keep(r)
    },
    count=10,
  )
}

///|
test "embedding/startup/additional_realm" (b : @bench.T) {
  let agent = @js_engine.Agent()
  ignore(agent.create_realm())
  b.bench(
    fn() {
      let r = agent.create_realm() catch {
        err => abort("[embedding/startup/additional_realm] \{err}")
      }
      b.keep(r)
    },
    count=10,
  )
}

///|
test "embedding/startup/first_usable_result" (b : @bench.T) {
  let check = {
    let a = @js_engine.Agent()
    let r = a.create_realm()
    r.eval("1 + 2").as_int()
  }
  assert_eq(check, 3)
  b.bench(
    fn() {
      let result = try {
        let a = @js_engine.Agent()
        let r = a.create_realm()
        r.eval("1 + 2").as_int()
      } catch {
        err => abort("[embedding/startup/first_usable_result] \{err}")
      }
      b.keep(result)
    },
    count=10,
  )
}

// ============================================================================
// Script loading (deterministic 1 KB, 100 KB, 1 MB; parse vs eval)
// ============================================================================

///|
test "embedding/load/parse_1kb" (b : @bench.T) {
  bench_parse_script(b, "embedding/load/parse_1kb", 1024, 10)
}

///|
test "embedding/load/eval_1kb" (b : @bench.T) {
  bench_eval_script(b, "embedding/load/eval_1kb", 1024, 10)
}

///|
test "embedding/load/parse_100kb" (b : @bench.T) {
  bench_parse_script(b, "embedding/load/parse_100kb", 102400, 10)
}

///|
test "embedding/load/eval_100kb" (b : @bench.T) {
  bench_eval_script(b, "embedding/load/eval_100kb", 102400, 10)
}

///|
test "embedding/load/parse_1mb" (b : @bench.T) {
  bench_parse_script(b, "embedding/load/parse_1mb", 1048576, 5)
}

///|
test "embedding/load/eval_1mb" (b : @bench.T) {
  bench_eval_script(b, "embedding/load/eval_1mb", 1048576, 5)
}

// ============================================================================
// Interop (retained call, MoonBit host callback, JSON round-trips)
// ============================================================================

///|
test "embedding/interop/call_retained_int" (b : @bench.T) {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let add = realm.eval("(a, b) => a + b")
  let precheck : Int32 = add.call_as([20, 22])
  assert_eq(precheck, 42)
  b.bench(
    fn() {
      let n : Int32 = add.call_as([20, 22]) catch {
        err => abort("[embedding/interop/call_retained_int] \{err}")
      }
      b.keep(n)
    },
    count=10,
  )
}

///|
test "embedding/interop/host_callback" (b : @bench.T) {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  realm.define_function("hostAdd", fn(ctx, args) raise {
    let a = args[0].as_int()
    let b = args[1].as_int()
    @js_engine.IntoValue::into_value(a + b, ctx.realm())
  })
  let invoke = realm.eval("() => hostAdd(20, 22)")
  let precheck : Int32 = invoke.call_as([])
  assert_eq(precheck, 42)
  b.bench(
    fn() {
      let n : Int32 = invoke.call_as([]) catch {
        err => abort("[embedding/interop/host_callback] \{err}")
      }
      b.keep(n)
    },
    count=10,
  )
}

///|
test "embedding/interop/json_roundtrip_small" (b : @bench.T) {
  bench_json_roundtrip(b, "embedding/interop/json_roundtrip_small", 1)
}

///|
test "embedding/interop/json_roundtrip_medium" (b : @bench.T) {
  bench_json_roundtrip(b, "embedding/interop/json_roundtrip_medium", 40)
}

///|
test "embedding/interop/json_roundtrip_large" (b : @bench.T) {
  bench_json_roundtrip(b, "embedding/interop/json_roundtrip_large", 640)
}

// ============================================================================
// Application: pinned Hono 4.12.31 (cold load vs steady-state request)
// ============================================================================

///|
test "embedding/app/hono_cold_load" (b : @bench.T) {
  let (agent, _, handle) = setup_hono_agent()
  let (status, body) = run_hono_request(agent, handle)
  assert_eq(status, 200)
  assert_eq(body, "{\"message\":\"Hello Ada\",\"lang\":\"moon\"}")
  b.bench(
    fn() {
      let (_, _, h) = setup_hono_agent() catch {
        err => abort("[embedding/app/hono_cold_load] \{err}")
      }
      b.keep(h)
    },
    count=5,
  )
}

///|
test "embedding/app/hono_request" (b : @bench.T) {
  let (agent, _, handle) = setup_hono_agent()
  let (status, body) = run_hono_request(agent, handle)
  assert_eq(status, 200)
  assert_eq(body, "{\"message\":\"Hello Ada\",\"lang\":\"moon\"}")
  b.bench(
    fn() {
      let res = run_hono_request(agent, handle) catch {
        err => abort("[embedding/app/hono_request] \{err}")
      }
      b.keep(res)
    },
    count=10,
  )
}
