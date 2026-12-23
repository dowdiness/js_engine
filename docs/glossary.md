# Project Glossary

Domain-specific terms used in `js_engine`. **Part 1** covers public embedding
and ECMAScript/WHATWG concepts for all users; **Part 2** covers internal engine
and MoonBit terms for contributors reading the source code.

---

## Part 1: Embedding & Language Concepts

### Embedding & Execution Model (ECMA-262)

| Term | Aliases / Related | Definition |
|------|-------------------|------------|
| **Agent** | `AgentState` | Top-level ECMAScript execution container (ECMA-262 §9.7). Owns a single shared Job Queue, `HostHooks`, default `ExecutionPolicy`, and lifecycle state across all `Realm`s created from it. |
| **AgentState** | lifecycle state | Enum representing an `Agent`'s state: `Available`, `Running`, `Closed`, or `Faulted`. |
| **Realm** | `RealmState` | An isolated ECMAScript execution environment (ECMA-262 §9.3) owning its own `globalThis`, built-in intrinsics, and module registry within a parent `Agent`. |
| **Script** | classic script | A parsed classic ECMAScript program (ECMA-262 §16.1) created by `Realm::parse_script` and evaluated via `Realm::evaluate_script`. |
| **Module** | ES module | A parsed ECMAScript module (ECMA-262 §16.2) with static `import`/`export` bindings, loaded and linked via `HostHooks::load_imported_module` or `Realm::evaluate_modules`. |
| **Job Queue** | microtask queue | FIFO queue of pending ECMAScript jobs (such as Promise reactions) owned by an `Agent` and drained explicitly with `Agent::drain_jobs()`. |
| **HostHooks** | host hooks | Trait implemented by embedders to customize module resolution (`load_imported_module`), Promise rejection tracking (`promise_rejection_tracker`), and dynamic code-compilation checks (`ensure_can_compile_strings`). |
| **ExecutionPolicy** | step/depth budget | Cooperative resource policy specifying a step budget, stack-depth limit, and `InterruptionHandle` for bounded execution. |
| **Value** (public) | value handle | Opaque `Agent`/`Realm`-bound handle representing a JavaScript value in the public embedding API, converted via `IntoValue` and `FromValue`. |

**Spec reference:** <https://tc39.es/ecma262/#sec-executable-code-and-execution-contexts>

### Optional Web APIs & Event Loop (WHATWG)

| Term | Aliases / Related | Definition |
|------|-------------------|------------|
| **task** | (informally "macrotask") | A unit of work queued for the event loop, such as timer callbacks (`setTimeout`, `setInterval`). |
| **microtask** | job (ECMAScript) | A unit of work that runs after the current task completes and before the next task. Promise reactions and `queueMicrotask` callbacks are microtasks. |
| **microtask checkpoint** | job drain | The point where all pending microtasks/jobs are drained in FIFO order. |
| **event loop** | — | The processing model that picks a timer task, runs it, drains microtasks, and repeats. |
| **Timers** | `web_apis` | Optional host handle returned by `@web_apis.install_timers(realm)` / `install_all(realm)` that installs `setTimeout`/`clearTimeout`/`setInterval`/`clearInterval` and drives them via `run_next()` / `run_all()`. |
| **Console** | `web_apis` | Optional host handle returned by `@web_apis.install_console(realm)` / `install_all(realm)` supporting `ConsoleMode::Capture` (buffered output) and `ConsoleMode::Sink` (streaming callback). |

**Spec reference:** <https://html.spec.whatwg.org/multipage/webappapis.html#event-loops>

### Promises & Iterators (ECMAScript)

| Term | Aliases / Related | Definition |
|------|-------------------|------------|
| **Promise** | — | An object representing the eventual result of an asynchronous operation, with internal state, result, and reaction queues. |
| **PromiseState** | state | Enum: `Pending`, `Fulfilled`, `Rejected`. Transitions once from `Pending` to either `Fulfilled` or `Rejected`. |
| **settle** | fulfill / reject | Transitioning a promise from `Pending` to `Fulfilled` (with a value) or `Rejected` (with a reason), triggering queued reactions. |
| **PromiseReactionJob** | reaction job | A job enqueued on the `Agent`'s Job Queue to run a `.then()`/`.catch()`/`.finally()` handler and settle the dependent promise. |
| **thenable** | `PromiseResolveThenableJob` | Any object with a callable `.then` property; assimilated by enqueuing a job that calls `thenable.then(resolve, reject)`. |
| **Promise combinators** | `all`, `race`, `allSettled`, `any` | Static methods that synchronously and completely consume their input iterators upfront, attach reaction handlers to each element, and settle the returned promise as elements settle. |
| **IteratorClose** | — | Cleanup operation invoked on abrupt completion during iteration (calling `iterator.return()` if present). |
| **iterator protocol** | `Symbol.iterator`, `next()` | Convention where an iterable's `[Symbol.iterator]()` method returns an iterator object with a `next()` method returning `{ value, done }`. |

