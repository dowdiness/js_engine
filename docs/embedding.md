# Embedding Guide

This guide covers embedding trusted JavaScript in a MoonBit application using
the root `dowdiness/js_engine` package and its companion packages
(`dowdiness/js_engine/web_apis` and `dowdiness/js_engine/shell`). It does not
require `Interpreter`, internal runtime `Value` types, parser, AST, or realm
internals.

Trusted scripts receive the JavaScript runtime and built-ins configured by
`js_engine`. This API is **not a security sandbox**: it does not provide
process or address-space isolation or capability filtering. `ExecutionPolicy`
budgets and `InterruptionHandle` provide cooperative execution limits rather
than security isolation.

## Installation

Add `dowdiness/js_engine` to your project:

```sh
moon add dowdiness/js_engine
```

Import the root package (and optionally `web_apis` or `shell`) in `moon.pkg`:

```
import {
  "dowdiness/js_engine",
  "dowdiness/js_engine/web_apis", // optional: console, timers, queueMicrotask
}
```

## Quick start (`Agent` and `Realm`)

Create an `Agent` (which owns a shared Job Queue, optional `HostHooks`, and
default `ExecutionPolicy`), then create one or more `Realm`s from it. Each
`Realm` has isolated globals and intrinsics while sharing the parent `Agent`'s
Job Queue and hooks.

### One-shot evaluation

```moonbit
let agent = @js_engine.Agent()
let realm = agent.create_realm()
let sum : Int32 = realm.eval_as("1 + 2")
// sum == 3
```

`Realm::eval` returns an opaque `Value`; `Realm::eval_as` decodes the result
through `FromValue`.

### Persistent state and callable functions

```moonbit
let agent = @js_engine.Agent()
let realm = agent.create_realm()
ignore(
  realm.eval(
    #|let evaluations = 0;
    #|function allow(request) {
    #|  evaluations += 1;
    #|  return { allowed: request.role === "admin", evaluations };
    #|}
  ),
)
let allow = realm["allow"]
let request = Json::object({ "role": Json::string("admin") })
let decision = allow.call([request]).to_json()
```

Repeated `eval` and `Value::call` / `Value::call_as` calls observe the same
globals and lexical bindings within a `Realm`. Separate `Realm`s do not share
those bindings. `eval` and `call` do not drain pending Promise jobs
automatically; call `agent.drain_jobs()` explicitly when queued jobs should run.

### Inspecting Promises (`Value::promise_state` and `PromiseState`)

Retain a JavaScript Promise as a `Value` and inspect its internal
`[[PromiseState]]` slot explicitly while driving `agent.drain_jobs()`:

```moonbit
let promise = realm.eval(
  #|async function doubleAsync(x) {
  #|  await Promise.resolve();
  #|  return x * 2;
  #|}
  #|doubleAsync(21);
)
// promise.promise_state() is Some(Pending)
while promise.promise_state() is Some(Pending) {
  if !agent.drain_jobs() {
    break
  }
}
guard promise.promise_state() is Some(Fulfilled(val)) else {
  fail("expected fulfilled Promise")
}
let n = val.as_int() // 42
```

- `PromiseState` is a read-only enum (`Pending`, `Fulfilled(Value)`,
  `Rejected(Value)`) that returns immediately without executing guest code,
  invoking getters or thenables, scheduling reactions, draining jobs, or
  marking a rejection as handled (`HostHooks::promise_rejection_tracker` sees
  no extra `Handle` or `Reject` notifications from inspection).
- Ordinary objects, primitives, and non-Promise thenables (`{ then() {} }`)
  return `None`.
- Repeated reads preserve settled value and reason identity (`strict_equal` /
  `same_value`), and cross-Realm Promises on the same `Agent` follow the
  standard same-Agent ownership rules.
- Inspecting a `Value` whose owning `Agent` is `Closed` or `Faulted` raises
  `EngineError::InvalidState(_, diag)` with `Operation::InspectPromise`.

### Reusable scripts

Use `Realm::parse_script` and `Realm::evaluate_script` when the same classic
script will be evaluated multiple times:

```moonbit
let script = realm.parse_script("count += 1; count", name="inc.js")
let first = realm.evaluate_script(script).as_int()
let second = realm.evaluate_script(script).as_int()
```

