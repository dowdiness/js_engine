# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

For changes before this file existed, see `git log`.

## [Unreleased]

## [0.10.2] — 2026-12-21

This release strengthens the embedding contract and diagnostics: it unifies
`AgentState::Faulted` with `EngineIntegrity::Discard`, exposes Promise
settlement inspection via `Value::promise_state`, preserves structured source
locations for lex/parse/runtime errors, enforces checked safe-integer
conversions, fixes virtual-deadline timer scheduling in `web_apis`, and adds a
four-target embedding benchmark suite.

### Conformance

test262 (each file run in both strict and non-strict modes,
reported separately — summing would double-count files):

- **Passed / Executed**: 98.7% strict (34,451 / 34,918),
  97.9% non-strict (36,371 / 37,161).
- **Passed / Discovered**: 76.6% strict (34,451 / 44,986),
  76.3% non-strict (36,371 / 47,692).
- **Skipped**: 10,064 strict, 10,527 non-strict.

Measured on CI run 50464219819 (tip `7390f04`, 2026-12-19).
Regression baseline: +100 non-strict / +100 strict vs `test262-baseline.json` (min 36,271 / 34,351).

Compared with v0.10.1's [CI run 49528728922](https://github.com/dowdiness/js_engine/actions/runs/49528728922),
passing and skipped counts are unchanged (`34,451` strict / `36,371` non-strict
passed; `10,064` strict / `10,527` non-strict skipped). Both runs use per-mode
reporting.

Unit tests: **4,412 / 4,412 passed** (`moon test`, default target).

### Added

- **Promise settlement inspection (`#1145`)** — added `PromiseState`
  (`Pending` / `Fulfilled(Value)` / `Rejected(Value)`),
  `Value::promise_state(self) -> PromiseState? raise EngineError`, and
  `Operation::InspectPromise`.
- **Checked safe-integer conversions (`#1147`)** — added `MAX_SAFE_INTEGER`,
  `MIN_SAFE_INTEGER`, and `Value::as_int64(self) -> Int64 raise EngineError`
  with checked safe-integer guarantees across embedding integer conversions.
- **Structured error source locations (`#1146`)** — preserved structured
  source locations for lexer, parser, and runtime errors via unified
  `raise_js_exception` reporting.
- **Embedding benchmarks (`#1148`)** — added a four-target embedding
  benchmark suite measuring startup, script loading, interop, memory, and
  artifact footprint (`docs/EMBEDDING_BENCHMARKS.md`,
  `make embedding-benchmark`).

### Fixed

- **`web_apis` timer scheduling (`#1140`)** — scheduled timers by absolute
  virtual deadlines, dropped the lazy cancellation map, and deduplicated timer
  installers.
- **Embedding lifecycle documentation (`#1141`)** — aligned `Agent` lifecycle
  and failure-recovery guidance in `docs/EMBEDDING.md` and `README.mbt.md`.

### Changed

- **Unified `AgentState::Faulted` and `EngineIntegrity::Discard` (`#1144`)** —
  transitioned `Agent` to `AgentState::Faulted` (recording `terminal_cause`)
  with `EngineIntegrity::Discard` on every `EngineError::Terminated` and
  `EngineError::HostFailed`, routing `CallContext::terminate` through
  `Agent::fault`.
- **Runtime descriptor & Promise combinator refactors (`#1131`)** — removed
  dead `validate_non_configurable`, converted `PartialDescriptor` and
  `AccessorUpdate` to read-only `pub enum` ADTs, and unified `Promise`
  combinator driving around `PromiseCapability`.

### Breaking Changes

- Removed `EngineIntegrity::Unknown` (`#1144`); callers that exhaustively
  match `EngineIntegrity` now match only `Reusable` and `Discard`.
- Added `Operation::InspectPromise` (`#1145`); exhaustive matches on
  `Operation` must handle the new variant.

## [0.10.1] — 2026-12-15

This release delivers major ES2022 class private-element and ECMA-262 async
generator conformance fixes, graduates all 146 remaining `for-await-of`
path skips, unifies internal runtime object/descriptor representations, and
refreshes pre-release documentation.

### Conformance

test262 (each file run in both strict and non-strict modes,
reported separately — summing would double-count files):

- **Passed / Executed**: 98.7% strict (34,451 / 34,918),
  97.9% non-strict (36,371 / 37,161).
- **Passed / Discovered**: 76.6% strict (34,451 / 44,986),
  76.3% non-strict (36,371 / 47,692).
- **Skipped**: 10,064 strict, 10,527 non-strict.

Measured on CI run 49528728922 (tip `0c0b4c6`, 2026-12-15).
Regression baseline: +100 non-strict / +100 strict vs `test262-baseline.json` (min 36,271 / 34,351).

Compared with v0.10.0's [CI run 49114418850](https://github.com/dowdiness/js_engine/actions/runs/49114418850),
passing files increased by **2,473 strict** (`31,978 -> 34,451`) and
**2,491 non-strict** (`33,880 -> 36,371`), while skipped files decreased by
**137 strict** and **145 non-strict** from graduating all 146 `for-await-of`
path skips. Both runs use per-mode reporting.

Unit tests: **4,383 / 4,383 passed** (`moon test --deny-warn`, default target).

### Added

- **ES2022 class private elements** — added Unicode escape sequence support in
  `#IdentifierName` (`lexer/`), private methods and paired private accessors
  (`get #x` / `set #x`), static private brand installation, source-order
  public/private instance field initialization, duplicate private brand/field
  `TypeError` checks, and zero `PrivateBrandStore` allocation on classes
  without private members (`#1124`).

### Fixed

- **Async generators and `yield*` (ECMA-262 §27.6 / §15.5.5 / §14.10.1)** —
  implemented `AsyncGeneratorRequest` queueing, `AwaitingReturn`,
  `AsyncGeneratorUnwrapYieldResumption`, re-entrant `async_generator_drain_queue`
  guarding, intrinsic `Await` across `await`/`yield`/`yield*`/`return expr`
  and `for-await-of`, initial `[Undefined]` argument forwarding in async
  `yield*`, `%Object.prototype%` on `IteratorResult` objects, and dynamic
  instance prototype resolution after `FunctionDeclarationInstantiation`
  (`#1126`).
- **Intrinsic `for-await-of` promise handling** — unified `perform_promise_then`,
  `promise_resolve_intrinsic`, and `await_intrinsic_promise`, graduating all 146
  `for-await-of` Test262 path skips (`#1121`).
- **Test262 runner stability** — retried known `Date` wall-clock boundary flake
  in `cmd/test262_runner` (`#1123`).

### Changed

- **Runtime internal representations** (for direct `@runtime` / `@stdlib`
  consumers; the stable root `@js_engine` facade is unchanged) — converted
  `PropDescriptor` to an immutable `Data` / `Accessor` ADT (`#1129`), retired
  `InternalSlotKey` and removed `internal_slots.mbt` by promoting `ArrayBuffer`,
  `TypedArray`, `DataView`, and standard iterators into `ObjectKind` with inline
  mutable enum fields (`#1120`, `#1125`, `#1127`, `#1128`), lazily allocated
  `PropertyBag` auxiliary maps via `PropertyBagAux?` (`#1122`), and
  encapsulated `PromiseData`, `PromiseCapability`, `PrivateEnvironment`, and
  `GeneratorObject` as opaque/private runtime types (`#1121`, `#1124`, `#1126`).
- **Documentation & baseline refresh** — rewrote newcomer documentation from
  scratch, refreshed `README.mbt.md`, `docs/ROADMAP.md`,
  `docs/supported-features.md`, `docs/GLOSSARY.md`, and `test262-baseline.json`,
  and removed obsolete doc archives (`docs/agent-todo.md`, `docs/archive/`,
  `docs/superpowers/`, `plans/`, and closed issue notes) (`#1118`, `#1130`).

## [0.10.0] — 2026-12-13

This release overhauls the root `@js_engine` package into a pure ECMA-262
embedding facade (`Agent`, `Realm`, `Script`, `Module`, `Value`, `HostHooks`),
extracts WHATWG Web APIs and the CLI shell into dedicated subpackages, expands
language and bytecode coverage, and unifies internal runtime representations.
See [docs/design/ecma262-api-overhaul.md](docs/design/ecma262-api-overhaul.md)
for the new package boundaries.

### Conformance

test262 (each file run in both strict and non-strict modes,
reported separately — summing would double-count files):

- **Passed / Executed**: 91.9% strict (31,978 / 34,781),
  91.5% non-strict (33,880 / 37,016).
- **Passed / Discovered**: 71.1% strict (31,978 / 44,986),
  71.0% non-strict (33,880 / 47,692).
- **Skipped**: 10,201 strict, 10,672 non-strict.

Measured on CI run 49114418850 (tip `37f7170`, 2026-12-13).
Regression baseline: +424 non-strict / +343 strict vs `test262-baseline.json` (min 33,456 / 31,635).

Compared with v0.9.0's [CI run 34383267304](https://github.com/dowdiness/js_engine/actions/runs/34383267304),
passing files increased by **91 strict** and **140 non-strict**. Both runs use
per-mode reporting with unchanged discovered and skipped counts.

