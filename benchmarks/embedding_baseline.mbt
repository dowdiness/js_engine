// Stable embedding usage baselines and cross-target footprint workloads.
//
// Run with:
//   make embedding-baseline       # JS release quick run
//   make embedding-benchmark      # Full 4-target timing + artifact + memory report
//
// These rows measure different usage envelopes. Do not divide one result by
// another to claim a speedup:
//
// - one_shot includes Engine construction, builtin setup, parsing, evaluation,
//   and display-string conversion through @lib.run.
// - persistent starts after Engine construction and rule-source evaluation,
//   and measures one synchronous call plus strict JSON conversion in each
//   direction.
// - startup, load, interop, and app rows isolate initialization, parse vs eval,
//   call/callback/JSON conversion overhead, and pinned Hono 4.12.31 execution.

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
fn embedding_request() -> Json {
  Json::object({
    "role": Json::string("member"),
    "action": Json::string("read"),
  })
}

///|
fn load_embedding_realm() -> @lib.Realm raise @lib.EngineError {
  let agent = @lib.Agent()
  let realm = agent.create_realm()
  ignore(realm.eval(EMBEDDING_RULE_SOURCE))
  realm
}

///|
fn expect_embedding_json(name : String, got : Json, want : String) -> Unit {
  let actual = got.stringify()
  guard actual == want else {
    abort(
      "[\{name}] bench correctness check failed\n  expected: \{want}\n  got:      \{actual}",
    )
  }
}

///|
fn expect_embedding_int(name : String, got : Int32, want : Int32) -> Unit {
  guard got == want else {
    abort(
      "[\{name}] bench correctness check failed\n  expected: \{want}\n  got:      \{got}",
    )
  }
}

///|
/// Build a deterministic ASCII JavaScript IIFE whose exact UTF-8 byte length is
/// `target_bytes`. Each unit declares a helper function and contributes 1 to
/// the final checksum so both parsing and evaluation perform non-trivial work
/// and repeated `Realm::evaluate_script` calls stay free of top-level binding
/// collisions.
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
const EMBEDDING_HONO_WEB_SHIM =
  #|globalThis.Headers = class Headers {
  #|  #values = new Map();
  #|  constructor(init) {
  #|    if (init instanceof Headers) {
  #|      init.forEach((value, name) => this.set(name, value));
  #|    } else if (Array.isArray(init)) {
  #|      for (const [name, value] of init) this.append(name, value);
  #|    } else if (init != null) {
  #|      for (const [name, value] of Object.entries(init)) this.set(name, value);
  #|    }
  #|  }
  #|  #name(name) { return String(name).toLowerCase(); }
  #|  append(name, value) {
  #|    const key = this.#name(name);
  #|    const text = String(value);
  #|    this.#values.set(key, this.#values.has(key) ? `${this.#values.get(key)}, ${text}` : text);
  #|  }
  #|  delete(name) { this.#values.delete(this.#name(name)); }
  #|  get(name) { return this.#values.get(this.#name(name)) ?? null; }
  #|  has(name) { return this.#values.has(this.#name(name)); }
  #|  set(name, value) { this.#values.set(this.#name(name), String(value)); }
  #|  entries() { return this.#values.entries(); }
  #|  forEach(callback, thisArg) {
  #|    this.#values.forEach((value, name) => callback.call(thisArg, value, name, this));
  #|  }
  #|  [Symbol.iterator]() { return this.entries(); }
  #|};
  #|globalThis.Request = class Request {
  #|  constructor(input, init = {}) {
  #|    const source = input instanceof Request ? input : null;
  #|    this.url = source ? source.url : String(input);
  #|    this.method = String(init.method ?? source?.method ?? "GET").toUpperCase();
  #|    this.headers = new Headers(init.headers ?? source?.headers);
  #|    this.body = init.body !== undefined ? init.body : source?.body ?? null;
  #|  }
  #|};
  #|globalThis.Response = class Response {
  #|  constructor(body = null, init = {}) {
  #|    this.body = body;
  #|    this.status = init.status ?? 200;
  #|    this.headers = new Headers(init.headers);
  #|  }
  #|  text() { return Promise.resolve(this.body == null ? "" : String(this.body)); }
  #|};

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
fn setup_hono_agent() -> (@lib.Agent, @lib.Realm, @lib.Value) raise @lib.EngineError {
  let agent = @lib.Agent()
  let realm = agent.create_realm()
  ignore(realm.eval(EMBEDDING_HONO_WEB_SHIM))
  ignore(realm.eval(HONO_4_12_31_BUNDLE))
  ignore(realm.eval(EMBEDDING_HONO_APP_SETUP))
  let handle = realm["__honoHandle"]
  (agent, realm, handle)
}