### ES modules and `HostHooks`

Use `Realm::parse_module`, `Realm::evaluate_module`, `Realm::evaluate_modules`,
and `Realm::module_namespace` to load and evaluate ES modules. Implement
`HostHooks::load_imported_module` on the `Agent`'s hooks to resolve `import`
specifiers:

```moonbit
pub(open) trait HostHooks {
  load_imported_module(Self, referrer : String?, specifier : String) -> ModuleSource raise = _
  promise_rejection_tracker(Self, promise : Value, operation : RejectionOperation) -> Unit = _
  ensure_can_compile_strings(Self, realm : Realm) -> Unit raise = _
}
```

- `load_imported_module` returns `ModuleSource(specifier~, source~)`.
- `promise_rejection_tracker` observes unhandled or handled Promise rejections
  with `RejectionOperation`.
- `ensure_can_compile_strings` can raise to block dynamic code generation such
  as `eval` or `Function(...)` (surfacing as a JavaScript `EvalError`).

For multi-module graphs with cyclic imports and live bindings,
`Realm::evaluate_modules(sources)` parses, links, instantiates, and evaluates
an `Array[ModuleSource]` in dependency order.

## Optional Web APIs (`dowdiness/js_engine/web_apis`)

A pure ECMA-262 `Realm` omits WHATWG host globals (`console`, `setTimeout`,
`clearTimeout`, `setInterval`, `clearInterval`, `queueMicrotask`) by default.
Install them explicitly with `@web_apis`:

```moonbit
let agent = @js_engine.Agent()
let realm = agent.create_realm()
let (console, timers) = @web_apis.install_all(realm)
ignore(
  realm.eval(
    #|setTimeout(() => console.log("tick"), 0);
    #|queueMicrotask(() => console.log("micro"));
  ),
)
ignore(agent.drain_jobs())
timers.run_all()
// console.take_output() == ["micro", "tick"]
```

- `install_console(realm, mode?)` installs `console` (`assert`, `debug`,
  `error`, `info`, `log`, `warn`). `ConsoleMode::Capture` (default) buffers
  entries in `Console` (`output()`, `take_output()`, `take_entries()`,
  `clear()`); `ConsoleMode::Sink((ConsoleOutputKind, String) -> Unit raise)`
  streams each entry directly to a host callback.
- `install_timers(realm)` installs `setTimeout`, `clearTimeout`, `setInterval`,
  and `clearInterval`, returning a `Timers` handle (`has_pending()`,
  `pending_count()`, `run_next(policy?)`, `run_all(policy?)`, `clear()`).
  Timers are ordered by absolute virtual deadlines (`now + delay`) on an
  internal monotonic millisecond clock, with insertion order breaking ties.
  Each dispatched timer advances the virtual clock to its deadline before
  running its callback and draining microtasks, and intervals re-register
  against that updated virtual time.
- `install_queue_microtask(realm)` installs `queueMicrotask`.
- `install_all(realm, console_mode?)` installs all three and returns
  `(Console, Timers)`.

## Host functions and `CallContext`

Expose MoonBit callbacks to JavaScript via `Realm::define_function` (attaches to
the global environment and `globalThis`) or `Realm::create_function` (returns an
unattached function `Value`):

```moonbit
realm.define_function("hostAdd", fn(ctx, args) raise {
  let a = args[0].as_int()
  let b = args[1].as_int()
  @js_engine.IntoValue::into_value(a + b, ctx.realm())
})
```

Inside a host callback, `CallContext` provides re-entrant operations scoped to
the active call:

- `ctx.realm()` — the owning `Realm`
- `ctx.eval(source, realm?)` — evaluate JS source
- `ctx.call(callee, args, this?)`, `ctx.call_method(obj, name, args)`,
  `ctx.construct(ctor, args)` — invoke or construct JS values
- `ctx.get(obj, key)` / `ctx.set(obj, key, value)` — read/write properties
- `ctx.throw_value(val)` — throw a catchable JavaScript exception
- `ctx.terminate(err)` — terminate execution immediately with an uncatchable
  host error

## Public-surface overview