Unit tests: **4,346 / 4,346 passed** in the `unit-test` job of
[CI run 49114418850](https://github.com/dowdiness/js_engine/actions/runs/49114418850)
(`moon test --deny-warn`, default target).

### Breaking Changes

- **Pure ECMA-262 root facade (`dowdiness/js_engine`)** — replaced the previous
  `Engine`, `Host`/`Session`, `HostedSession`, `Shell`, `run`, `run_module`,
  and `run_modules` entry points with `Agent`, `Realm`, `Script`, `Module`,
  opaque `Value` handles (`ValueKind`, `IntoValue`, `FromValue`), `CallContext`,
  `HostHooks`, and unified `EngineError` / `Diagnostic` error reporting.
- **Dedicated `web_apis` package (`dowdiness/js_engine/web_apis`)** — moved
  WHATWG `console`, timers (`setTimeout`/`setInterval`), and `queueMicrotask`
  out of the core runtime into `install_all`, `install_console`,
  `install_timers`, and `install_queue_microtask`.
- **Dedicated `shell` package (`dowdiness/js_engine/shell`)** — moved `Shell`,
  `ScriptSource`, and `ShellError` out of the root package.

### Added

- **ECMA-262 `Agent` / `Realm` / `HostHooks` API** — shared job queue
  (`Agent::drain_jobs`, `Agent::has_pending_jobs`), lifecycle state
  (`AgentState`), symmetric script/module parsing and evaluation, host hooks
  (`load_imported_module`, `promise_rejection_tracker`,
  `ensure_can_compile_strings`), and typed value conversions including `Bytes`
  and `Json`.
- **Static private class fields** — support for `static #field` declarations
  and accesses.
- **Hashbang and Annex B HTML comments** — lexer support for `#!` shebangs and
  HTML-style comments.
- **Bytecode coverage** — lexical block scopes, lexical `for`-loop bindings,
  shared lexical scopes in `switch` statements, and general `try` completions.

### Changed

- **Runtime internal representation** — unboxed `RealmState` intrinsic
  prototypes and core ID counters, replaced `Environment` internal bindings
  with typed slots, unified scope metadata into `ScopeKind`, and unified
  `ObjectData` kinds into `ObjectKind` with embedded `GeneratorObject`.
- **Execution control and progress observation** — unified execution control
  onto `AgentState` and observed progress across own-key/property traversal,
  `Map`/`Set` entries, `TypedArray` elements, residual `String` and `Array`
  operations, iterator/array-like traversal, general callables, and
  constructors.
- **MoonBit toolchain compatibility** — updated formatting and build
  compatibility for the current MoonBit toolchain.

### Fixed

- **Async and generator semantics** — resumed async delegation after awaited
  rejections, awaited async `.return()` promises in `delegate_resume`,
  preserved synchronous `yield*` iterator results and lexical `new.target` in
  async arrow functions, accepted callable Proxy iterator methods in
  destructuring, async iteration, and generator delegation, validated awaited
  async `for-of` and `AsyncFromSync` `next` results, and forwarded supplied
  values through `AsyncFromSync.next`.
- **Declarations, scopes, and expressions** — executed class static elements in
  source order, rejected lexical loop and invalid `catch` declaration conflicts
  before execution, initialized `catch` pattern bindings before evaluating
  defaults, preserved `with`-statement object environments in `PutValue`,
  defined own data properties for `{ __proto__ }` object-literal shorthand,
  shared canonical object-rest copying for bindings, and fixed exponentiation
  semantics.
- **Stack safety** — made bytecode Proxy `get`, `Array.prototype.map`, and
  candidate AST traversal stack-safe.

## [0.9.0] — 2026-09-11

This release adds application-owned hosting services, makes verified bytecode
execution the default for eligible activations, and expands JavaScript built-in
support. Existing signatures in the stable root API are preserved; direct users
of runtime and benchmark packages should review the compatibility notes below.

### Conformance

test262 (each file run in both strict and non-strict modes,
reported separately — summing would double-count files):

- **Passed / Executed**: 91.7% strict (31,887 / 34,781),
  91.1% non-strict (33,740 / 37,016).
- **Passed / Discovered**: 70.9% strict (31,887 / 44,986),
  70.7% non-strict (33,740 / 47,692).
- **Skipped**: 10,201 strict, 10,672 non-strict.

Measured on CI run 34383267304 (tip `bda8e59`, 2026-09-09).
Regression baseline: +284 non-strict / +252 strict vs `test262-baseline.json` (min 33,456 / 31,635).

Compared with v0.8.0's [CI run 31309850133](https://github.com/dowdiness/js_engine/actions/runs/31309850133),
passing files increased by **140 strict** and **172 non-strict**. Both runs use
per-mode reporting with unchanged discovered and skipped counts.

Unit tests: **4,463 / 4,463 passed** in the `unit-test` job of
[CI run 34383267304](https://github.com/dowdiness/js_engine/actions/runs/34383267304)
(`moon test --deny-warn`, default target).

### Added

- **Application hosting** — `HostEnvironment`, `SessionBindings`, and
  `ExecutionSession` let applications select host capabilities and bind console
  output, script resources, and timers through typed interfaces.
- **Shell API and CLI** — `Shell` supports script and module execution. The CLI
  supports file execution, module execution, script arguments, and `-e` evaluation.
- **Web playground** — run JavaScript examples in the browser.
- **`Array.fromAsync`** — construct arrays from array-like objects, synchronous
  iterables, and asynchronous iterables.
- **`String.prototype.normalize`** — normalize strings using NFC, NFD, NFKC,
  or NFKD.
- **Bytecode coverage** — additional execution paths for iterable and object
  spread, property deletion, dynamic `with` bindings, `Array.prototype.forEach`,
  and Promise reactions.

### Changed

- Eligible, verified activations use the bytecode executor by default.
  Unsupported source continues to use the tree-walking executor.
- Bounded execution observes progress or rejects additional operations that
  cannot be safely accounted for across Array, string, TypedArray, keyed
  collection, JSON, Promise, and locale operations.
- Development and CI use the official stable `latest` MoonBit channel. Update
  the compiler, standard library, and formatter together as described in the
  [development guide](docs/development.md#moonbit-toolchain).

### Fixed

- Global-object assignments and function-local `var` bindings during bytecode
  execution.
- Lexical scope and abrupt completions in `try` statements, and asynchronous
  source ownership.
- Stale data values exposed after converting data properties to accessors.
- Date receiver validation, primitive `Symbol.toStringTag` handling, and shared
  iterator method identity.
- Parsing of declaration lists starting with destructuring, and early rejection
  of generator class constructors.

### Performance

- Reduced bytecode overhead for synchronous local updates, proven closure
  environments, and repeated binding-reference lookups.
- Direct reads of own data properties with explicit data descriptors avoid
  general property dispatch. The improvement is specific to this read path;
  isolated benchmark gains do not imply application-wide speedups.

### Compatibility notes

The documented stable root API has no removed declarations or changed existing
signatures compared with v0.8.0. Direct imports of advanced/internal packages
have the following source-compatibility changes:

- `interpreter/runtime`: `Interpreter::get_console_member` was removed.
  `has_array_like_element` now raises errors; callers must handle or propagate
  them.
- `benchmarks`: `BYTECODE_CALL_FRAME_SRC` and `bench_bytecode_call_frame` were
  removed. `parse_bench_args` now raises errors.
- `interpreter::new_interpreter` and `runtime::Interpreter::new` gained optional
  console configuration parameters. Existing direct calls can omit them; users
  storing these functions with explicit function types should check those types.

Applications using these packages directly should recompile and review their
integrations. See the [embedding guide](docs/EMBEDDING.md#root-public-surface-classification)
for the boundary between stable and advanced/internal APIs.

### Known limitations

- Default bytecode routing does not provide complete bytecode coverage or
  universal stack safety. Unsupported source retains the tree-walking fallback.
- Bounded operations remain staged availability contracts. The embedding API
  is intended for trusted scripts and does not provide security isolation.
- Compatibility with older MoonBit compilers has not been established for this
  release.

## [0.8.0] — 2026-08-09

### Conformance

test262 (each file run in both strict and non-strict modes,
reported separately — summing would double-count files):

- **Passed / Executed**: 91.3% strict (31,747 / 34,781),
  90.7% non-strict (33,568 / 37,016).
- **Passed / Discovered**: 70.6% strict (31,747 / 44,986),
  70.4% non-strict (33,568 / 47,692).
- **Skipped**: 10,201 strict, 10,672 non-strict.

Measured on CI run
[31309850133](https://github.com/dowdiness/js_engine/actions/runs/31309850133)
(tip `dd288a94`, 2026-08-09).
Regression baseline: +112 non-strict / +112 strict vs
`test262-baseline.json` (min 33,456 / 31,635).

Unit tests: **3,518 / 3,518 passed** (`moon test`).

Compared with v0.7.0's recorded per-mode results from CI run
`30346236658`, the absolute passing count increased by **+10 strict**
and **+14 non-strict**. The methodology remains per-mode; both
denominators are retained because Passed/Executed and Passed/Discovered
answer different questions.

### Added

- **Bounded embedding operations** — `Engine::eval_bounded`,
  `Engine::call_json_bounded`, `Engine::run_microtask_checkpoint_bounded`,
  and `Engine::run_timer_checkpoint_bounded` apply an explicit,
  operation-scoped execution policy and return structured diagnostics for
  execution limits, interruption, and failures.
- **Parser source ranges** — structured parse diagnostics retain source spans
  for more precise failure locations.

### Changed

- **Managed recursive execution** — a defined, admission-validated subset of
  ordinary recursive call graphs executes through resumable activations
  without host-recursive guest entry. The admitted subset includes result-fed
  calls, ordered linear helper chains, static own-data member calls,
  literal-computed member calls, and entry from a legacy caller into a sealed
  managed graph.
- **Iterative post-parse traversal** — deep supported expression and statement
  traversals no longer depend on recursive host-language traversal.

### Fixed

- **Activation cleanup** — normal and abrupt completion release every owned
  activation exactly once, preserve the first failure, and leave reusable
  interpreter state restored.
- **Forwarded calls and callbacks** — `Function.prototype.call`,
  `Array.prototype.apply`, and `Array.prototype.map` preserve iterative
  execution and callback resumption for their admitted paths.
- **Regular expressions** — matching remains in the input code-unit domain,
  correcting affected Unicode inputs.

### Performance

- Runtime activation preparation transfers internal argument snapshots and
  exposes prepared arguments as views, reducing avoidable copying.
- RegExp instances retain their parsed matcher instead of reparsing it for
  each match.

### Breaking changes

The root `@js_engine` facade changes are additive.

Direct `compiler` package consumers must account for the removal of the 56
public `UNSUPPORTED_*` bytecode-lowering diagnostic string constants. These
constants represented compiler implementation details and no longer form part
of the public interface.

### Known limitations

- Stack safety is guaranteed only for the documented, admission-validated
  recursive execution subset. Arbitrary dynamic calls, construction,
  iteration, property access, callbacks, native re-entry, and other paths that
  remain on the legacy evaluator are not covered by this guarantee.
- Bounded execution is operation-scoped. Existing unbounded operations remain
  available for compatibility and do not implicitly acquire an execution
  policy.

## [0.7.0] — 2026-07-27

### Conformance

test262 (each file run in both strict and non-strict modes,
reported separately — summing would double-count files):

- **Passed / Executed**: 91.3% strict (31,737 / 34,770),
  90.7% non-strict (33,554 / 37,001).
- **Passed / Discovered**: 70.5% strict (31,737 / 44,986),
  70.4% non-strict (33,554 / 47,692).
- **Skipped**: 10,201 strict, 10,672 non-strict.

Measured on CI run 30346236658 (tip `265bbfd`, 2026-07-28).
Regression baseline: +98 non-strict / +102 strict vs `test262-baseline.json` (min 33,456 / 31,635).

Unit tests: **2,621 / 2,621 passed** (`moon test`).

Compared with v0.6.0's recorded per-mode results from CI run
`29452024184`, the absolute passing count increased by
**+224 strict** and **+223 non-strict**. Methodology remains per-mode;
both denominators are retained because Passed/Executed and
Passed/Discovered answer different questions.

### Added

- **Structured Engine diagnostics** (#568) — `run_diagnostic`,
  `call_json_diagnostic`, `eval_diagnostic`, and diagnostic
  variants of microtask/timer checkpoints return structured
  `EngineDiagnostic` values that classify failures by kind, phase,
  operation, engine integrity, retained effects, and pending jobs
  without leaking internal error types.
- **Host-owned JSON injection** (#585) — `Engine::inject_json`
  places host-owned JSON data into a realm global binding without
  going through ordinary property assignment or setter traps.
- **RegExp Unicode-mode escape validation and case folding** (#590) —
  strict validation of RegExp escape sequences in Unicode mode and
  case-insensitive matching for non-ASCII patterns via new
  `regexp_syntax` package with `parse_unicode_escape`,
  `parse_unicode_mode_character_escape`,
  `validate_unicode_mode_regexp_escapes`, and related helpers.
- **Stable embedding documentation** — the Stage 1 embedding
  contract (#545), runtime vision (#544) and diagnostics outcome
  goals (#553), engine execution guardrail decision (#595), and
  cross-target adoption validation (#546, #569) establish the
  stable embedding surface for embedders.

### Changed

- **Embedding and adoption validation** — Hono 4.12.31 acceptance
  fixture (#569), cross-target external-consumer CI (#546), and
  stable embedding baselines (#547) validate the embedding
  surface across native, JavaScript, Wasm, and Wasm-GC targets.
- **Internal execution-guardrail groundwork** — private execution
  control core (#598), execution control dispatch (#600), timer
  and interval queue policy extraction (#562), microtask queue
  policy transitions (#555), and AST containment traversal
  centralization (#582) lay groundwork for future bounded
  execution contracts. No bounded public API exists yet.

### Fixed

- **Proxy internal operations** — dispatch internal operations
  across built-ins for targeted Proxy forwarding correctness
  (#577, #597).
- **Class, super, and private fields** — class/super residuals
  (#206, #596), private brand resolution in constructors (#561),
  private method call receivers (#563), and private assignment
  operators (#567).
- **Module namespace and exports** — ambiguous export propagation
  (#593) and module namespace super assignments with TDZ (#592).
- **for-of and iterator protocol** — for-of and iterator residuals
  (#207, #594).
- **Bound function prototype** — preserve target prototypes on
  bound functions (#589).
- **Symbol.match** — honor `Symbol.match` in `String.prototype.search`
  and related search methods (#588).
- **Strict block-function declarations** — strict block function
  declaration instantiation (#587).
- **Collection zero-key canonicalization** — Map/Set canonicalize
  stored zero keys (#584).
- **Primitive receiver / this** — preserve primitive receivers
  for inherited setters (#566) and box sloppy primitive `this`
  values (#573).
- **Microtask at-most-once** — microtask checkpoint dispatches
  pending microtasks at most once (#557).
- **Lexer and parser** — regexp recognition after logical
  assignment operators (#558) and ES2015 early error enforcement
  (#583).
- **ArrayBuffer** — observe `new.target` before allocation (#205,
  #591).

### Breaking changes

The root `@js_engine` facade changes are **additive only** (no existing
public symbols modified or removed).

Direct `interpreter/runtime` source compatibility risks in the
cumulative public interfaces:

- **`FunctionRealmProtos`** — gains `constructor_prototype_registry`
  field. Breaking for raw `pub(all)` record construction and
  exhaustive pattern matches; the labelled constructor adds an
  optional parameter and is itself source-compatible for existing
  callers.
- **`GeneratorObject`** — gains `stmt_resume_index_stack`,
  `stmt_resume_env_stack`, `stmt_resume_value_stack` fields.
- **`MapData`**, **`SetData`**, **`PromiseData`** — each gains a
  `mut extensible : Bool` field.
- **`ProxyData`** — gains `is_constructor` field.
- **`RealmState`** — gains `active_source_identity`,
  `constructor_prototype_registry`, `observing_source_failure`,
  `observed_source_failure`, `observed_source_identity` fields.
- **Integrity helpers** `set_integrity_frozen`,
  `set_integrity_sealed`, `test_integrity_frozen`,
  `test_integrity_sealed` — now require an `Interpreter` parameter
  and can `raise`.

New `regexp_syntax` package for Unicode regexp escape handling is
additive. New `Interpreter` methods (`run_microtasks_observed`,
`run_timers_observed`, `get_property_key_with_receiver`,
`to_primitive_value`) and new types (`EngineDiagnostic`,
`EngineIntegrity`, `RetainedEffects`, `PendingJobs`,
`SourceLocation`, `SourcePosition`, `MicrotaskRunFailure`,
`TimerRunFailure`, `SourceObservedFailure`,
`TimerRunFailurePhase`) are additive.

AST gains `SuperMemberAssign` and `SuperComputedAssign` variants
(breaking for direct consumers with exhaustive `Expr` matches,
which must add arms for both); new helpers
`expr_immediate_children_any` and `pattern_immediate_children_any`
are additive.

### Known limitations

- Existing public `Engine` operations remain unbounded because
  Stage 4 bounded APIs are not yet available. Structured
  diagnostics classify failures but do not provide execution
  bounds.
- `EngineDiagnostic` source locations remain absent until
  trustworthy structured propagation exists.

## [0.6.0] — 2026-07-15
### Conformance

test262 (each file run in both strict and non-strict modes,
reported separately — summing would double-count files):
- **Passed / Executed**: 90.6% strict (31,513 / 34,773),
  90.1% non-strict (33,331 / 37,003).
- **Passed / Discovered**: 70.1% strict (31,513 / 44,986),
  69.9% non-strict (33,331 / 47,692).
- **Skipped**: 10,201 strict, 10,672 non-strict.
Measured on CI run [29452024184](https://github.com/dowdiness/js_engine/actions/runs/29452024184)
(tip `71e07d0`, 2026-07-15).
Regression baseline: +2,844 non-strict / +2,841 strict vs
`test262-baseline.json` (min 30,487 / 28,672).

Unit tests: **2,355 / 2,355 passed** (`moon test`).

Compared with v0.5.0's recorded per-mode results from CI run
`29141665989` (96.9% strict, 95.8% non-strict Passed / Executed),
the absolute passing count increased by **+1,987 strict** and
**+1,990 non-strict**. The methodology remains per-mode, but the
expanded feature coverage and changed skip list increased the executed
denominators, so rates are not directly comparable.


### Added

- **Stateful root `Engine` facade** for persistent JavaScript realms, repeated
  JSON calls, consuming console output, and explicit microtask/timer
  checkpoints.
- **Strict direct JSON boundary** that is independent of mutable global
  `JSON` methods and does not invoke getters, `toJSON`, or Proxy traps.
- **Stable `EngineError` classification** for parse failures, JavaScript
  exceptions, missing/non-callable globals, JSON conversion failures, and
  internal errors.
- **Canonical rule-engine example** demonstrating repeated calls, state
  persistence, and isolation between engines.
- **Cross-target adoption CI** for native, JavaScript, Wasm, and Wasm-GC.

### Changed

- Package positioning now describes js_engine as a pure MoonBit cross-target
  embedded scripting engine. Existing one-shot `run*` APIs remain compatible.

## [0.5.0] — 2026-07-11

### Added

- **for-await-of loops and async iteration protocol** (#494). Implements
  `for-await-of` statement and expression, `%AsyncIteratorPrototype%`,
  `%AsyncFromSyncIteratorPrototype%`, and the async-to-sync iterator
  bridge. 3 new AST variants (`AsyncForOfStmt`, `AsyncForOfStmtPat`,
  `AsyncForOfExpr`).
- **`make_host_object`** in `@js_engine/interpreter/runtime` — labelled
  factory for embedder host objects (methods, paired accessors,
  non-writable/frozen data, host slots) returning `Value` without an
  `ObjectData` match (#517).
- **Host slot API** — `delete_host_slot`, `get_host_slot`,
  `PropertyBag::{get/set/has}_host_slot` for embedder-side per-object
  private data (#518).
- **RegExp lookbehind assertions** — `(?<=...)` and `(?<!...)` (#493).
- **Embedding cookbook** (`docs/embedding.md`) — host-object injection
  patterns: `new_interpreter` + `def_builtin`, `make_*_func` choice, errors,
  `make_host_object` / host slots, custom `setup_builtins` escape hatch (#519).
- **Design decision doc** — `builtin property dispatch boundaries` (#506
  Option C), documenting when to use `PropertyBag`-routed vs
  hand-pattern-matched dispatch (#521).

### Changed

- **`install_builtin_accessor`** getter parameter widened from `Value` to
  `Value?` so setter-only accessors can be installed. `(None, None)` now
  aborts in the helper. Breaking for direct `.mbti` consumers (passing a
  bare `Value` remains source-compatible).
- **Builtin install helpers unified** behind a `pub(all) BuiltinCtorPrototypeInstall` enum,
  replacing ad-hoc `install_*` overloads (#520).
- **Map/Set iterator helpers extracted** as spec-safe mechanical helpers
  (`detach_keyed_collection_iterator_target`, `get_keyed_collection_iterator_kind`,
  etc.), renamed from the Map-only `detach_map_iterator_target` / `get_map_iterator_*`
  (#510). Breaking for direct callers of the old names.
- **builtins_map_set.mbt** split into per-struct focused files (#509).
- **Realm prototype wbtests centralized** and arch audit inventory synced (#508).
- **Boxed primitives, Promise, Array, WeakMap/WeakSet** migrated to
  cache-for-X builtin install contract (#512–516).
- **`RuntimeIteratorPrototypeCaches`** default constructor removed — callers
  now use the labelled constructor. Breaking for direct positional construction.
- **Conformance numbers** refreshed to latest CI run (#29141665989).

### Fixed

- **Map/Set builtins** installed via cache-for-X prototype contract, fixing
  spec divergence where builtin methods were installed on wrong prototypes (#504, #511).
- **IteratorClose throw completion** — skips `IsObject` check on the return
  result when the return is abrupt (#500, #503).
- **Sync yield\* delegation** — getter support, error injection edge cases,
  `Bool@@iterator` custom iterator case (#502).
- **Sync yield\* delegation done/value extraction** — correct progression
  through iterator protocol steps (#501).
- **AsyncFromSyncIteratorContinuation** — `closeOnRejection` semantics (#499).
- **Async generator yield\* delegation** — multiple fix passes covering
  error propagation and completion handling (#496).
- **Async generator for-await-of** and `AsyncFromSyncIteratorPrototype`
  correctness (#495).
- **decodeURI / decodeURIComponent** — `DontEnum` attribute on URIError
  properties and proper URIError validation (#492).
- **RegExp search position-loop timeout** — eliminated with candidate-scan
  optimization.
- **RegExp character-class timeout** — fast-path for quantified simple leaf
  nodes.
- **Empty-string repeat** guard and `SetPrototypeOf` cycle detection —
  eliminates 4 timeout files in test262.
- **TDZ pre-declaration** for destructuring params in call/generator
  expressions (§10.2.11, #484).
- **native-core-bundle Makefile target** for native builds (#486).

## [0.4.0] — 2026-07-03
122 commits since v0.3.0. The `@js_engine` root facade API is unchanged
(additive only); all breaking changes are confined to the
interpreter-internal layers (`interpreter/runtime`, `interpreter/stdlib`,
`parser`, `ast`, `token`, `static_semantics`) — see Breaking changes.

### Conformance

test262 (each file run in both strict and non-strict modes,
reported separately — summing would double-count files):

- **Passed / Executed**: 96.9% strict (26,023 / 26,846),
  95.8% non-strict (27,786 / 29,011). Excludes ~40% of
  discovered files skipped for unimplemented features.
- **Passed / Discovered**: 57.8% strict, 58.3%
  non-strict. Counts skipped files as un-passed.

Measured on CI run [28291971155] (tip `f6cbb4a`, 2026-06-27).
Regression baseline: +100 non-strict / +100 strict vs
`test262-baseline.json` (min 27,686 / 25,923).

Versus v0.3.0's recorded per-mode Passed / Executed (94.2% strict,
92.9% non-strict): **+882 strict / +991 non-strict** passing,
driven by the fix sweeps below (async functions, classes, generators,
runtime edge cases, built-in delegation).

[28291971155]: https://github.com/dowdiness/js_engine/actions/runs/28291971155

### Added

- **ES2024 Set methods.** `Set.prototype.union`, `intersection`,
  `difference`, `symmetricDifference`, `isSubsetOf`, `isSupersetOf`,
  and `isDisjointFrom` — the full ES2024 Set method set (#236).
- **Shared `%AsyncGeneratorPrototype%` chain.** The async generator
  prototype chain is wired per ES262 §27.4, enabling correct
  prototype delegation for async generator objects (#405).
- **Parser source-text tracking.** `Token` gains an `end_offset` field
  (#403); `ast` function/class/stmt variants gain a `String?` source
  text slot. Enables `Function.prototype.toString` to return the
  correct source.
- **Test262 CLI progress bar** (#302) and `--format=readme` for
  per-edition conformance tables in README (#478).

### Fixed (39 fixes)

- **Classes & constructors:** §10.2.11 TDZ pre-pass for constructor
  params (#481); SuperCall routing through
  `bind_class_ctor_params_and_exec_body_signal` (#479); NFE self-name
  binding (Cluster 11, #463).
- **Generators & destructuring:** IteratorClose on abrupt generator
  resume (#429/#480); correct IteratorClose progression for array
  destructuring in `for...of` with `yield` (#475).
- **Async functions:** Parameter TDZ, sloppy-mode `this`, arrow
  function arguments, and mapped arguments object for async functions
  (#468).
- **Runtime evaluation:** `GlobalDeclarationInstantiation` rejected
  on non-extensible global (#466); `ArraySpeciesCreate` no longer
  throws on non-object constructor (#467); `delete` operator — global
  var, super, and with-scope paths (#436); optional chaining protocol
  edge cases — receiver preservation, call continuation, delete,
  cleanup (#434); abstract equality `ToPrimitive` via interpreter
  context (#426/#459).
- **Built-in objects:** Array `reverse`/`fill`/`copyWithin`/`sort`
  now follow the spec-generic Array.prototype paths (#471);
  `Set.prototype.forEach` visits re-added values when callback
  deletes and re-adds the last element (#373);
  `Function.prototype.toString` correctly returns the original source
  text (#375); Promise spec conformance sweep — closes #379 (#413);
  `JSON.parse` reviver is now Proxy-aware during internalize (#415/#419);
  `Object.setPrototypeOf` accepts Map/Set/Promise receivers and
  object-valued proto args (#452/#457);
  `__lookupGetter__`/`__lookupSetter__` and `String.prototype.replaceAll`
  conformance (#412).
- **Lexer:** Regex/division disambiguation after `}` (#422); `\u`/`\x`
  escape parsing inside regex character classes (#420); astral_count
  tracking for correct UTF-16 offsets (#404/#408).
- **Annex B:** web-compat call-assign (`x(y) = z`) — closes #428
  (#432).

### Performance

- Promise timer queue migrated from `Array` to `@priority_queue` (#433).
- Bytecode call-frame fast path — skip environment round-trip for
  parameter access (#362, #366).
- Leaf-function optimizations: skip `Environment::new` and hoist calls
  for `needs_own_env=false` functions; skip realm-proto wrappers for
  same-realm callees (#361, #367/#368/#371).
- Precompute env-hoist var-name set on `BytecodeFunction` (#325, #334).

Timing figures are intentionally omitted — they vary by backend,
hardware, and local noise; run `make bench` for fresh numbers.

### Architecture — Stage 1–10 extraction

22 commits migrating from a monolithic `interpreter/` to a structured
architecture of dedicated packages with clear boundaries:

- **`static_semantics/`** — new package extracted from the interpreter:
  `has_use_strict` (Stage 4, #319), strict-name validators
  (Stage 5, #321), declaration facts (Stage 6, #322).
- **`bytecode.mbt`** — split into three files: IR definitions, lowering
  logic, and VM execution (Stage 2, #317). Seeded equivalence harness
  between tree-walker and bytecode paths (Stage 3, #318).
- **Runtime-op routing** — object integrity ops (Stage 8a, #338),
  own-property-keys enumeration (Stage 8b, #335), Proxy revoke
  (Stage 8c, #341), Reflect prototype ops (Stage 8d, #340),
  `Object.keys`/`values`/`entries` (Stage 8e, #339), constructor and
  prototype raw-bag writes (Stage 9, #346), bytecode literal
  accumulator (Stage 7, #333). Static-attach helpers and typed
  internal-slot accessors (Stage 8f, #345).
- **`InternalSlotKey` enum** — engine-wide migration from ad-hoc
  pattern-matched slot access to a typed enum in `PropertyBag.internal_slots`
  (#337/#358/#455).
- **`FunctionRealmProtos` struct** — 10 ambient prototype-override `Ref`s
  consolidated into a single optional struct, reducing noise in `RealmState`
  (#369, #456/#458).
- **Unsupported-kind labels** — centralized in `compiler/` as `pub const`
  (Stage 10, #348).
- **Closure conversion** — labeled legacy/experimental (Stage 1, #316).

### Tooling

- **CI scaling:** test262 shard count 4× → 8× (3h → 1.5h wall clock,
  #297); unit-test parallelization into 2 independent jobs (#293/#296);
  MoonBit toolchain cache (skip curl install on warm runs, #292/#295);
  `_build` artifact cache (skip redundant `moon build` calls, #291).
- **Python → MoonBit migration complete.** Phase 4 removed all 26
  transitional Python scripts (#290). The `-py` Make targets and
  Python CI dependencies are gone. All tooling (runner, analyzer,
  reporter, validator, classifiers) is native MoonBit.
- **Regression tooling:** `test262_failing_diff.js` for per-mode
  regression diffing (#446); test262 feature-gap tool for visualizing
  what's still unimplemented (#460).
- **`set-baseline.py`** — formalized script for ratcheting the
  regression baseline after batch improvements, with AGENTS.md
  calibration rules (#472).

### Breaking changes (pre-1.0, intentional)

All breaking changes are confined to the **interpreter-internal layers**
(`interpreter/runtime`, `interpreter/stdlib`, `parser`, `ast`, `token`,
`static_semantics`). The supported `@js_engine` facade is **additive
only** (it gains nothing removed). These internal packages are importable
but are not the supported public surface — direct importers must update.

**Removed symbols:**
- `interpreter/runtime`: `collect_target_own_keys` — replaced by
  `Interpreter::own_property_keys` method.
- `interpreter/runtime`: `has_use_strict` — moved to
  `static_semantics::has_use_strict`.
- `interpreter/runtime`: 10 `active_*_prototype_override` `Ref` fields
  on `RealmState` — consolidated into `active_overrides: Ref[FunctionRealmProtos?]`.
- `benchmarks`: `bench_closure_conversion_*` — renamed to
  `bench_closure_legacy_*`.

**Signature changes:**
- `parser.Parser::new(Array[Token])` → `(Array[Token], String)` —
  `source` parameter required.
- `interpreter/stdlib::setup_object_builtins(Env, SymbolState, RealmState)`
  → `(Env, RealmState)` — `SymbolState` parameter dropped.
- `interpreter/runtime`: multiple `Int` → `Int64` transitions
  (`array_species_create`, `get_array_like_element`,
  `set_array_like_element`, `to_index`, `to_array_like_length`, etc.).

**Struct/enum field changes:**
- `timer_queue`: `Array[TimerTask]` → `@priority_queue.PriorityQueue[TimerTask]`.
- `TimerTask.cancelled`: removed (priority queue handles cancellation
  by removal rather than lazy skip).
- `MapData`/`SetData`/`PromiseData.prototype`: `Value` → `Value?`
  (nullable).
- `PropertyBag`: gained `internal_slots: Map[InternalSlotKey, Value]`.
- `Interpreter.param_default_eval_var_conflicts`:
  `Map[String, Bool]?` → `@set.Set[String]?`.
- `GeneratorObject`: gained `dstr_iterator_stack` field.
- `ClassConstructorData`/`FuncData`/`FuncDataExt`: gained
  `source_text: String?` field.
- `RealmState`: 10 individual active-prototype-override fields replaced
  by `active_overrides`.
- `ast` enum variants (`FuncExpr`, `FuncDecl`, `GeneratorDecl`, etc.)
  gained trailing `String?` source-text fields — breaks positional
  enum construction.
- `token.Token`: gained `end_offset: Int` field.
- `token.TokenKind` template variants (`NoSubTemplate`, `TemplateHead`,
  etc.): `(String)` → `(String, String?)` (raw/cooked split).

**New public symbols in internal packages:**
- `static_semantics` package — 6 functions: `body_is_strict`,
  `collect_var_declared_names`, `has_use_strict`,
  `validate_strict_assignment_target_name`, `validate_strict_binding_name`,
  `validate_strict_identifier_reference`.
- `runtime.FunctionRealmProtos` struct + constructor.
- `runtime.InternalSlotKey` enum (17 keys).
- 30+ new helper functions in `runtime` (typed internal-slot accessors,
  object integrity ops, `install_builtin_*` helpers, map/set iterator
  helpers).
- `compiler/`: `UNSUPPORTED_*` const labels (37 constants) centralized
  from inline strings.

(Full machine-checkable detail: `git diff v0.3.0..v0.4.0 -- '*.mbti'`.)

### Migration from 0.3.0

- **Facade consumers** (`@js_engine` root package): no changes required —
  the public API is additive only.
- **Direct importers of `interpreter/runtime`**: migrate
  `collect_target_own_keys` calls to `Interpreter::own_property_keys`;
  update all `Int` → `Int64` array-index signatures; replace
  `Map[String, Bool]` param-conflict tracking with `@set.Set[String]`;
  reconstruct `PropertyBag` with `internal_slots` field; switch
  `timer_queue` usage to `@priority_queue.PriorityQueue` API.
  Replace individual active-prototype-override fields with
  `FunctionRealmProtos` struct.
- **Direct importers of `interpreter/stdlib`**: update
  `setup_object_builtins` call site to drop the `SymbolState` argument.
- **Direct importers of `parser`**: pass `source: String` to
  `Parser::new`.
- **Direct importers of `ast`**: reconstruct enum variants with trailing
  `String?` source-text field; use constructors rather than positional
  literals.
- **Direct importers of `token`**: pass `end_offset` to
  `Token::new`/`Token::Token`; handle `(String, String?)` in template
  token variants.
- **Direct importers of runtime `MapData`/`SetData`**: handle nullable
  `prototype` field.

### Known limitations at 0.4.0

- The bytecode/VM path remains an experimental opt-in prototype, not the
  default execution path.
- ES2018+ async iteration, BigInt, class-private fields, and the RegExp
  `v` flag remain unimplemented; ES2018/2020/2022/2024 still skip
  80–90% of discovered tests for these features.
- Stage 3 proposals (Temporal, decorators, ShadowRealm) are intentionally
  unimplemented.
- Module self-imports and cyclic imports remain partial.

### Internal

- Doc file reference audit: all stale references fixed across
  AGENTS.md, README.md, and docs/ path checks.
- `inspect` → `json_inspect` / `debug_inspect` snapshot migration
  complete; historical notes archived.
- Formatting and interface regeneration checked (`moon info` produces
  zero `.mbti` drift from committed state).

## [0.3.0] — 2026-06-09

188 commits since v0.2.3. Themes summarised below; full list via
`git log v0.2.3..v0.3.0`. The `@js_engine` root facade API is unchanged
(additive only); all breaking changes are confined to the
interpreter-internal layers (`interpreter/runtime`, `interpreter/stdlib`,
`parser`, `ast`) — see Breaking changes.

### Conformance

test262 (each file run in both strict and non-strict modes,
reported separately — summing would double-count files):

- **Passed / Executed**: 94.2% strict (25,141 / 26,680),
  92.9% non-strict (26,795 / 28,838). Excludes ~40% of
  discovered files skipped for unimplemented features.
- **Passed / Discovered**: 55.9% strict (25,141 / 44,986),
  56.2% non-strict (26,795 / 47,692). Counts skipped files
  (18,270 strict / 18,811 non-strict) as un-passed.

Measured on CI run [27216729343] (tip `232df3d`, 2026-06-09).
Regression baseline: +2,691 strict / +3,275 non-strict vs
`test262-baseline.json` (min 22,450 strict / 23,520 non-strict).

Versus v0.2.3's recorded per-mode Passed / Executed (89.4% strict,
87.8% non-strict): **+1,343 strict / +1,551 non-strict** passing,
driven by the Array iteration model, TypedArray, RegExp `Symbol.*`,
Map/Set, and ES2015 coercion sweeps below.

Unit tests: **2055 passing** (was 1227 at v0.2.3).

[27216729343]: https://github.com/dowdiness/js_engine/actions/runs/27216729343

### Major capabilities added

- **Opt-in bytecode/VM execution prototype.** A compact bytecode prototype
  (#157) is the chosen direction for execution-speed work, reached through
  the experimental `run_compiled` entry point and the `--closure-conversion`
  CLI flag. It is **not** the default execution path — the tree-walking
  interpreter remains canonical. Coverage broadened to short-circuit
  operators (#158), comma expressions (#159), constructor/object/control-flow
  nodes (#164), and arguments-object elision (#172). Design rationale and
  the explicit decision *not* to grow it into a second full interpreter are
  recorded in `docs/design/closure-conversion-and-bytecode.md`.
- **RegExp `Symbol.*` protocol methods.** `Symbol.replace` (#196),
  `Symbol.match` (#197), `Symbol.split` (#198), and `Symbol.matchAll` (#200)
  now follow their spec algorithms, with the `exec`/`search` `lastIndex`
  protocol (#199), prototype accessors (#194), Annex B `compile` validation
  (#201), and group-alternative backtracking with captures (#202).
- **ES module graph live bindings** (#227): live bindings and namespace
  object semantics across the import graph.

### Spec-correctness sweeps

- **Array iteration model** (#122): a central index-lookup result plus
  Phase 1/3 hole lifecycle, fixing iteration over sparse arrays; mutator
  hole maintenance (#191); and fast-path delegation through the prototype
  for non-mutating, iterator, push/pop, shift/unshift, and copy methods
  (#265/#267/#271/#274/#275/#279).
- **TypedArray**: `ValidateTypedArray` enforced at every prototype method
  (§22.2.3.5.1, #120), `SpeciesConstructor` + `TypedArraySpeciesCreate`
  (#121), integer-index internal methods (#219), constructor `from`/`of`
  residuals (#218), and prototype-method residuals (#220).
- **Map/Set**: iterator receiver/exhaustion semantics (#222),
  `getOrInsertComputed` callback and zero-key handling (#223),
  `forEach` residuals (#224), and `groupBy` iterator-protocol traversal
  (#225).
- **ES2015 coercion contexts**: the interpreter is threaded through coercive
  built-ins (#215) to fix coercion-context residuals (#210/#216), subclass
  built-in constructor residuals (#214), class/super/generator residuals
  (#213), iterator and for-of head residuals (#212), and the arguments
  object's live ArrayIterator length/value (#221).
- **ArrayBuffer / DataView residuals** (#217).
- **Function `length` / `name`**: async function `length` with default
  params (#116), all six function factories (#118), and async-generator
  `length`/`name` (#162).
- **Early errors / strict mode**: Annex B §B.3.3.3 extension skipped on
  lexical/var conflict (#119), sloppy `arguments` formal binding (#160),
  double `super()` initialization rejected (#161), and trailing comma after
  rest parameters rejected.
- **Lexer**: correct raw slices after supplementary-plane Unicode (#226).

### Architecture — Stage 2c realm hermeticity

Migrated ambient/global mutable interpreter state into an explicit
`RealmState` threaded through the interpreter (#128–#153). The state moved
into `RealmState` covers:

- well-known symbols and iterator caches;
- prototype references for the primitive wrappers, `Object`, `Function`,
  `Map`, `Set`, `Promise`, `RegExp`, `WeakMap`, and `WeakSet`;
- `ArrayBuffer` storage and per-call construction state.

Removing the ambient-interpreter-context fallback (#153) closed the last
implicit global-state path, preventing cross-realm leakage of prototypes
and caches.

### Performance

- **Benchmark infrastructure**: JS startup benchmark staging (#154),
  startup phase-breakdown and decomposition benchmarks (#183/#184), a
  focused repeat runner (#187), a startup Hyperfine workflow (#178),
  PR base-vs-head benchmark reporting (#173), and a redesigned gh-pages
  dashboard (#174/#175/#176).
- **Startup**: builtin realm-stamping optimization, audit, and root probes
  (#188/#192/#195).
- **Execution**: closure-converted block-body optimization (#156); bytecode
  environment-lookup (#182) and dispatch-stack (#185) reductions; shared and
  plain-object property-helper hot-path optimizations (#177/#186).

Timing figures are intentionally omitted — per
`docs/design/closure-conversion-and-bytecode.md`, they vary by backend, hardware,
and local noise; run `make bench` for fresh numbers.

### Tooling — Python → MoonBit migration

Test262 tooling is now native MoonBit and authoritative. Native
`cmd/test262_runner` executes the suite; native metadata tools, subprocess
helpers, the architecture-state audit, and the analyzer / validator /
reporter became the authoritative path in the Makefile, CI, and docs
(#247–#286, promotion in #255/#286). Python scripts are retained as
clearly-marked transitional `-py` fallbacks pending a later removal phase.
The runner also gained task lists, slicing, sharding, resume, and per-task
logs (#246), and shares its skip metadata with the tooling (#266).

### Breaking changes (pre-1.0, intentional)

All breaking changes are confined to the **interpreter-internal layers**
(`interpreter/runtime`, `interpreter/stdlib`, `parser`, `ast`). The supported
`@js_engine` facade is **additive only** (it gains `run_compiled`; nothing was
removed or changed). These internal packages are importable but are not the
supported public surface — direct importers must update.

The Stage 2c realm-hermeticity migration (#128–#153) drove the bulk of the
churn by replacing module-global ambient state with explicit `RealmState` /
`WellKnownSymbols` threading. Across `interpreter/runtime` and
`interpreter/stdlib` this:

- **Removed** the module-global prototype `Ref` bindings (e.g.
  `object_prototype_ref`, `function_prototype_ref`, `number_prototype_ref`,
  …), the 13 `get_*_symbol` well-known-symbol accessor functions, the
  `get_*_proto` zero-argument prototype accessors, and the
  `regexp_prototype_ref` stdlib global — all superseded by `RealmState` fields
  and methods.
- **Changed signatures** to thread `RealmState` / `WellKnownSymbols`:
  `setup_builtins` now returns `RealmState` (was `Unit`); `Interpreter::new`'s
  `setup_builtins` callback and every `StdlibHooks` function field take
  `RealmState`; `setup_weakmap_set_builtins`, `get_weakmap_method`,
  `get_weakset_method`, `get_array_prototype`, `collect_target_own_keys`,
  `has_array_like_element`, `get_tostringtag_value`,
  `validate_typedarray_buffer`, and the `make_*_object` constructors gained
  `RealmState`/`Interpreter` parameters (and `make_typedarray_object` /
  `make_arraybuffer_object` now `raise`).
- **Added variants** to the `Callable` enum (`NativeCallableWithContext`,
  `InterpreterCallableWithContext`) — breaking for downstream exhaustive
  matches on `Callable`.
- **Added fields** to `pub(all)` structs (`Interpreter`, `Environment`,
  `GeneratorObject`, `MapData`, `SetData`, `ObjectData`, `PromiseData`,
  `SymbolState`, `parser.Parser`, `ast.Param`) — breaking for positional /
  structural construction of those types.

(Full machine-checkable detail: `git diff v0.2.3..v0.3.0 -- '*.mbti'`.)

### Migration from 0.2.3

- **Facade consumers** (`@js_engine` root package): no changes required — the
  public API is additive only.
- **Direct importers of `interpreter/runtime` / `interpreter/stdlib`**: thread
  the `RealmState` produced by `setup_builtins` (now its return value) through
  the changed signatures above, replace removed module-global refs and
  `get_*_symbol` / `get_*_proto` calls with the corresponding `RealmState`
  fields/methods, and add wildcard arms for the new `Callable` variants.
  Construct the changed structs through their constructors rather than
  positional literals.
- **Direct importers of `parser` / `ast`**: `parser.Parser` gained a
  `yield_identifier_depth` field and `ast.Param` gained an `is_rest_pattern`
  field — construct these through their constructors rather than positional
  literals. `parser` also adds `parse_tokens` (additive).

### Known limitations at 0.3.0

- The bytecode/VM path is an experimental opt-in prototype, not the default
  execution path.
- ES2018+ async iteration, BigInt, class-private fields, and the RegExp `v`
  flag remain unimplemented; ES2018/2020/2022/2024 still skip 80–90% of
  discovered tests for these features.
- Stage 3 proposals (Temporal, decorators, ShadowRealm) are intentionally
  unimplemented.
- Module self-imports and cyclic imports remain partial.

### Internal

- `inspect` → `json_inspect` / `debug_inspect` snapshot migration across the
  lexer, parser, interpreter, and runtime test suites (#113/#114 and the
  `gnhf` series).
- Stdlib builtin method-descriptor helper refactors (#247/#248/#256–#264).
- `noraise` annotations on error/token helpers (#125); comprehensive
  whitebox tests for `is_truthy` / `to_number` / `to_js_string` (#124).
- Stage 0 architecture guardrails and a CI architecture-state audit
  (#126/#127).
- Shared skeleton extracted for logical-assignment operators (#108).

## [0.2.3] — 2026-05-11

Conformance-focused patch release. Closes the strict-mode legacy octal /
non-octal-decimal early-error work queued from PR #91, plugs three
walker gaps that silently swallowed those violations, ships PerformEval
§19.2.1.1 step-8-14 early-error checks, accepts ES2017 trailing commas
in non-arrow function parameter lists, and rejects three leading-zero
numeric literal forms that the lexer previously misclassified.

| Mode | v0.2.2 P/E (tip `f8b760c`) | v0.2.3 P/E (tip `955ed21`) | Δ |
|---|---|---|---:|
| strict | 87.8% (23,365 / 26,599) | **89.4%** (23,798 / 26,607) | **+433** |
| non-strict | 86.3% (24,815 / 28,767) | **87.8%** (25,244 / 28,762) | **+429** |

CI runs: v0.2.2 baseline [24923229192]; v0.2.3 release-candidate tip
[25634627598]. The post-tag CI run on the actual release commit is the
authoritative source per `docs/RELEASING.md` step 5; if the numbers
above differ from the post-tag run, the CHANGELOG will be amended in a
follow-up commit (the tag annotation is allowed to remain at these
release-candidate numbers).

Unit tests: **1227 passing** (was 1036 at v0.2.2).

[24923229192]: https://github.com/dowdiness/js_engine/actions/runs/24923229192
[25634627598]: https://github.com/dowdiness/js_engine/actions/runs/25634627598

### Strict-mode legacy octal/non-octal-decimal early errors (PRs #95, #98)

ES262 §12.8.4.1 (NumericLiteral) and §12.9.4.1 (StringLiteral) static
early errors are now enforced in strict-mode code:

- **String escapes**: `\1`-`\7` (LegacyOctalEscapeSequence) and `\8`/`\9`
  /`\0`+digit (NonOctalDecimalEscapeSequence) now raise `SyntaxError` in
  strict mode. Bare `\0` (NUL) remains valid.
- **Numeric literals**: `0777` (LegacyOctalIntegerLiteral) and `08`/`09`
  (NonOctalDecimalIntegerLiteral) now raise `SyntaxError` in strict
  mode.
- **Coverage across all literal positions**: primary expressions,
  object property keys (string and numeric), class member keys
  (method/field, string and numeric), object-pattern destructuring
  keys, and module specifier strings (`import x from "\1"`).
- **Covered strict-mode entry points**: scripts and eval bodies
  (existing), module bodies (modules are always strict per §16.2.1.6),
  and `new Function` / `new GeneratorFunction` / `new AsyncFunction`
  constructor bodies with `"use strict"` directives. (`AsyncGeneratorFunction`
  remains a separate entry point, scoped out for now.)

Annex B compatibility is preserved in non-strict code: `\1` still
evaluates to `\u{0001}`, `0777` to `511`, `08` to `8`. The new
`Token.lex_form` field and AST `lex_form` propagation make the
provenance available to the existing `validate_block_early_errors_*`
walker; class member keys (previously unvisited) are now visited too.

### Walker completeness (PR #98)

Three positions in the early-error walker fell through the wildcard
arm and silently swallowed legacy-octal violations:

- `YieldExpr` argument (`yield "\1"` in strict generators)
- `SuperCall` arguments (`super("\1")` in derived constructors)
- `ClassExpr` / `ClassDecl` superclass expression (`extends ("\1", X)`)

All three now have explicit walker arms. The class-heritage arm
correctly enforces ES262 §15.7.1 — class definitions are strict-mode
code in their entirety, including the `extends` expression, regardless
of the surrounding script's strictness.

### PerformEval early-error checks (PR #100, §19.2.1.1)

Direct `eval(...)` calls now run §19.2.1.1 steps 8-14 against the
parsed eval body before evaluating it. A new `scan_eval_contains`
walker computes the four §15.2.12 Contains predicates in one pass:

- `super(...)` outside a derived constructor → `SyntaxError`
- `super.X` outside a method → `SyntaxError`
- `new.target` outside a function → `SyntaxError`
- `arguments` reference inside a class field initializer → `SyntaxError`

The walker descends through ordinary expressions and arrow function
bodies (which are transparent to `super`/`this`/`arguments`/`new.target`
per §15.2.12), but stops at non-arrow function/method/class-member
boundaries — including their `FormalParameters`. Arrow-parameter
defaults are visited so an `arguments`-reference in
`(x = arguments) => ...` is correctly diagnosed.

A new `[[InClassFieldInitializer]]` execution-context flag carries the
class-field-initializer position to the eval call so the
`arguments`-in-class-field check fires only when applicable.

### Leading-zero fractional/exponent numeric literals (PR #99)

Three numeric literal forms that the lexer previously mis-tokenised
are now rejected in line with ES262 §12.8.3 + Annex B §B.1.1:

- `01.2`, `01e2`, `00.5`, `001.2`, `07.5` → `SyntaxError` in **all
  modes**.  LegacyOctalIntegerLiteral is not a sub-production of
  DecimalLiteral, so these productions have no parse.
- `08.1`, `08e2` → valid in **sloppy**, `SyntaxError` in **strict**.
  NonOctalDecimalIntegerLiteral is an Annex B addition forbidden in
  strict mode.

`0.5`, `0.1e2`, and member-access on legacy-octal-prefix integers
(`01.toString()` evaluates to `"1"` in sloppy) remain valid. Codex
review caught a regression where the original "reject any `.` after a
LegacyOctal-prefix" rule broke `01.toString()` member-access; the
shipped narrowing rejects `.` only when followed by a `DecimalDigit`.

### Trailing comma in non-arrow function parameter lists (PR #103)

ES2017 trailing commas are now accepted in named function
declarations, function expressions, generators, and async functions:

```js
function f(a, b,) {}
function* g(a,) { yield a }
const h = function (a, b,) { return a + b };
```

The simple `parse_params` was missing a trailing-comma break that the
slow-path `parse_params_ext` (handling rest/default/destructure params)
already had. Three-line fix mirroring the existing break.

Codex review surfaced an adjacent pre-existing bug — `parse_params_ext`
accepts `function f(...rest,)` because the trailing-comma break runs
before the rest-rejection check. ES2017 forbids it; tracked for a
follow-up patch.

### CLI and tooling

- **CLI gains a `--version` flag** and a clean Wasm exit path. CLI
  argument parsing migrated to `@argparse` (was bespoke).
- **CI test262 job summary now includes a per-edition pass-rate table.**
  Generated by `scripts/classify-by-edition.py`; visible at a glance on
  every PR run.
- **Unicode `ID_Start` / `ID_Continue` tables generated from
  `DerivedCoreProperties`** rather than hand-maintained, eliminating
  drift against the active Unicode version.
- **actionlint workflow** added to catch shell-script errors in
  GitHub Actions YAML.
- **`make test262-report` pulls release-grade conformance numbers
  directly from CI artifacts** (per the test262-reporting convention
  documented in `AGENTS.md`).
- Repo scripts moved from root to `scripts/`; CI workflow paths updated
  to match.

### Internal API changes (pre-1.0, no known downstream callers)

These changes affect symbols exposed by `@interpreter/runtime`,
`@ast`, and `@token`. They are listed for transparency, but per pre-1.0
convention this remains a `patch` release because the symbols had no
known downstream consumers when v0.2.3 was cut. Direct consumers of
these packages will see source-breaking changes (renamed constructors,
extended enum variants, signature changes) and should review the list
below before upgrading.

- **Constructor convention rename**: `MapData::new`, `PropertyBag::new`,
  `SetData::new` renamed to `MapData::MapData`, `PropertyBag::PropertyBag`,
  `SetData::SetData` — matching the project's "custom constructor
  inside struct body" idiom (see `AGENTS.md` Quick Reference). Callers
  using the old names must rename.
- **`instanceof_prototype_chain` signature change**: from
  `(Value, Value, Environment) -> Value` to
  `(Value, Value, Interpreter) -> Value raise`.
- **AST enum payload extensions**: `Expr::NumberLit` and `Expr::StringLit`
  gained a `@token.LexForm` payload; `Stmt::ImportDecl`,
  `Stmt::ExportNamedDecl`, and `Stmt::ExportAllDecl` gained the same.
  External pattern matches on these variants must accept the new
  parameter.
- **AST: new `Expr::ArrayHole(@token.Loc)` variant** for elision in
  array literals (`[1,,3]`). Breaks exhaustive matches on `Expr` in
  external consumers.
- **AST: `PropPat` gained `key_lex_form: @token.LexForm` and
  `key_loc: @token.Loc` fields** (PR #99) for destructuring
  pattern-key strict-mode validation.
- **`@interpreter/runtime`: `ArrayData` gained `holes: Map[Int, Unit]`
  and `mut extensible: Bool` fields** (PR #91 + PR #101) — additive,
  but visible on `pub(all) struct ArrayData` field listings.
- **`@interpreter/runtime`: `ModuleLoader::inner` removed.** Marked
  `#deprecated` since v0.2.1; removal completes the standard two-release
  deprecation-then-removal cycle.
- **New `LexForm` enum** in `@token`: `LexNormal`,
  `StringLegacyOctalEscape`, `NumberLegacyOctalInt`,
  `NumberNonOctalDecimalInt`. Used by AST and the early-error walker
  to track strict-mode-relevant literal provenance.
- **`@token: Token` gained a `lex_form: LexForm` field; `Token::new`
  signature gained an optional `lex_form?: LexForm` labeled parameter.**
  The labeled parameter is backward-compatible — existing callers that
  omit it continue to compile.
- **`@interpreter/runtime` additions** (called cross-package by
  `interpreter/stdlib`, so correctly `pub`):
  `validate_function_constructor_params`,
  `Interpreter::validate_block_early_errors`,
  `format_if_js_error` (in `@errors`),
  `name_message_if_js_error` (in `@errors`).
- **Property descriptor refactor (PR #101)**: `PropDescriptor` gained a
  `mut is_accessor : Bool` field; descriptor construction goes through
  the runtime/property authority rather than ad-hoc bag writes at call
  sites.
- **`EvalContainsScan` struct + `scan_eval_contains` fn +
  `EvalContainsScan::new` ctor are private to `@interpreter/runtime`**
  (PR #105 — were briefly `pub(all)` / `pub` in PR #100 but had zero
  cross-package consumers; narrowed before downstream consumers
  could form).

### Tests

- 1227 passing (was 1036 at v0.2.2). The +191 unit tests cover:
  - Strict-mode legacy octal early-error positive/negative cases
    (string escapes, numeric literals, all literal positions and
    strict-mode entry points)
  - Walker visit positions (`YieldExpr`, `SuperCall`, class heritage)
  - Eval `super`/`new.target`/`arguments` early-error positive cases
    plus arrow-parameter-default coverage
  - Leading-zero fractional/exponent numeric literal positive cases
    (`0.5`, `0.1e2`, `01.toString()`) and negative cases (`01.2`,
    `01e2`, `00.5`, `08.1`/`08e2` in strict)
  - Trailing-comma params in named function, generator, and nameless
    function-expression positions; panic tests for `(,)` and `(a,,)`

[0.2.3]: https://github.com/dowdiness/js_engine/releases/tag/v0.2.3

## [0.2.2] — 2026-04-25

Conformance-focused patch release. Closes the three TypedArray
string-key follow-ups queued from the v0.2.1 wide-catch fix, replaces
the IteratorClose direct-bag walk with a [[Get]]-dispatcher call, and
extracts a shared key classifier.

All five queued commits passed CI on `main` before the tag was cut.
Unit tests: **1036 passing** (was 1031 at v0.2.1).

### Fixed

- **TypedArray string-key `"-0"` no longer creates expando properties.**
  Per §7.1.21 CanonicalNumericIndexString, `"-0"` is a canonical numeric
  string but not a valid integer index — element access must be
  intercepted (read returns `undefined`, write is a no-op) rather than
  falling through to ordinary property creation. `NaN`, `Infinity`,
  fractional, and negative canonical strings were already filtered by
  the existing IEEE round-trip check; only `"-0"` escaped.
- **TypedArray `[[Set]]` is now receiver-sensitive (§10.4.5.5,
  §10.4.5.16).** When the receiver differs from the TypedArray itself
  (e.g. `Reflect.set(ta, "0", 7, otherReceiver)`), an in-range index
  now defines on the receiver instead of writing through to the
  underlying buffer; an out-of-range index is a no-op. Three call sites
  in `property.mbt` were updated and consolidated through a new
  `typedarray_set_dispatch` helper.
- **IteratorClose (§7.4.10) routes `"return"` lookup through the
  `[[Get]]` dispatcher** instead of walking the `PropertyBag`
  directly. Accessor `return` getters now run; non-callable inherited
  `return` no longer crashes. (Full GetMethod (§7.3.10) including
  Proxy `get` trap on the iterator itself remains scoped out — Proxy
  iterator end-to-end is a separate engine limitation.)

### Changed

- **Internal:** new `classify_typedarray_string_key` helper in
  `string_utils.mbt` consolidates the three TypedArray indexed-element
  classifier sites in `property.mbt`. Package-private; the `-1`
  canonical-invalid sentinel is an implementation detail.
- **Internal:** `StdlibHooks` gains a `typedarray_is_valid_index`
  field (§10.4.5.18 IsValidIntegerIndex). Additive — existing hook
  constructors are source-compatible.
- Stale Stage-B.2 comments in `property.mbt` refreshed to match the
  current dispatcher surface (cosmetic).

### Tests

- +5 regression tests in `interpreter_test.mbt`: accessor `return`
  getter runs on iterator close, non-callable inherited `return` is a
  no-op, TypedArray `Reflect.set` same-receiver writes through, and
  different-receiver in-range / out-of-range cases.

[0.2.2]: https://github.com/dowdiness/js_engine/releases/tag/v0.2.2

## [0.2.1] — 2026-04-24

Conformance-focused patch release. Adds dispatcher infrastructure
(Stages B.2, C, B.3) that rewires several essential internal methods
through a single seam each, plus TypedArray, IteratorClose, parser, and
method-definition spec fixes.

Classified as `patch` under pre-1.0 conventions: most call sites are
additive, and the few tightened / removed runtime internals (listed
under **Internal API changes** below) had no known downstream consumers
when this release was cut. Review that list before upgrading if you
link against `@interpreter/runtime` directly.

test262 against v0.2.0 (both per-mode, both from CI artifacts; the
v0.2.0 row here is the **post-tag** CI run on `f89898a`, which is the
authoritative baseline per `docs/RELEASING.md` — slightly higher than
the pre-release numbers in the v0.2.0 CHANGELOG due to a mid-release
test262 suite update):

| Mode | v0.2.0 P/E (tip `f89898a`) | v0.2.1 P/E (tip `b225cda`) | Δ |
|---|---|---|---:|
| strict | 86.7% (23,054 / 26,601) | **87.8%** (23,359 / 26,598) | **+305** |
| non-strict | 85.1% (24,467 / 28,766) | **86.2%** (24,809 / 28,767) | **+342** |

CI runs: v0.2.0 baseline [24730849102]; v0.2.1 tip [24885185424].

Unit tests: **1031 passing** (was 978 at v0.2.0).

[24730849102]: https://github.com/dowdiness/js_engine/actions/runs/24730849102
[24885185424]: https://github.com/dowdiness/js_engine/actions/runs/24885185424

### Internal API changes (pre-1.0, no known downstream callers)

- `Environment::has`, `Environment::find_with_object`, and
  `Interpreter::has_property` now raise. The B.3 `[[HasProperty]]`
  dispatcher routes through Proxy traps, which can abrupt-complete; the
  non-raising surface was not spec-faithful.
- `Interpreter::construct_value` gained an optional `new_target?`
  parameter. Existing call sites are source-compatible (default
  `None`).
- `@errors` package: removed 10 convenience raise functions
  (`syntax_error(_msg)`, `type_error(_msg)`, `reference_error(_msg)`,
  `range_error_msg`, `uri_error_msg`, `internal_error_msg`) plus
  `JsError::debug` and `is_js_error`. All were zero-call sites
  (confirmed by exhaustive grep across the monorepo). The
  `@errors → @token` coupling is also gone.
- `ModuleLoader::inner` (previously `#deprecated`) removed from the
  public interface.

### TypedArray numeric-string-index correctness

- Fixed wide-catch anti-pattern at the three TypedArray numeric-index
  branches in `property.mbt` (`get_property`, `set_property`,
  `set_computed_property`). The old `try { parse_double + to_number +
  set_index } catch { _ => () }` absorbed `to_number`'s TypeError, so
  `typedArr[0] = Symbol()` in strict mode silently fell through instead
  of throwing. Only `parse_double`'s raise is caught now; `to_number`
  propagates as the spec requires.
- Added §7.1.21 step-1 `"-0"` canonical-invalid guard. Per spec, `"-0"`
  is a canonical numeric index string but `-0𝔽` is not a valid integer
  index, so `typedArr["-0"]` reads must return `undefined` and writes
  must succeed as no-op (no expando). Previously `ToString(-0) = "0" ≠
  "-0"` misclassified it as non-canonical, leaking into ordinary
  property creation.
- `NaN` / `Infinity` / `-Infinity` / fractional (`"1.5"`) canonical
  strings were already handled correctly by an IEEE inequality check
  (`NaN != NaN`, saturated `Inf.to_int() != Inf`) — empirical testing
  confirmed only `"-0"` needed an explicit guard.
- 7 new whitebox tests in `interpreter/interpreter_test.mbt`.

Two spec gaps deferred as follow-ups: receiver-sensitive TypedArray
write per §10.4.5.16 (`Reflect.set` with a distinct receiver), and a
`classify_typedarray_string_key` helper extraction to dedup the three
classifier sites in `property.mbt`.

### IteratorClose + `new.target` threading (PR #74)

- `IteratorClose` completion handling now follows §7.4.10's throw-vs-
  non-throw branching. For throw completions the original error is
  preserved and any error from `return()` is suppressed; for non-throw
  completions a `return()` that throws propagates, and a `return()`
  that returns a non-Object raises TypeError as the spec requires.
- Three missing close sites fixed in `ForOf` variants (`var_kind=None`,
  pattern binding, expression target) across `env.assign`, pattern
  bind/assign, and all abrupt signals.
- Known scope-out: the `"return"` method lookup in `exec_stmt.mbt`
  still walks object bags / prototypes directly rather than going
  through spec `GetMethod`, so iterators with Proxy-wrapped or accessor
  `return` properties are not covered by this fix.
- `construct_value` threads `new.target` through Proxy `construct` traps,
  Proxy no-trap recursion, `BoundFunc` (per §10.4.1.2), implicit `super()`
  via non-`ClassConstructor`, and `Reflect.construct`. The `SuperCall`
  path in `eval_expr.mbt` now binds `<new.target>` in the super-class
  constructor body to the derived constructor.

### Accessor descriptors in property lookup (PR #73)

- `[[Get]]` walks now return accessor descriptors (getters) correctly
  when the own slot stores `Undefined` as the data-property sentinel;
  previous code returned `Some(Undefined)` immediately and masked
  getters at descriptor-only slots.
- `has_property` no longer invokes getters during `[[HasProperty]]`; it
  uses pure `.contains()` checks (or a bare bag lookup when no
  interpreter is in scope) per §7.3.11.
- Consolidated three copies of the 15-entry ECMAScript
  WhiteSpace+LineTerminator codepoint list into a single canonical
  `is_es_whitespace_cp` helper in `interpreter/runtime`. Lexer's
  Unicode-Space-Separator helper deduped similarly. Net −76/+20 lines.
- Merged `parse_binary` + `parse_octal` into
  `parse_radix_literal(s, base)`.

### Strict reserved words as early errors

- Strict-mode `IdentifierReference`, binding, and assignment-target uses
  of reserved-word identifiers are now rejected by the AST early-error
  pass, covering unreachable branches (e.g.
  `"use strict"; if (false) { static; }`) and destructuring assignment
  targets (e.g. `({x: eval} = obj)`).
- Sloppy-mode `static` as an identifier remains accepted.

### Parser: reserved-word identifiers in permitted positions

- `async`, `static`, `get`, `set`, and other contextual keywords are now
  accepted as identifiers where the grammar permits, fixing
  `language/reserved-words` and `language/future-reserved-words`
  regressions.

### Method definitions correctly non-constructable

- Object-literal and class method-shorthand functions now carry
  `is_method : Bool` on `FuncData` / `FuncDataExt`, so
  `new ({m() {}}).m()` and `new (class { m() {} }).prototype.m()` throw
  TypeError per spec MethodDefinitionEvaluation.
- Method-def functions no longer receive an own `prototype` property
  (spec MethodDefinitionEvaluation explicitly skips MakeConstructor for
  methods).

### Stage B.2 — GetOwnProperty + DefineOwnProperty dispatchers

- Introduced `Interpreter::get_own_property` and
  `Interpreter::define_own_property` so §10.1.5, §10.1.6, §10.4.2.1 /
  §10.4.2.4, and §10.5.5 / §10.5.6 all route through one seam. The
  three B.1 approximations in `define_value_on_receiver` are
  behaviorally retired; a handful of B.2-era comments in `property.mbt`
  referencing "Stage B.2 will replace this" are stale and tracked for
  follow-up cleanup.
- Added `PartialDescriptor` to model ES "attribute-absent vs. default"
  correctly through `Object.defineProperty` and friends.
- Added `ArrayData.length_writable` to gate extensions / truncations on
  frozen arrays per §10.4.2; `Array.prototype.push/pop/shift/unshift`
  fast-path mutators now honor it.
- `to_property_key` (§7.1.19) used consistently by
  `Object.defineProperty`, `Object.defineProperties`, and
  `Reflect.defineProperty`.
- Stdlib simplification: net **−1,501 LoC** (347 additions / 1,848
  deletions) across `builtins_object_descriptors.mbt` and
  `builtins_reflect.mbt` as the dispatcher centralizes descriptor
  validation.

test262 delta against v0.2.0 (CI run [24777653260] on tip `a50d293`,
per-mode; compare with v0.2.0 section below for methodology):

| Mode | v0.2.0 P/E | Post-B.2 P/E | Δ | v0.2.0 P/D | Post-B.2 P/D |
|---|---|---|---:|---|---|
| strict | 86.6% (23,039 / 26,598) | **87.1%** (23,158 / 26,599) | +119 | 51.2% | **51.5%** |
| non-strict | 85.0% (24,452 / 28,769) | **85.4%** (24,571 / 28,763) | +119 | 51.3% | **51.5%** |

[24777653260]: https://github.com/dowdiness/js_engine/actions/runs/24777653260

### Stage C — ArrayData PropertyBag embedding

- Moved array named, symbol, length override, indexed descriptor, and
  prototype override state into `ArrayData.bag`.
- Removed the remaining legacy array property side tables so ordinary
  descriptor APIs and runtime lookup observe the same array property state.
- Preserved internal array slots with non-forgeable symbol ids rather than
  string properties.

### Stage B.3 — HasProperty dispatcher

- Added a key-aware `Interpreter::has_property_key` path shared by `in`,
  `Reflect.has`, Proxy `has`, prototype-chain traversal, arrays, and `with`
  binding lookup.
- Proxy `has` traps now receive the actual property key value, including
  Symbols, and trap-missing Proxy targets recurse through the target's
  `[[HasProperty]]`.
- `with` lookup now propagates Proxy `has` and `@@unscopables` abrupt
  completions instead of treating them as absent bindings.
- Array prototype overrides are now honored by ordinary reads and observable
  through `Object.getPrototypeOf`, `Reflect.getPrototypeOf`, and Proxy
  `getPrototypeOf`.
- Callable objects keep the `Function.prototype` fallback for
  `HasProperty`, preserving inherited `call`, `apply`, and `bind`.

## [0.2.0] — 2026-04-22

400 commits since v0.1.0 (~80 user-facing changes). Themes summarised
below; full list via `git log v0.1.0..v0.2.0`.

### Conformance

test262 (each file now run in both strict and non-strict modes and
reported separately — summing would double-count files):

- **Passed / executed**: 86.6% strict (23,039 / 26,598), 85.0%
  non-strict (24,452 / 28,769). This is the conventional "test262
  pass rate" but excludes ~40% of discovered files skipped for
  unimplemented features (Temporal, class-private, BigInt,
  async-iteration, …).
- **Passed / discovered**: 51.2% strict, 51.3% non-strict. Honest
  spec-coverage figure that counts skipped files as un-passed.

Direct comparison with v0.1.0's 39.4% is misleading: that figure was
single-mode passed / executed under the pre-Phase-24 runner, and
per-mode numbers were not computed then. Absolute passing tests rose
from 9,545 (single-mode) to 23,039 strict + 24,452 non-strict.

Unit tests: **978 passing** (was 507).

### Major capabilities added

- **ES Modules** — `import`/`export` declarations, live bindings, default
  function hoisting, sibling-fixture resolution, module-code test262
  integration.
- **Generator functions** — `function*`, `yield`, `yield*`, iterator
  delegation, `.throw()` / `.return()` protocol, rest parameters in
  generators.
- **Date** — full constructor, prototype methods, static methods, and
  `JSON.stringify` interop.
- **Proxy and Reflect** — 12 of 13 traps dispatched with invariant checks
  (`apply`, `construct`, `defineProperty`, `deleteProperty`, `get`,
  `getPrototypeOf`, `has`, `isExtensible`, `ownKeys`, `preventExtensions`,
  `set`, `setPrototypeOf`); full `Reflect` namespace; Map/Set/Promise
  conformance through proxies. The 13th trap
  (`getOwnPropertyDescriptor`) is not yet dispatched, and several
  `defineProperty` paths bypass the trap — see "Known limitations" below.
- **TypedArray, ArrayBuffer, DataView** — typed array views over buffers.
- **Class public fields** — instance and static fields with strict-mode
  initializers, `defineProperty` trap interaction, and derived-class field
  ordering.
- **`eval()`** — direct vs indirect call-site semantics, scope chain,
  `EvalDeclarationInstantiation`, constructability enforcement, nested
  grouping detection.
- **AggregateError** — used by `Promise.any`.
- **RegExp named capture groups** and `RegExpStringIteratorPrototype`,
  callback-form `String.prototype.replace`.
- **`$262` realm helpers** — `evalScript`, `createRealm`, realm isolation;
  `Function` constructor.
- **Annex B legacy** — function-body hoisting (§B.3.2.1, +82 tests),
  eval-scope hoisting (§B.3.3.3, +67 tests).
- **Module loader interface** — pluggable module resolution
  (`ModuleLoader`).

### Stage A / B / C architecture

- **Stage A** — `interpreter/` package split into `interpreter/runtime/`
  (types + helpers) and `interpreter/stdlib/` (built-ins setup), plus
  `HostEnv` extraction and a four-file split of `builtins_object.mbt`.
- **Stage B.1** — `[[Set]]` dispatcher with receiver threading and
  landing rule (+30 tests). Note: array-receiver landing has a known
  divergence pending Stage B.2 — see "Known limitations" below.
- **Stage C** — `PropertyBag` consolidation: `ObjectData`, `ArrayData`,
  `MapData`, `SetData`, `PromiseData` now share one property
  representation; previous side-table maps retired.

### Spec-correctness sweeps

- §10.2.11 parameter-environment / body-environment split for Ext
  callables (+27 tests); applied in implicit-`super()` constructor path.
- §15.2.5 named-function-expression self-name binding installed on a
  dedicated wrapper environment.
- §19.2.1.3 eval-declared-arguments early error (+58 tests).
- Reflect bundle: Symbol keys, receiver data reads, Map/Set/Promise
  conformance (+18 tests).
- `Error.isError` switched from hardcoded class-name allowlist to a
  per-Environment registry.
- Four pre-Stage-C `TypeError` gates for non-writable / non-extensible /
  getter-only / non-configurable property operations.
- Method-shorthand functions correctly marked non-constructors.
- User-function and bound-function property order: `length` precedes
  `name`, matching the spec.
- `Number.prototype.toString` `length=1`, `undefined` radix defaults to
  10.
- `length=1` restored on timer / microtask built-ins per WHATWG.
- Strict-mode prerequisite bundle: leak fixes, generator validation,
  reserved-word enforcement.
- P0–P4 compliance sweep: error diagnostics, generator methods,
  destructuring defaults, Symbol-keyed object descriptors, function
  property descriptors, `Array` defineProperty targets.
- ES spec evaluation order: callee resolved before arguments.
- Class field invariants, derived-class field ordering, Proxy
  `defineProperty` trap result checking.

### Performance

- Benchmarking foundation (`benchmarks/` package) with dual measurement
  surfaces (`@bench.T` blocks + CLI runner) and a GitHub Actions workflow
  producing weekly CSV snapshots.
- Removed fast-path duplicates for `Array.prototype` iteration methods
  (`forEach`, `map`, `filter`, `find`, `findIndex`, `some`, `every`) so
  prototype semantics are no longer bypassed.

### Breaking changes (pre-1.0, all intentional)

This release breaks substantially more than the original v0.2.0 notes
implied. The Stage A package split (`interpreter/` → `runtime/` +
`stdlib/`) is the largest single source of churn — almost every public
helper or type formerly at `@interpreter` has either moved or been
renamed. See the "Migration from 0.1.0" section below for path-by-path
guidance.

**Lib root** (`pkg.generated.mbti`):

- Removed demo `fib` and `sum` — placeholder scaffolding, unrelated to
  engine functionality.
- `run` / `run_with_event_loop` / `run_module` / `run_modules` gained
  optional `annex_b?` parameter — backward-compatible at call sites.

**`@interpreter` package surface** (Stage A split — heavy churn):

- Public **helpers** that were at `@interpreter` in v0.1.0 — `make_native_func`,
  `setup_builtins`, `regex_*`, `same_value`, `to_number`, `type_of`,
  `well_known_*`, and many others — have moved to `@interpreter/runtime`
  (alias `@runtime`) or `@interpreter/stdlib` (alias `@stdlib`).
- Public **types** that were at `@interpreter` — `ArrayData`, `Callable`,
  `ObjectData`, `PropDescriptor`, `PromiseData`, `Signal`, `SymbolData`,
  and others — are no longer exposed at `@interpreter`. Only
  `Environment`, `Interpreter`, and `Value` remain there as `pub using`
  re-exported aliases. Everything else moved to `@runtime`.
- `JsException` moved to `@runtime.JsException`.
- `make_native_func` signature: positional → labelled (`name~`, `length?`).

**Runtime data model** (`@runtime` consumers — exhaustive matches and
struct constructions need updates):

- `Value` enum gained `Proxy(ProxyData)` variant.
- `Callable` enum: `ClassConstructor` payload restructured into
  `ClassConstructorData` struct; new variant
  `NonConstructableInterpreterCallable`.
- `Signal::BreakSignal` / `ContinueSignal` payloads extended with
  `Value?` for generator-context labeled break/continue.
- `ObjectData` / `ArrayData` / `MapData` / `SetData` / `PromiseData` now
  embed `PropertyBag`; the previous flat `properties` /
  `symbol_properties` / `descriptors` fields are gone.
- `FuncData` / `FuncDataExt` gained `strict`, `has_name_binding`,
  `is_method` fields.

**AST / token / parser** (struct-shape changes — exhaustive matches and
struct construction break):

- `ast.Param` gained `pattern` field (function parameter destructuring).
- `ast.PropPat` gained `computed_key` field.
- `ast.Property` gained `is_method` field (method-shorthand detection).
- `ast.PropKind::Spread` and `ast.UnaryOp::Pos` variants added.
- `ast.StringLit` gained `Bool` payload (template-literal flag).
- `ast.TryCatchStmt` binding type: `String?` → `Pattern?` (catch-clause
  destructuring).
- `ast.ClassExpr` / `ClassDecl` body type:
  `Array[ClassMethod]` → `Array[ClassMember]`.
- `ast.Expr` gained many new variants for generators, async / await,
  tagged templates, `new.target`, `yield`.
- `ast.Stmt` gained variants for generator declarations, async function
  declarations, `with`, ES module declarations (`import` / `export`).
- `token.TokenKind` gained `Yield`, `Import`, `Export`, `From`, `As`
  variants.
- `parser.Parser` struct gained `allow_import_export`, `generator_depth`,
  `async_depth` fields.

### Migration from 0.1.0

If you depended on the `@interpreter` package, most public symbols moved
to two sub-packages:

- `@interpreter/runtime` (alias `@runtime`) — types (`Value`,
  `Interpreter`, `Environment`, `ObjectData`, `ArrayData`, `Callable`, …)
  and low-level helpers (`make_native_func`, `same_value`, `to_number`,
  `type_of`, …).
- `@interpreter/stdlib` (alias `@stdlib`) — built-ins setup
  (`setup_builtins`, regex helpers, Date setup, TypedArray setup, …).

Top-level `@interpreter` now re-exports only `Environment`, `Interpreter`,
and `Value` as aliases (plus the `new_interpreter()` factory function);
anything else must be imported from its new home.

Mechanical migration in `moon.pkg.json`:

```diff
 import {
   "dowdiness/js_engine" @lib,
-  "dowdiness/js_engine/interpreter",
+  "dowdiness/js_engine/interpreter/runtime" @runtime,
+  "dowdiness/js_engine/interpreter/stdlib" @stdlib,
 }
```

Then update qualified paths in source files:

- `@interpreter.make_native_func` → `@runtime.make_native_func`
  (also: signature changed — positional → labelled, `name~` and `length?`)
- `@interpreter.JsException` → `@runtime.JsException`
- `@interpreter.{ArrayData, ObjectData, Callable, Signal, ...}` →
  `@runtime.{ArrayData, ObjectData, Callable, Signal, ...}`
- `@interpreter.setup_builtins` → `@stdlib.setup_builtins`

If you constructed `ObjectData` / `ArrayData` / `MapData` / `SetData` /
`PromiseData` directly with literal field syntax, switch to the
factories or wrap your fields in a `PropertyBag` — the flat field layout
is gone:

```diff
-ObjectData {
-  properties: { ... },
-  symbol_properties: { ... },
-  descriptors: { ... },
-  symbol_descriptors: { ... },
-  prototype: ...,
-  ...
-}
+ObjectData {
+  bag: PropertyBag::new(),  // or populate via the bag
+  prototype: ...,
+  ...
+}
```

### Known limitations at 0.2.0

- **Proxy `getOwnPropertyDescriptor` trap is not dispatched** —
  `Reflect.getOwnPropertyDescriptor` and `Object.getOwnPropertyDescriptor`
  read target data directly rather than going through the proxy handler.
- **`Reflect.defineProperty` and `Object.defineProperty` paths mostly
  bypass the Proxy `defineProperty` trap.** Class-field installation
  does invoke the trap, but the public reflection APIs do not.
- **`[[Set]]` dispatcher: array-receiver landing divergence** is tracked
  for Stage B.2. The receiver threading and general landing rule are
  correct; only the array sub-path is known to diverge.
- **test262 conformance is 86.6% strict / 85.0% non-strict
  passed / executed** (51.2% / 51.3% passed / discovered — ~40% of
  discovered files are skipped for unimplemented features and are
  excluded from the passed / executed figure). See `docs/ROADMAP.md`
  and `docs/supported-features.md` for the per-category breakdown of
  remaining failures, and `docs/agent-todo.md` for the active work
  queue.

### Internal

- Cleared 49 of 50 `moon check` warnings; the remaining one was a
  structural alias collision resolved by renaming the local `bench/`
  package to `benchmarks/`.
- Refreshed test262 reporting to per-mode rates throughout docs.
- CHANGELOG.md introduced (this file); v0.1.0 retrospectively tagged.

## [0.1.0] — 2026-02-06

First published release on mooncakes.io, at commit [`fede44e`]. Minimal
JavaScript tree-walking interpreter written in MoonBit, self-hosting via
the JS target. Reconstructed retrospectively — original development
covered 192 commits between `ba59e1b` and `fede44e`; this section
summarises the end state rather than enumerating individual changes.

### Conformance at release

test262: **9,545 / 24,213 passed (39.4%)** — 25,381 skipped, 14,668
failed, 56 timeouts. These are **single-mode, passed / executed**
figures under the pre-Phase-24 runner (one run per file, strict vs
non-strict not split); not directly comparable with the per-mode
rates reported from v0.2.0 onward. Unit tests: 507 passing on both
WASM-GC and JS targets.

Built up over Phases 1–6L:

- **Phase 1–5** (6,351 passes) — core language, classes, promises,
  iterators, skip-list cleanup, object spread, `new.target`.
- **Phase 6A–6G** (+~2,350) — parser fixes, prototype-chain compliance,
  destructuring in more contexts, tagged templates, object method
  parameters.
- **Phase 6H** (+1,202) — error prototype chain for `instanceof Error`.
- **Phase 6I–6L** (+56) — leading decimal literals, canonical array
  indices, `Number.prototype` `this`-validation, `String.split` limit.

### Capabilities

- Lexer, parser, AST, and tree-walking interpreter over a tagged-union
  `Value` type.
- Classes with constructors, `super`, static members.
- Promises with a full event loop and microtask queue.
- Timer APIs: `setTimeout`, `clearTimeout`, `setInterval`,
  `clearInterval`.
- ES6 collections: `Map`, `Set`, `WeakMap`, `WeakSet`.
- `Symbol` primitive and well-known symbols (`Symbol.iterator`,
  `Symbol.hasInstance`, `Symbol.toPrimitive`, …).
- Iteration protocol via `Symbol.iterator`; `for-of`, `for-in`, and
  destructuring iteration.
- Error class hierarchy: `TypeError`, `RangeError`, `ReferenceError`,
  `SyntaxError`, `URIError`, `EvalError`.
- Unicode coverage for `String.prototype` methods.
- Tagged templates, rest/spread, optional chaining, nullish coalescing.
- `instanceof` with `Symbol.hasInstance`, `Object.setPrototypeOf`,
  `String.raw`.

### Self-hosting

Compiles to JavaScript via `moon build --target js` and runs on Node.js.
Backend-specific argv handling (`.js.mbt` / `.wasm.mbt` / `.wasm-gc.mbt`
files) and Error `toString` fixes landed to make the JS target correct.

### Known limitations at 0.1.0

Drove the post-0.1.0 work in v0.2.0:
`Object.defineProperty`/`defineProperties` (1,350 fails), RegExp (671),
DataView / TypedArray (311), eval-code (205), generator functions (160),
Unicode escapes in identifiers (479). See `docs/ROADMAP.md` at this
release for the full failure breakdown.

[Unreleased]: https://github.com/dowdiness/js_engine/compare/v0.10.0...main
[0.10.0]: https://github.com/dowdiness/js_engine/compare/v0.9.0...v0.10.0
[0.9.0]: https://github.com/dowdiness/js_engine/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/dowdiness/js_engine/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/dowdiness/js_engine/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/dowdiness/js_engine/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/dowdiness/js_engine/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/dowdiness/js_engine/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/dowdiness/js_engine/compare/v0.2.3...v0.3.0
[0.2.3]: https://github.com/dowdiness/js_engine/compare/v0.2.2...v0.2.3
[0.2.2]: https://github.com/dowdiness/js_engine/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/dowdiness/js_engine/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/dowdiness/js_engine/compare/v0.1.0...v0.2.0
[0.1.0]: https://mooncakes.io/docs/dowdiness/js_engine@0.1.0
[`fede44e`]: https://github.com/dowdiness/js_engine/commit/fede44e