**Spec reference:** <https://tc39.es/ecma262/#sec-promise-objects>

---

## Part 2: Engine Internals & MoonBit Terms

### Runtime Internals

| Term | Aliases / Related | Definition |
|------|-------------------|------------|
| **bytecode VM** | `compiler/` | Default execution path for eligible code: lowers AST to bytecode and executes it on a register/stack VM, falling back to the tree-walking evaluator for unsupported syntax. |
| **tree-walking evaluator** | `src/internal/vm/runtime/` | Evaluator that traverses AST nodes directly; serves as the fallback path alongside the bytecode VM. |
| **Interpreter** | — | Internal runtime struct holding a realm's global environment, `globalThis`, `RealmState`, and reference to its `AgentState`. |
| **Value** (internal) | `@runtime.Value` | Internal sum type representing all JS values: primitives (`Number`, `String_`, `Bool`, `Null`, `Undefined`, `Symbol`) and object/exotic variants (`Object`, `Array`, `Map`, `Set`, `Promise`, `Proxy`). |
| **ObjectData** & **ObjectKind** | — | Internal struct for JS objects (`PropertyBag`, `prototype`, `extensible`, `class_name`) paired with an `ObjectKind` ADT distinguishing `Ordinary` objects and typed variants (`Callable`, `ArrayBuffer`, `TypedArray`, `DataView`, `Generator`, boxed primitives, `Date`, `RegExp`, iterators, etc.). |
| **Environment** & **ScopeKind** | scope chain | Lexical scope node with typed variable slots, parent pointer, and immutable `ScopeKind` ADT (`Global`, `Function`, `Block`, `Catch`, `With`, `Module`). |
| **Callable** | — | Sum type of callable implementations (user functions, arrow functions, class constructors, bound functions, native/host functions, etc.). |
| **Signal** | — | Non-exceptional control-flow value: `Normal`, `ReturnSignal`, `BreakSignal`, `ContinueSignal`. |
| **hoisting** | — | Moving `var` and function declarations to the top of their enclosing variable scope before execution. |
| **TDZ** | Temporal Dead Zone | Period between entering a scope and evaluating a `let`/`const`/`class` binding, during which access throws `ReferenceError`. |
| **strict mode** | `"use strict"` | Mode enabling stricter semantics (e.g., assignment to non-writable properties throws `TypeError`, no `with`). |
| **direct eval** vs **indirect eval** | `eval()` | Direct `eval(...)` executes in the caller's lexical environment; indirect calls (such as `(0, eval)(...)`) execute in the global environment. |
| **PropDescriptor** | property descriptor | Immutable ADT (`Data` and `Accessor` variants) encoding `writable`, `enumerable`, `configurable`, and optional getter/setter behavior. |
| **Proxy** & **Reflect** | traps | Meta-programming wrapper intercepting fundamental object operations via handler traps, paired with `Reflect` default operations. |
| **Symbol** | well-known symbols | Unique primitive key (`SymbolData`) with optional description; includes spec well-known symbols (`Symbol.iterator`, `Symbol.hasInstance`, `Symbol.toStringTag`, `Symbol.species`, etc.). |

**Spec reference:** <https://tc39.es/ecma262/#sec-ecmascript-data-types-and-values>

### MoonBit Terms

| Term | Aliases / Related | Definition |
|------|-------------------|------------|
| **MoonBit** | — | Statically-typed language targeting native, JS, Wasm, and Wasm-GC; the implementation language of `js_engine`. |
| **Ref[T]** | mutable box | MoonBit's mutable reference box, used for shared mutable counters/flags. |
| **.mbt** | — | MoonBit source file extension (`*_test.mbt` for blackbox tests, `*_wbtest.mbt` for whitebox tests). |
| **moon.mod** / **moon.pkg** | — | MoonBit module manifest and per-package dependency/configuration files. |
| **pkg.generated.mbti** | `.mbti` | Auto-generated public interface file for a MoonBit package, updated by `moon info`. |