| Area | Package | Key symbols |
|---|---|---|
| **Agent & lifecycle** | `dowdiness/js_engine` | `Agent`, `AgentState`, `create_realm`, `drain_jobs`, `has_pending_jobs`, `with_policy`, `check_budget`, `state`, `terminal_cause`, `close` |
| **Realm, scripts & modules** | `dowdiness/js_engine` | `Realm`, `Script`, `Module`, `eval`, `eval_as`, `parse_script`, `evaluate_script`, `parse_module`, `evaluate_module`, `evaluate_modules`, `module_namespace`, `global_this`, `get` / `set`, `define_global`, `enqueue_job`, `detach_array_buffer` |
| **Values & conversions** | `dowdiness/js_engine` | `Value`, `ValueKind`, `PromiseState`, `promise_state`, `MIN_SAFE_INTEGER`, `MAX_SAFE_INTEGER`, `as_int`, `as_int64`, `IntoValue`, `FromValue`, `call`, `call_as`, `call_method`, `construct`, `to_json`, `to_array`, `own_keys` |
| **Host callbacks & hooks** | `dowdiness/js_engine` | `CallContext`, `HostHooks`, `ModuleSource`, `RejectionOperation`, `Realm::define_function`, `Realm::create_function` |
| **Limits & diagnostics** | `dowdiness/js_engine` | `ExecutionPolicy`, `ExecutionPolicyError`, `InterruptionHandle`, `EngineError`, `Diagnostic`, `FailureKind`, `Operation`, `Phase`, `EngineIntegrity`, `RetainedEffects`, `PendingJobs`, `SourceLocation`, `SourcePosition` |
| **Web APIs** | `dowdiness/js_engine/web_apis` | `install_all`, `install_console`, `install_timers`, `install_queue_microtask`, `Console`, `ConsoleMode`, `ConsoleOutput`, `ConsoleOutputKind`, `Timers` |
| **Shell** | `dowdiness/js_engine/shell` | `Shell`, `ScriptSource`, `ShellError` |

Run `moon ide outline <package>` or inspect `pkg.generated.mbti` for exact
signatures and parameter labels.

## Structured diagnostics and source locations (`Diagnostic`)

Parse and runtime failures surface through `EngineError` with a structured
`Diagnostic` (`EngineError::diagnostic()`). When a trustworthy source span or
statement position is available, `Diagnostic.location` carries a
`SourceLocation` using 1-based `line` and Unicode-scalar `column` numbers and
0-based UTF-16 code-unit `offset`s (CRLF counts as a single line break):

- **Parse failures (`ParseFailed`)**: token-level syntax errors populate both
  `start` and `end` (half-open token span), while lexer errors and point
  early errors populate `start` (`end: None`), together with `source_name`
  when provided via `name~` or `specifier~`.
- **Runtime failures (`Thrown` / `Terminated`)**: both explicit `throw`
  statements and implicit runtime errors (`TypeError`, `ReferenceError`,
  `RangeError`, etc.) preserve the deepest attributable JS failure site
  (`start` set, `end: None`) and originating `source_name`, even when invoked
  from another script, a queued job, or a MoonBit `Value::call`. Re-throwing
  inside `catch` updates the location to the re-throw site; unwinding through
  `finally` preserves the original site.
- **When `location` is legitimately `None`**: the engine never guesses locations
  or parses formatted messages. `location` is `None` for direct host-callback
  throws with no JS frame on the stack and for lifecycle or guardrail
  diagnostics without a JS source site.

## Bounded execution (`ExecutionPolicy` and `InterruptionHandle`)

Configure a default `ExecutionPolicy` when constructing `Agent(policy~)`, pass
`policy~` per operation (`Realm::eval`, `Realm::eval_as`,
`Realm::evaluate_script`, `Realm::evaluate_module`, `Realm::evaluate_modules`,
`Value::call`, `Value::call_as`, `Value::call_method`, `Value::construct`,
`Agent::drain_jobs`, `Timers::run_next`, `Timers::run_all`), or share one
budget across multiple `Realm`s and event-loop steps with
`Agent::with_policy(policy, body)`:

```moonbit
let interruption = @js_engine.InterruptionHandle()
let policy = @js_engine.ExecutionPolicy::new(200L, 100L, interruption).unwrap()
// Fails with EngineError::Terminated(_, diag) where diag.kind == ExecutionLimit
ignore(realm.eval("while (true) {}", policy~))
```

