# Architecture

> **Status:** principles only. Specific struct names, field names, and internal file paths are intentionally omitted — use `moon ide outline <package>` or `pkg.generated.mbti` for the current API.

## Execution Pipeline

`js_engine` processes JavaScript through four stages:

- **Lexer** (`lexer/`) — source text to tokens
- **Parser** (`parser/`) — tokens to AST via recursive descent with Pratt precedence for expressions
- **Static Semantics** (`static_semantics/`) — early-error checks and declaration-fact analysis
- **Execution** — eligible code runs on a verified bytecode VM (`compiler/`) by default, with automatic fallback to a tree-walking evaluator (`interpreter/runtime/`). There is no JIT.

## Package Boundaries

The public surface and the core engine are organized around clear dependency boundaries:

- **Root ECMAScript Facade (`dowdiness/js_engine`):** exposes the pure ECMA-262 embedding API (`Agent`, `Realm`, `Script`, `Module`, opaque `Value` handles, `HostHooks`, `ExecutionPolicy`, and structured diagnostics).
- **Optional Host Packages (`web_apis/`, `shell/`, `cmd/main/`):** `web_apis/` provides optional WHATWG `console`, timers, and `queueMicrotask` installers on top of a `Realm`; `shell/` provides script-loading and CLI-harness facilities; `cmd/main/` wraps them into the standalone CLI.
- **Internal Engine Split (`interpreter/stdlib/` → `interpreter/runtime/`):** the compiler enforces a one-way dependency from stdlib to runtime. Runtime owns execution, the value model, environments, property descriptors, and host hooks; stdlib registers built-in method dispatch hooks that runtime invokes at well-defined points, preventing circular dependencies. `interpreter/` wires runtime and stdlib together.

This separation lets spec-level invariants (property descriptors, scope resolution, operator semantics) be reasoned about independently of individual built-in methods.

## Design Principles

1. **Pure ECMA-262 core, explicit host capabilities.** An `Agent` owns a shared Job Queue, `HostHooks`, and cooperative execution policy, while each `Realm` owns isolated globals, intrinsics, and modules. Host globals such as `console` and timers are opt-in via `web_apis/` rather than baked into every realm.
2. **Functions are objects.** Callability is an attribute of an object rather than a separate value category, allowing functions to carry arbitrary own properties and custom prototypes as required by the spec.
3. **Exceptions use MoonBit's error channel.** JavaScript `throw` maps to MoonBit `raise`, so `try`/`catch`/`finally` aligns with MoonBit's structured error handling. Unrecoverable internal defects use `abort`, keeping expected runtime errors and engine bugs distinct.
4. **Non-exceptional control flow uses typed signals.** `return`, `break`, and `continue` propagate as control-flow values rather than exceptions, keeping normal loop and function exits separate from error unwinding.
5. **Property descriptor semantics live in one place.** The runtime is the sole authority for `[[DefineOwnProperty]]` invariant checks (writable, configurable, and accessor coherence). Built-ins delegate to shared runtime helpers rather than duplicating checks.
6. **Exotic objects share a uniform property bag.** Ordinary objects, arrays, maps, sets, promises, and other exotic kinds share a common property-storage abstraction covering string keys, symbol keys, and descriptors.
7. **Cooperative execution budgets.** Step limits, stack-depth guards, and interruption handles are enforced at observed execution and job-dispatch boundaries to protect host availability for trusted scripts (not as a security sandbox).

## Value Model

JavaScript values are represented internally as a sum type covering primitives (number, string, boolean, null, undefined, symbol) and object references, where objects carry an algebraic kind distinguishing ordinary objects and exotic variants (arrays, maps, sets, promises, proxies, typed arrays, generators, and others) that have distinct internal methods in the ECMAScript specification. Public embedders interact with values through opaque `Agent`/`Realm`-bound `Value` handles and typed `IntoValue` / `FromValue` conversions.

## Related Documents

- [embedding.md](../embedding.md) — public embedding guide (`Agent`, `Realm`, `Value`, `web_apis`, `shell`)
- [candidate-routing.md](candidate-routing.md) — verified bytecode candidate preparation and routing
- [embedded-runtime.md](embedded-runtime.md) — long-term embedded runtime vision
- [contracts/README.md](contracts/README.md) — active component invariant contracts
- [roadmap.md](../roadmap.md) — current conformance status, active priorities, and non-goals
