///|
const WEB_SHIM =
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
const HONO_ACCEPTANCE_SCENARIO =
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
  #|let honoAcceptanceResult = null;
  #|function readHonoAcceptanceResult() { return honoAcceptanceResult; }
  #|app.request("http://localhost/hello/Ada?lang=moon").then(async (response) => {
  #|  const headers = {};
  #|  response.headers.forEach((value, name) => { headers[name] = value; });
  #|  honoAcceptanceResult = {
  #|    status: response.status,
  #|    headers,
  #|    body: await response.text(),
  #|    order: middlewareOrder,
  #|  };
  #|}).catch((error) => {
  #|  honoAcceptanceResult = {
  #|    error: `${error.name}: ${error.message}`,
  #|    order: middlewareOrder,
  #|  };
  #|});

///|
test "stable facade runs default Hono core across targets" {
  let engine = TestHost::new()
  engine.eval(WEB_SHIM)
  engine.eval(HONO_4_12_31_BUNDLE)
  engine.eval(HONO_ACCEPTANCE_SCENARIO)
  inspect(engine.drain_microtasks(), content="false")
  json_inspect(engine.call_json("readHonoAcceptanceResult", []), content={
    "status": 200,
    "headers": { "content-type": "application/json" },
    "body": "{\"message\":\"Hello Ada\",\"lang\":\"moon\"}",
    "order": ["before", "handler", "after"],
  })
}

///|
const HONO_DIRECT_PROMISE_SCENARIO =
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
  #|globalThis.__honoApp = app;
  #|globalThis.__honoOrder = middlewareOrder;

///|
test "Hono async request inspected directly via Value::promise_state" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  ignore(realm.eval(WEB_SHIM))
  ignore(realm.eval(HONO_4_12_31_BUNDLE))
  ignore(realm.eval(HONO_DIRECT_PROMISE_SCENARIO))

  let response_promise = realm.eval(
    "globalThis.__honoApp.request('http://localhost/hello/Ada?lang=moon')",
  )
  assert_true(response_promise.promise_state() is Some(Pending))
  assert_true(agent.has_pending_jobs())

  ignore(agent.drain_jobs())
  guard response_promise.promise_state() is Some(Fulfilled(response)) else {
    fail("expected Hono app.request() Promise to be Fulfilled")
  }
  let status : Int32 = response.get_as("status")
  assert_eq(status, 200)

  let body_promise = response.call_method("text", [])
  guard body_promise.promise_state() is Some(Fulfilled(body)) else {
    fail("expected response.text() Promise to be Fulfilled")
  }
  assert_eq(body.as_string(), "{\"message\":\"Hello Ada\",\"lang\":\"moon\"}")
  json_inspect(realm["__honoOrder"].to_json(), content=[
    "before",
    "handler",
    "after",
  ])
}
