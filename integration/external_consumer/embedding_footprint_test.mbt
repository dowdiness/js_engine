// Cross-target embedding startup, script-loading, interop, and pinned Hono
// application benchmarks (Issue #1137).
//
// Lives in `integration/external_consumer` so that:
//   1. Benchmarks exercise strictly the public `dowdiness/js_engine` facade.
//   2. Pinned Hono 4.12.31 (`HONO_4_12_31_BUNDLE`) and `WEB_SHIM` are shared
//      directly with `hono_acceptance_test.mbt` without duplicating the bundle.
//   3. `moon test` skips `@bench.T` entries, keeping acceptance tests fast.

///|
fn expect_bench_int(name : String, got : Int32, want : Int32) -> Unit {
  guard got == want else {
    abort(
      "[\{name}] bench correctness check failed\n  expected: \{want}\n  got:      \{got}",
    )
  }
}

///|
fn expect_bench_json(name : String, got : Json, want : String) -> Unit {
  let actual = got.stringify()
  guard actual == want else {
    abort(
      "[\{name}] bench correctness check failed\n  expected: \{want}\n  got:      \{actual}",
    )
  }
}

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
) -> Unit raise @js_engine.EngineError {
  let (source, expected) = make_deterministic_script(target_bytes)
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let parsed = realm.parse_script(source)
  let got = realm.evaluate_script(parsed).as_int()
  expect_bench_int(name, got, expected)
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
) -> Unit raise @js_engine.EngineError {
  let (source, expected) = make_deterministic_script(target_bytes)
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let parsed = realm.parse_script(source)
  let got = realm.evaluate_script(parsed).as_int()
  expect_bench_int(name, got, expected)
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
) -> Unit raise @js_engine.EngineError {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let id = realm.eval("x => x")
  let payload = make_json_payload(item_count)
  let expected = payload.stringify()
  let got = id.call([payload]).to_json()
  expect_bench_json(name, got, expected)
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
const EMBEDDING_HONO_APP_SETUP =
  #|const { Hono } = globalThis.__HonoAcceptance;
  #|const app = new Hono();
  #|app.onError((error) => { throw error; });
  #|const middlewareOrder = [];
  #|app.use("*", async (c, next) => {
  #|  middlewareOrder.push("before");
  #|  await Promise.resolve();
  #|  await next();
  #|  middlewareOrder.push("after");
  #|});
  #|app.get("/hello/:name", (c) => {
  #|  middlewareOrder.push("handler");
  #|  return c.json({
  #|    message: `Hello ${c.req.param("name")}`,
  #|    lang: c.req.query("lang"),
  #|  });
  #|});
  #|globalThis.__honoHandle = function(url) {
  #|  middlewareOrder.length = 0;
  #|  return app.request(url);
  #|};

///|
fn setup_hono_agent() -> (@js_engine.Agent, @js_engine.Realm, @js_engine.Value) raise @js_engine.EngineError {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  ignore(realm.eval(WEB_SHIM))
  ignore(realm.eval(HONO_4_12_31_BUNDLE))
  ignore(realm.eval(EMBEDDING_HONO_APP_SETUP))
  let handle = realm["__honoHandle"]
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
  let check = @js_engine.Agent()
  guard check.state() == @js_engine.AgentState::Available else {
    abort("Agent() did not start in Available state")
  }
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
  expect_bench_int("embedding/startup/first_usable_result", check, 3)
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
  expect_bench_int("embedding/interop/call_retained_int", precheck, 42)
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
  expect_bench_int("embedding/interop/host_callback", precheck, 42)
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
  expect_bench_int("embedding/app/hono_cold_load", status, 200)
  guard body == "{\"message\":\"Hello Ada\",\"lang\":\"moon\"}" else {
    abort("hono_cold_load unexpected body: \{body}")
  }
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
  expect_bench_int("embedding/app/hono_request", status, 200)
  guard body == "{\"message\":\"Hello Ada\",\"lang\":\"moon\"}" else {
    abort("hono_request unexpected body: \{body}")
  }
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