///|
fn run_hono_request(
  agent : @lib.Agent,
  handle : @lib.Value,
) -> (Int32, String) raise @lib.EngineError {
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
// 1. Existing stable usage baselines (preserved)
// ============================================================================

///|
/// One-shot trusted-rule execution baseline.
///
/// Includes fresh runtime construction, builtin setup, parse, evaluation, and
/// display-string conversion. Excludes MoonBit process startup.
test "embedding/one_shot/run_rule" (b : @bench.T) {
  let (_, got) = bench_run(EMBEDDING_ONE_SHOT_SOURCE) catch {
    _ => abort("one-shot embedding precheck raised")
  }
  guard got == "1" else {
    abort(
      "[embedding/one_shot/run_rule] bench correctness check failed\n  expected: 1\n  got:      \{got}",
    )
  }
  b.bench(
    fn() {
      let (_, result) = bench_run(EMBEDDING_ONE_SHOT_SOURCE) catch {
        _ => abort("one-shot embedding baseline raised")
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
  let precheck = load_embedding_realm() catch {
    _ => abort("persistent embedding setup precheck raised")
  }
  let request = embedding_request()
  let first = precheck["allow"].call([request]).to_json() catch {
      _ => abort("persistent embedding precheck call raised")
    }
  expect_embedding_json(
    "embedding/persistent/call_json_rule", first, "{\"allowed\":true,\"evaluationCount\":1}",
  )
  let realm = load_embedding_realm() catch {
    _ => abort("persistent embedding measured setup raised")
  }
  let allow = realm["allow"] catch {
      _ => abort("persistent embedding lookup raised")
    }
  b.bench(
    fn() {
      let result = allow.call([request]).to_json() catch {
          _ => abort("persistent embedding baseline raised")
        }
      b.keep(result)
    },
    count=10,
  )
}

// ============================================================================
// 2. Startup (excludes MoonBit process startup)
// ============================================================================

///|
test "embedding/startup/agent_new" (b : @bench.T) {
  let check = @lib.Agent()
  guard check.state() == @lib.AgentState::Available else {
    abort("Agent() did not start in Available state")
  }
  b.bench(
    fn() {
      let agent = @lib.Agent()
      b.keep(agent)
    },
    count=10,
  )
}

///|
test "embedding/startup/first_realm" (b : @bench.T) {
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch {
    _ => abort("first_realm precheck raised")
  }
  ignore(realm.global_this())
  b.bench(
    fn() {
      let a = @lib.Agent()
      let r = a.create_realm() catch { _ => abort("first_realm raised") }
      b.keep(r)
    },
    count=10,
  )
}

///|
test "embedding/startup/additional_realm" (b : @bench.T) {
  let agent = @lib.Agent()
  ignore(
    agent.create_realm() catch {
      _ => abort("additional_realm warm realm raised")
    },
  )
  b.bench(
    fn() {
      let r = agent.create_realm() catch {
        _ => abort("additional_realm raised")
      }
      b.keep(r)
    },
    count=10,
  )
}

///|
test "embedding/startup/first_usable_result" (b : @bench.T) {
  let check = try {
    let a = @lib.Agent()
    let r = a.create_realm()
    r.eval("1 + 2").as_int()
  } catch {
    _ => abort("first_usable_result precheck raised")
  }
  expect_embedding_int("embedding/startup/first_usable_result", check, 3)
  b.bench(
    fn() {
      let result = try {
        let a = @lib.Agent()
        let r = a.create_realm()
        r.eval("1 + 2").as_int()
      } catch {
        _ => abort("first_usable_result raised")
      }
      b.keep(result)
    },
    count=10,
  )
}

// ============================================================================
// 3. Script loading (deterministic 1 KB, 100 KB, 1 MB; parse vs eval)
// ============================================================================

///|
test "embedding/load/parse_1kb" (b : @bench.T) {
  let (source, expected) = make_deterministic_script(1024)
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch { _ => abort("parse_1kb setup") }
  let parsed = realm.parse_script(source) catch {
    _ => abort("parse_1kb precheck parse")
  }
  let got = realm.evaluate_script(parsed).as_int() catch {
      _ => abort("parse_1kb precheck eval")
    }
  expect_embedding_int("embedding/load/parse_1kb", got, expected)
  b.bench(
    fn() {
      let s = realm.parse_script(source) catch { _ => abort("parse_1kb") }
      b.keep(s)
    },
    count=10,
  )
}

///|
test "embedding/load/eval_1kb" (b : @bench.T) {
  let (source, expected) = make_deterministic_script(1024)
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch { _ => abort("eval_1kb setup") }
  let parsed = realm.parse_script(source) catch { _ => abort("eval_1kb parse") }
  let got = realm.evaluate_script(parsed).as_int() catch {
      _ => abort("eval_1kb precheck")
    }
  expect_embedding_int("embedding/load/eval_1kb", got, expected)
  b.bench(
    fn() {
      let n = realm.evaluate_script(parsed).as_int() catch {
          _ => abort("eval_1kb")
        }
      b.keep(n)
    },
    count=10,
  )
}

///|
test "embedding/load/parse_100kb" (b : @bench.T) {
  let (source, expected) = make_deterministic_script(102400)
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch { _ => abort("parse_100kb setup") }
  let parsed = realm.parse_script(source) catch {
    _ => abort("parse_100kb precheck parse")
  }
  let got = realm.evaluate_script(parsed).as_int() catch {
      _ => abort("parse_100kb precheck eval")
    }
  expect_embedding_int("embedding/load/parse_100kb", got, expected)
  b.bench(
    fn() {
      let s = realm.parse_script(source) catch { _ => abort("parse_100kb") }
      b.keep(s)
    },
    count=10,
  )
}

///|
test "embedding/load/eval_100kb" (b : @bench.T) {
  let (source, expected) = make_deterministic_script(102400)
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch { _ => abort("eval_100kb setup") }
  let parsed = realm.parse_script(source) catch {
    _ => abort("eval_100kb parse")
  }
  let got = realm.evaluate_script(parsed).as_int() catch {
      _ => abort("eval_100kb precheck")
    }
  expect_embedding_int("embedding/load/eval_100kb", got, expected)
  b.bench(
    fn() {
      let n = realm.evaluate_script(parsed).as_int() catch {
          _ => abort("eval_100kb")
        }
      b.keep(n)
    },
    count=10,
  )
}

///|
test "embedding/load/parse_1mb" (b : @bench.T) {
  let (source, expected) = make_deterministic_script(1048576)
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch { _ => abort("parse_1mb setup") }
  let parsed = realm.parse_script(source) catch {
    _ => abort("parse_1mb precheck parse")
  }
  let got = realm.evaluate_script(parsed).as_int() catch {
      _ => abort("parse_1mb precheck eval")
    }
  expect_embedding_int("embedding/load/parse_1mb", got, expected)
  b.bench(
    fn() {
      let s = realm.parse_script(source) catch { _ => abort("parse_1mb") }
      b.keep(s)
    },
    count=5,
  )
}

///|
test "embedding/load/eval_1mb" (b : @bench.T) {
  let (source, expected) = make_deterministic_script(1048576)
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch { _ => abort("eval_1mb setup") }
  let parsed = realm.parse_script(source) catch { _ => abort("eval_1mb parse") }
  let got = realm.evaluate_script(parsed).as_int() catch {
      _ => abort("eval_1mb precheck")
    }
  expect_embedding_int("embedding/load/eval_1mb", got, expected)
  b.bench(
    fn() {
      let n = realm.evaluate_script(parsed).as_int() catch {
          _ => abort("eval_1mb")
        }
      b.keep(n)
    },
    count=5,
  )
}

// ============================================================================
// 4. Interop (retained call, MoonBit host callback, JSON round-trips)
// ============================================================================

///|
test "embedding/interop/call_retained_int" (b : @bench.T) {
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch {
    _ => abort("call_retained_int setup")
  }
  let add = realm.eval("(a, b) => a + b") catch {
    _ => abort("call_retained_int eval")
  }
  let precheck : Int32 = add.call_as([20, 22]) catch {
    _ => abort("call_retained_int precheck")
  }
  expect_embedding_int("embedding/interop/call_retained_int", precheck, 42)
  b.bench(
    fn() {
      let n : Int32 = add.call_as([20, 22]) catch {
        _ => abort("call_retained_int")
      }
      b.keep(n)
    },
    count=10,
  )
}

///|
test "embedding/interop/host_callback" (b : @bench.T) {
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch { _ => abort("host_callback setup") }
  realm.define_function("hostAdd", fn(ctx, args) raise {
    let a = args[0].as_int()
    let b = args[1].as_int()
    @lib.IntoValue::into_value(a + b, ctx.realm())
  }) catch {
    _ => abort("host_callback define_function")
  }
  let invoke = realm.eval("() => hostAdd(20, 22)") catch {
    _ => abort("host_callback eval")
  }
  let precheck : Int32 = invoke.call_as([]) catch {
    _ => abort("host_callback precheck")
  }
  expect_embedding_int("embedding/interop/host_callback", precheck, 42)
  b.bench(
    fn() {
      let n : Int32 = invoke.call_as([]) catch { _ => abort("host_callback") }
      b.keep(n)
    },
    count=10,
  )
}

///|
test "embedding/interop/json_roundtrip_small" (b : @bench.T) {
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch {
    _ => abort("json_roundtrip_small setup")
  }
  let id = realm.eval("x => x") catch { _ => abort("json_roundtrip_small id") }
  let payload = make_json_payload(1)
  let expected = payload.stringify()
  let got = id.call([payload]).to_json() catch {
      _ => abort("json_roundtrip_small precheck")
    }
  expect_embedding_json("embedding/interop/json_roundtrip_small", got, expected)
  b.bench(
    fn() {
      let out = id.call([payload]).to_json() catch {
          _ => abort("json_roundtrip_small")
        }
      b.keep(out)
    },
    count=10,
  )
}

///|
test "embedding/interop/json_roundtrip_medium" (b : @bench.T) {
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch {
    _ => abort("json_roundtrip_medium setup")
  }
  let id = realm.eval("x => x") catch { _ => abort("json_roundtrip_medium id") }
  let payload = make_json_payload(40)
  let expected = payload.stringify()
  let got = id.call([payload]).to_json() catch {
      _ => abort("json_roundtrip_medium precheck")
    }
  expect_embedding_json(
    "embedding/interop/json_roundtrip_medium", got, expected,
  )
  b.bench(
    fn() {
      let out = id.call([payload]).to_json() catch {
          _ => abort("json_roundtrip_medium")
        }
      b.keep(out)
    },
    count=10,
  )
}

///|
test "embedding/interop/json_roundtrip_large" (b : @bench.T) {
  let agent = @lib.Agent()
  let realm = agent.create_realm() catch {
    _ => abort("json_roundtrip_large setup")
  }
  let id = realm.eval("x => x") catch { _ => abort("json_roundtrip_large id") }
  let payload = make_json_payload(640)
  let expected = payload.stringify()
  let got = id.call([payload]).to_json() catch {
      _ => abort("json_roundtrip_large precheck")
    }
  expect_embedding_json("embedding/interop/json_roundtrip_large", got, expected)
  b.bench(
    fn() {
      let out = id.call([payload]).to_json() catch {
          _ => abort("json_roundtrip_large")
        }
      b.keep(out)
    },
    count=10,
  )
}

// ============================================================================
// 5. Application: pinned Hono 4.12.31 (cold load vs steady-state request)
// ============================================================================

///|
test "embedding/app/hono_cold_load" (b : @bench.T) {
  let (agent, _, handle) = setup_hono_agent() catch {
    _ => abort("hono_cold_load precheck setup")
  }
  let (status, body) = run_hono_request(agent, handle) catch {
    _ => abort("hono_cold_load precheck request")
  }
  expect_embedding_int("embedding/app/hono_cold_load", status, 200)
  guard body == "{\"message\":\"Hello Ada\",\"lang\":\"moon\"}" else {
    abort("hono_cold_load unexpected body: \{body}")
  }
  b.bench(
    fn() {
      let (_, _, h) = setup_hono_agent() catch { _ => abort("hono_cold_load") }
      b.keep(h)
    },
    count=5,
  )
}

///|
test "embedding/app/hono_request" (b : @bench.T) {
  let (agent, _, handle) = setup_hono_agent() catch {
    _ => abort("hono_request setup")
  }
  let (status, body) = run_hono_request(agent, handle) catch {
    _ => abort("hono_request precheck")
  }
  expect_embedding_int("embedding/app/hono_request", status, 200)
  guard body == "{\"message\":\"Hello Ada\",\"lang\":\"moon\"}" else {
    abort("hono_request unexpected body: \{body}")
  }
  b.bench(
    fn() {
      let res = run_hono_request(agent, handle) catch {
        _ => abort("hono_request")
      }
      b.keep(res)
    },
    count=10,
  )
}
