# js_engine

A pure [MoonBit](https://www.moonbitlang.com/), cross-target embedded JavaScript engine. Eligible code executes on a verified bytecode VM by default with automatic fallback to a tree-walking evaluator, and runs on MoonBit's `native`, `js`, `wasm`, and `wasm-gc` targets.

- Conformance on [test262](https://github.com/tc39/test262): each file is run in strict and non-strict modes and reported per mode. Do not sum the modes. Generate current numbers from CI artifacts with `make test262-report`; see [docs/TEST262.md](docs/TEST262.md).
- Cross-target embedding: the `Agent` / `Realm` embedding API is tested on `native`, `js`, `wasm`, and `wasm-gc`.
- Benchmark dashboard: https://dowdiness.github.io/js_engine/benchmarks/
- Interactive [JavaScript Playground](https://dowdiness.github.io/js_engine/playground/).

## Quick Start

### CLI

```sh
moon run cmd/main -- -e 'console.log(1 + 2)'
# 3
```

```sh
moon run cmd/main -- -e '
function fib(n) {
  if (n <= 1) { return n; }
  return fib(n - 1) + fib(n - 2);
}
console.log(fib(10));
'
# 55
```

Pass a script filename to run a file, and put script arguments after `--`:

```sh
moon run cmd/main -- path/to/script.js -- first --second
```

The CLI shell provides `load()`, `read()` / `readFile()`, `print()`, `console`,
`arguments`, `scriptArgs`, and monotonic `performance.now()`. `load()` evaluates
in the current realm and resolves nested relative paths from the loading file.
`read(path, "binary")` returns an `ArrayBuffer`.
File execution installs the argument globals even when no arguments are passed;
eval mode installs them only when arguments follow `--`.

More sample programs live in [`example/`](example/).

### As a Library

```mbt check
///|
test "README stateful rule engine" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  let source =
    #|let evaluations = 0;
    #|function allow(request) {
    #|  evaluations += 1;
    #|  return { allowed: request.role === "admin", evaluations };
    #|}
  ignore(realm.eval(source))
  let allow = realm["allow"]
  let admin = Json::object({ "role": Json::string("admin") })
  let member_request = Json::object({ "role": Json::string("member") })
  json_inspect(allow.call([admin]).to_json(), content={
    "allowed": true,
    "evaluations": 1,
  })
  json_inspect(allow.call([member_request]).to_json(), content={
    "allowed": false,
    "evaluations": 2,
  })
}
```

Each `Realm` owns isolated globals and intrinsics while sharing its parent `Agent`'s Job Queue, `HostHooks`, and `ExecutionPolicy`. Value marshalling (`IntoValue` / `FromValue` and `Value::to_json()`) copies plain data directly without consulting mutable `JSON`, getters, `toJSON`, or Proxy traps, and rejects values from other `Agent`s with `ForeignValue`. This API is intended for trusted application scripts, not as a security sandbox. See [`example/rule_engine/`](example/rule_engine/) for a runnable example.

For one-shot evaluation, create an `Agent` and `Realm` and call `realm.eval`:

```mbt check
///|
test "README quick eval" {
  let agent = @js_engine.Agent()
  let realm = agent.create_realm()
  assert_eq(realm.eval("1 + 2").as_int(), 3)
}
```

#### Optional Web APIs and Shell Host

A pure ECMA-262 `Realm` omits WHATWG host globals (`console`, `setTimeout` / `setInterval`, `queueMicrotask`) by default. Install them explicitly via `dowdiness/js_engine/web_apis`, or use `dowdiness/js_engine/shell` for CLI/harness-style script loading:

```moonbit nocheck
let agent = @js_engine.Agent()
let realm = agent.create_realm()
let (console, timers) = @web_apis.install_all(realm)
ignore(realm.eval("setTimeout(() => console.log('hi'), 0)"))
ignore(agent.drain_jobs())
timers.run_all()
// console.take_output() == ["hi"]
```

The public embedding surface spans three packages:

- **Root ECMA-262 facade (`dowdiness/js_engine`):** `Agent`, `Realm`, `Script`, `Module`, `Value` (`ValueKind`, `IntoValue`, `FromValue`), `CallContext`, `HostHooks`, `ModuleSource`, `RejectionOperation`, `ExecutionPolicy`, `InterruptionHandle`, `EngineError`, and `Diagnostic`.
- **Optional Web APIs (`dowdiness/js_engine/web_apis`):** `install_all`, `install_console` (`ConsoleMode`, `Console`, `ConsoleOutput`, `ConsoleOutputKind`), `install_timers` (`Timers`), and `install_queue_microtask`.
- **Shell host (`dowdiness/js_engine/shell`):** `Shell`, `ScriptSource`, and `ShellError`.

See the [embedding guide](docs/EMBEDDING.md) for ES module loading, `ExecutionPolicy` budgets, Job Queue checkpoints, `Diagnostic` fields, and four-target guarantees.

### Low-level runtime integration

For custom host objects with private host slots or direct interpreter wiring, use `@interpreter` and `@runtime`:

```moonbit nocheck
let interp = @interpreter.new_interpreter()
// Build query_selector with realm_state=Some(interp.realm_state) — see guide.
let document = @runtime.make_host_object(
  name="Document",
  proto=@runtime.get_obj_proto(realm_state=Some(interp.realm_state)),
  methods={ "querySelector": query_selector },
)
interp.global.def_builtin("document", document)
let prog = @parser.parse(code)
let result = interp.run(prog.stmts)
interp.drain_jobs()
```

See [docs/advanced-embedding.md](docs/advanced-embedding.md) for the full cookbook (`make_*_func`, `realm_state`, host slots, errors, and `globalThis`).

## Supported Language

Core ECMAScript (ES5 through ES2025 coverage): `let` / `const` / `var`, arrow functions, closures, classes (including private fields and static blocks), `for` / `while` / `for-in` / `for-of` / `for-await-of`, `try` / `catch` / `finally`, template literals, destructuring, spread / rest, ES Modules, Promises + microtasks, ES6 Proxy (13 traps) + Reflect API (13 methods), TypedArrays (9 types), `ArrayBuffer`, `DataView`, `RegExp` (including lookbehind and named groups), `JSON`, `Map` / `Set` / `WeakMap` / `WeakSet`, generators, async generators, and `Symbol`.

Optional host globals (`console`, `setTimeout` / `setInterval`, `queueMicrotask`) are provided by `dowdiness/js_engine/web_apis`. For the full per-edition breakdown and skipped features, see [docs/supported-features.md](docs/supported-features.md).

## Conformance

<!-- Refresh: make test262-report ARGS="--format=readme" -->

Test262 conformance by edition — CI run [49114418850](https://github.com/dowdiness/js_engine/actions/runs/49114418850), tip `37f7170`, 2026-12-13. P/E = passed ÷ executed (excludes skipped tests). Refresh: `make test262-report ARGS="--format=readme"`.

### strict

| Edition | Discovered | Skipped | Executed | Passed | Failed | Timeout/Err | Passed / Executed | Passed / Discovered |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Pre-ES2015 (baseline) | 13,281 | 0 | 13,279 | 13,106 | 173 | 2 | 98.7% | 98.7% |
| ES2015 | 10,300 | 161 | 10,137 | 10,047 | 90 | 2 | 99.1% | 97.5% |
| ES2016 | 100 | 0 | 100 | 100 | 0 | 0 | 100.0% | 100.0% |
| ES2017 | 736 | 344 | 392 | 392 | 0 | 0 | 100.0% | 53.3% |
| ES2018 | 4,725 | 727 | 3,998 | 3,829 | 169 | 0 | 95.8% | 81.0% |
| ES2019 | 128 | 0 | 128 | 109 | 19 | 0 | 85.2% | 85.2% |
| ES2020 | 1,784 | 1,537 | 247 | 244 | 3 | 0 | 98.8% | 13.7% |
| ES2021 | 468 | 128 | 340 | 332 | 8 | 0 | 97.6% | 70.9% |
| ES2022 | 5,065 | 34 | 5,031 | 2,830 | 2,201 | 0 | 56.3% | 55.9% |
| ES2023 | 254 | 33 | 221 | 218 | 3 | 0 | 98.6% | 85.8% |
| ES2024 | 1,072 | 866 | 206 | 196 | 10 | 0 | 95.1% | 18.3% |
| ES2025 | 1,148 | 779 | 369 | 296 | 73 | 0 | 80.2% | 25.8% |
| Annex B | 365 | 44 | 321 | 273 | 48 | 0 | 85.0% | 74.8% |
| Stage 3 | 5,531 | 5,519 | 12 | 6 | 6 | 0 | 50.0% | 0.1% |
| **Total** | **44,986** | **10,201** | **34,781** | **31,978** | **2,803** | **4** | **91.9%** | **71.1%** |

_Fully-skipped buckets (no tests executed) folded into Total: Unmapped (29)._

### non-strict

| Edition | Discovered | Skipped | Executed | Passed | Failed | Timeout/Err | Passed / Executed | Passed / Discovered |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Pre-ES2015 (baseline) | 13,917 | 0 | 13,915 | 13,667 | 248 | 2 | 98.2% | 98.2% |
| ES2015 | 10,788 | 160 | 10,626 | 10,521 | 105 | 2 | 99.0% | 97.5% |
| ES2016 | 100 | 0 | 100 | 100 | 0 | 0 | 100.0% | 100.0% |
| ES2017 | 775 | 344 | 431 | 431 | 0 | 0 | 100.0% | 55.6% |
| ES2018 | 4,781 | 735 | 4,046 | 3,877 | 169 | 0 | 95.8% | 81.1% |
| ES2019 | 127 | 0 | 127 | 108 | 19 | 0 | 85.0% | 85.0% |
| ES2020 | 1,984 | 1,604 | 380 | 377 | 3 | 0 | 99.2% | 19.0% |
| ES2021 | 444 | 128 | 316 | 308 | 8 | 0 | 97.5% | 69.4% |
| ES2022 | 5,361 | 296 | 5,065 | 2,856 | 2,209 | 0 | 56.4% | 53.3% |
| ES2023 | 277 | 56 | 221 | 218 | 3 | 0 | 98.6% | 78.7% |
| ES2024 | 1,077 | 870 | 207 | 196 | 11 | 0 | 94.7% | 18.2% |
| ES2025 | 1,180 | 813 | 367 | 294 | 73 | 0 | 80.1% | 24.9% |
| Annex B | 1,156 | 44 | 1,112 | 917 | 195 | 0 | 82.5% | 79.3% |
| Stage 3 | 5,696 | 5,593 | 103 | 10 | 93 | 0 | 9.7% | 0.2% |
| **Total** | **47,692** | **10,672** | **37,016** | **33,880** | **3,136** | **4** | **91.5%** | **71.0%** |

_Fully-skipped buckets (no tests executed) folded into Total: Unmapped (29)._

## Package Structure

```
./              Root ECMA-262 facade (`Agent`, `Realm`, `Value`, `HostHooks`, `Diagnostic`)
web_apis/       Optional WHATWG `console`, timers, and `queueMicrotask` installers
shell/          CLI and test-harness `Shell` host
token/          Token types and source locations
errors/         JavaScript error variants and formatting helpers
lexer/          Tokenizer
ast/            AST node definitions
parser/         Recursive descent parser with Pratt precedence
static_semantics/  Early-error and declaration-fact analysis
compiler/       Verified bytecode VM, compiler, and candidate routing
interpreter/    Wiring layer for runtime + standard library
interpreter/runtime/  Tree-walking evaluator, value model, host state
interpreter/stdlib/   JavaScript built-ins
cmd/main/       CLI entry point
cmd/test262_runner/  Native test262 runner
cmd/report_test262/  CI artifact report generator
benchmarks/     Benchmark workloads and runner
example/rule_engine/  Canonical stateful `Agent`/`Realm` rule-engine embedding
```

## Development

```sh
moon check        # Type check
moon test         # Run unit tests
moon fmt          # Format code
moon info         # Update .mbti interface files
moon build        # Build
```

Run the test262 conformance suite with `make test262`. See [docs/TEST262.md](docs/TEST262.md) for prerequisites, filtering, and options.

## Documentation

- [docs/README.md](docs/README.md) — documentation index
- [docs/EMBEDDING.md](docs/EMBEDDING.md) — embedding guide for `Agent`, `Realm`, `Value`, `HostHooks`, and `web_apis`
- [docs/advanced-embedding.md](docs/advanced-embedding.md) — low-level `@interpreter` and `@runtime` host-object cookbook
- [docs/development.md](docs/development.md) — maintainer workflow, benchmarks, and generated files
- [docs/ROADMAP.md](docs/ROADMAP.md) — current conformance status and active priorities
- [docs/supported-features.md](docs/supported-features.md) — per-edition conformance and current Test262 skip list
- [docs/GLOSSARY.md](docs/GLOSSARY.md) — terminology used in the code and docs
- [AGENTS.md](AGENTS.md) — MoonBit coding conventions (also used by AI agents)

## License

Apache-2.0