Host schedulers can call `agent.check_budget()` before dequeuing the next task
so an interrupted or exhausted policy leaves remaining tasks queued.

`ExecutionPolicy` installs cooperative step, stack-depth, and interruption
checks around observed runtime paths. It does **not** guarantee complete
execution accounting, protection from host-side loops, rollback, or process
isolation. Any budget, stack-depth, or interruption failure returns
`Terminated(_, diag)` with `Diagnostic.integrity == Discard`, transitions
`agent.state()` to `Faulted`, and records `agent.terminal_cause()`. Discard the
faulted `Agent` and create a fresh one (see
[Agent lifecycle and reuse after failure](#agent-lifecycle-and-reuse-after-failure)).

## Values, conversions, and strict JSON boundary

`Value` is an opaque handle bound to its `Agent` and `Realm`. Mixing a `Value`
into another `Agent` raises `EngineError::ForeignValue`.

Built-in `IntoValue` and `FromValue` implementations support:

- `Unit` (`undefined`), `Bool`, `Int32`, `Int64`, `Double`, `String`
- `T?` (`None` ↔ `null` / `undefined`)
- `Bytes` and `BytesView` (marshalled as ECMA-262 `ArrayBuffer`)
- `Array[T]`, `Map[String, T]`
- `@json.Json`

`Value::to_json()` copies plain JavaScript data into MoonBit `Json` without
consulting mutable global `JSON`, invoking getters or `toJSON`, or executing
Proxy traps:

| Direction | Accepted |
|---|---|
| MoonBit `Json` to JavaScript | `null`, booleans, strings, finite numbers, arrays, and string-keyed objects, recursively |
| JavaScript to MoonBit `Json` | `null`, booleans, strings, finite numbers, dense ordinary arrays without custom properties, and plain non-callable objects whose prototype is `Object.prototype` or `null`, recursively |

Unsupported JavaScript values (`undefined`, non-finite numbers, `Symbol`,
functions, Promises, Proxies, Maps, Sets, sparse or customized arrays, cycles,
accessors, non-enumerable or symbol properties, objects with internal/host
state, or non-plain objects) raise `EngineError::ConversionFailed(Diagnostic)`.
Promises are not awaited; call `agent.drain_jobs()` and inspect settled results
afterward.

### Integer conversions and IEEE-754 precision guarantees

JavaScript has a single `Number` representation: IEEE-754 binary64 (64-bit
floating point). All `Int32` values (`[-2^31, 2^31 - 1]`) are exact in binary64,
but `Int64` values are only contiguous and uniquely representable inside the
ECMA-262 safe-integer range `[MIN_SAFE_INTEGER, MAX_SAFE_INTEGER]`
(`[-9007199254740991, 9007199254740991]`, i.e. `[-(2^53 - 1), 2^53 - 1]`).

To prevent silent rounding, truncation, or saturation across the host boundary,
all integer conversions are **checked by default**:

| Conversion | Accepted inputs | Failure |
|---|---|---|
| `IntoValue for Int32` | Every `Int32` (always lossless) | Only `InvalidState` if `Agent` is `Closed`/`Faulted` |
| `IntoValue for Int64` | `MIN_SAFE_INTEGER <= n <= MAX_SAFE_INTEGER` | `ConversionFailed(Diagnostic)` outside safe range |
| `Value::as_int` / `FromValue for Int32` | Finite JS `Number` with no fractional part in `[-2147483648, 2147483647]` (`-0.0` maps to `0`) | `TypeMismatch` for non-`Number`; `ConversionFailed(Diagnostic)` for `NaN`, `±Infinity`, fractions, or out-of-range numbers |
| `Value::as_int64` / `FromValue for Int64` | Finite JS `Number` with no fractional part in `[MIN_SAFE_INTEGER, MAX_SAFE_INTEGER]` (`-0.0` maps to `0L`) | `TypeMismatch` for non-`Number`; `ConversionFailed(Diagnostic)` for `NaN`, `±Infinity`, fractions, or out-of-range numbers |

- **Safe-integer range vs. individually representable values**: Certain values
  outside `[MIN_SAFE_INTEGER, MAX_SAFE_INTEGER]` (such as `±2^53` or `-2^63`)
  happen to have exact binary64 encodings, but adjacent integers (`2^53 + 1`)
  round to the same `Number` (`2^53`). Both `IntoValue for Int64` and
  `Value::as_int64` / `FromValue for Int64` reject values outside
  `[MIN_SAFE_INTEGER, MAX_SAFE_INTEGER]` rather than allowing non-contiguous
  holes.
- **Diagnostics**: Failed integer checks raise `EngineError::ConversionFailed`
  with `kind == FailureKind::TypeError`, `operation == Operation::Convert`,
  `phase == Phase::Conversion`, `integrity == EngineIntegrity::Reusable`,
  `retained_effects == RetainedEffects::None`, and the current `pending_jobs`
  snapshot. The `Agent` remains `Available`.
- **JSON path precision limit**: `IntoValue for Json` and `Value::to_json()`
  marshal JSON numbers through IEEE-754 binary64 `Number` values and therefore
  share the same `±(2^53 - 1)` safe-integer precision boundary. Do not rely on
  JSON numbers to transport arbitrary 64-bit IDs.
- **Arbitrary 64-bit IDs and `BigInt`**: Do not expect arbitrary 64-bit IDs to
  survive conversion through JS `Number` (language-level `BigInt` support is
  tracked separately). Transport 64-bit identifiers as decimal strings across
  the JS boundary:

```moonbit
let id : Int64 = 9007199254740993L
let echoed : String = js_fn.call_as([id.to_string()])
let round_tripped : Int64 = @string.parse_int64(echoed)
```

- **Explicit lossy truncation**: If a caller intentionally wants C/JS-style
  truncation or saturation from a `Number`, opt in explicitly via `as_number()`:

```moonbit
let truncated_i32 : Int32 = val.as_number().to_int()
let truncated_i64 : Int64 = val.as_number().to_int64()
```

## Globals (`Realm::set` vs `Realm::define_global`)

- `realm["name"] = value` (`Realm::set`) performs ordinary property assignment
  on `globalThis`.
- `realm.define_global(name, value)` converts `value` via `IntoValue` and
  publishes it as both an immutable global binding and a non-writable,
  enumerable, non-configurable own property on `globalThis`. Attempting to
  redefine an existing global binding, own property, or non-extensible
  `globalThis` raises `EngineError::GlobalConflict(Diagnostic)`.

## Explicit Job Queue checkpoints

Script and function calls leave Promise reaction jobs and `Realm::enqueue_job`
tasks queued until the host drains them:

- `agent.has_pending_jobs()` reports whether the shared Job Queue is non-empty.
- `agent.drain_jobs(policy?)` drains queued jobs in FIFO order across all
  `Realm`s belonging to the `Agent`, returning `false` when the queue is empty
  and `true` if jobs remain.

## Checkpoint failure baseline

Checkpoint recovery is not a supported contract. When a microtask or timer
callback raises an uncaught JavaScript exception during `Agent::drain_jobs` or
`Timers::run_next` / `Timers::run_all`:

- Completed state mutations before the throw remain; the throwing job or timer
  is consumed and does not replay.
- Unstarted jobs or later timers remain queued.
- Intervals that throw are consumed without re-registering.

Although an uncaught JavaScript exception during a checkpoint returns `Thrown`
with `agent.state() == Available` and `Diagnostic.integrity == Reusable`,
discard the `Agent` after an unexpected checkpoint failure rather than relying
on partial queue state.

## Agent lifecycle and reuse after failure

`Agent::state()` tracks the runtime lifecycle as `Available`, `Running`,
`Closed`, or `Faulted`. Calling `agent.close()` transitions an `Available` or
`Faulted` `Agent` to `Closed` (rejecting calls while `Running` with
`InvalidState(Running, _)`).

Lifecycle state and `Diagnostic.integrity` follow one unified rule:

- **Recoverable errors** (`ParseFailed`, `Thrown`, and validation errors) leave
  `agent.state() == Available` with `Diagnostic.integrity == Reusable`.
- **Unrecoverable failures** (every `Terminated` and `HostFailed` error)
  transition `agent.state()` to `Faulted`, record `agent.terminal_cause()`, and
  report `Diagnostic.integrity == Discard`. Subsequent operations on the `Agent`
  or any of its `Realm`s fail with `InvalidState(Faulted, _)`.

Every `Diagnostic` reports `kind : FailureKind`, `operation : Operation`,
`phase : Phase`, optional `source_name` / `location`,
`integrity : EngineIntegrity`, `retained_effects : RetainedEffects`
(`None`, `MayRemain`, `Unknown`), and `pending_jobs : PendingJobs`
(`None`, `Present`).

| Failure | `EngineError` | `agent.state()` & `terminal_cause()` | `integrity` / `retained_effects` / `pending_jobs` | Host action |
|---|---|---|---|---|
| **Parse failure** (`parse_script`, `parse_module`, `eval`) | `ParseFailed(diag)` | `Available`, `None` | `Reusable` / `None` / snapshot (`None` or `Present`) | Reuse `Agent` (no execution occurred) |
| **Uncaught JS `throw`** (script/module/call) | `Thrown(val, diag)` | `Available`, `None` | `Reusable` / `MayRemain` / snapshot (`None` or `Present`) | Inspect `val` and reuse if desired; prior mutations and queued jobs are **not** rolled back |
| **Unexpected checkpoint failure** (`drain_jobs`, `Timers::run_next`/`run_all`) | `Thrown(val, diag)` | `Available`, `None` | `Reusable` / `MayRemain` / snapshot (`None` or `Present`) | **Discard `Agent`** — partial queue state is not a supported recovery contract |
| **Step budget, stack depth, interruption, host termination (`ctx.terminate`), or internal error** | `Terminated(_, diag)` (`ExecutionLimit`, `StackDepthLimit`, `Interrupted`, `HostFailure`, `InternalError`) | `Faulted`, `Some(cause)` | `Discard` / `MayRemain` (`Unknown` for `InternalError`) / snapshot (`None` or `Present`) | **Discard `Agent`** |
| **Host callback failure** (MoonBit callback raises directly) | `HostFailed(_, diag)` (`HostFailure`) | `Faulted`, `Some(cause)` | `Discard` / `MayRemain` / snapshot (`None` or `Present`) | **Discard `Agent`** |

Non-execution validation errors (`ConversionFailed`, `GlobalConflict`,
`TypeMismatch`, `ForeignValue`, `ExpiredCallback`) also keep the `Agent` in
`Available` without rolling back prior state.

### Effect on other Realms sharing an Agent

Lifecycle state and the Job Queue belong to the `Agent`, not an individual
`Realm`. When an `Agent` enters `Faulted` (from any `Terminated` or `HostFailed`
failure), subsequent operations on **every** `Realm` created from that `Agent`
fail with `InvalidState(Faulted, _)`. Discard the entire `Agent` and recreate
its `Realm`s.

### Recovery pattern

```moonbit
let outcome = try {
  Ok(realm.eval(source, policy~))
} catch {
  @js_engine.ParseFailed(diag) => Err("syntax error: \{diag.message}")
  @js_engine.Thrown(val, diag) => {
    if diag.operation == @js_engine.Operation::DrainJobs {
      agent.close()
    }
    Err("JS threw \{val.to_string()}")
  }
  @js_engine.Terminated(_, diag) | @js_engine.HostFailed(_, diag) => {
    // agent.state() is already Faulted and diag.integrity is Discard.
    agent.close()
    Err("terminated (\{diag.kind}); recreate Agent")
  }
  err => Err("other error: \{err}")
}
```

Observable lifecycle and integrity behavior is verified across `native`, `js`,
`wasm`, and `wasm-gc` in [agent_realm_test.mbt](../agent_realm_test.mbt) and
[integration/external_consumer/bounded_eval_test.mbt](../integration/external_consumer/bounded_eval_test.mbt).

## Four-target support

`dowdiness/js_engine` and `dowdiness/js_engine/web_apis` are tested on
MoonBit's `native`, `js`, `wasm`, and `wasm-gc` targets. Four-target support
means the public APIs and documented semantics behave equivalently—producing
the same values, failure categories, state retention, and job-queue
ordering—across all four targets.

It does not promise browser APIs, a DOM, browser compatibility, identical
diagnostic formatting, or target-specific platform services.

## Advanced integrations

Hosts that need custom host objects with private host slots or direct
interpreter wiring should see [docs/advanced-embedding.md](advanced-embedding.md).
Those internal APIs may evolve with runtime internals.

See also the runnable [Rule Engine example](../example/rule_engine/).
