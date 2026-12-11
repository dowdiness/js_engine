# ECMA-262 API Overhaul Design

## Goal

Replace the overlapping four-model root facade (`Engine`, `Host`/`Session`, `HostedSession`, `Shell` — 137 public symbols) with a single, minimal, greenfield embedding API aligned 1:1 with the ECMAScript (ECMA-262) specification and idiomatic MoonBit (`v1.0.0-rc2`).

## Target Package Boundaries

| Package | Responsibility | Public Surface |
| :--- | :--- | :--- |
| `dowdiness/js_engine` (root) | Pure ECMA-262 embedding facade | `Agent`, `Realm`, `Script`, `Module`, `Value`, `ValueKind`, `CallContext`, `HostHooks`, `ModuleSource`, `RejectionOperation`, `IntoValue`, `FromValue`, `ExecutionPolicy`, `InterruptionHandle`, `EngineError`, `Diagnostic` |
| `dowdiness/js_engine/web_apis` | Optional WHATWG / host standard APIs | `console` (`ConsoleMode`, `ConsoleOutput`), timers (`setTimeout`/`setInterval`, `ScheduledTimer`, `TimerTask`) |
| `dowdiness/js_engine/shell` | CLI and test harness shell host | `Shell`, `ScriptSource`, `ShellError` (`load`, `read`, `readFile`, `runString`, `performance`, `arguments`, `scriptArgs`) |

## Target Root API (`dowdiness/js_engine`)

### Agent & Lifecycle (ECMA-262 §9.5, §9.7)

```moonbit
pub struct Agent { /* private */ }
pub fn Agent::Agent(
  hooks? : &HostHooks,
  policy? : ExecutionPolicy,
  annex_b? : Bool,
) -> Agent
pub fn Agent::create_realm(self : Agent) -> Realm raise EngineError
pub fn Agent::drain_jobs(self : Agent, policy? : ExecutionPolicy) -> Bool raise EngineError
pub fn Agent::has_pending_jobs(self : Agent) -> Bool
pub fn Agent::state(self : Agent) -> AgentState
pub fn Agent::close(self : Agent) -> Unit raise EngineError
```

### Realm, Script & Module (ECMA-262 §9.3, §16.1, §16.2)

```moonbit
pub struct Realm { /* private */ }
pub struct Script { /* private */ }
pub struct Module { /* private */ }

// Symmetric Script & Module lifecycle
pub fn Realm::parse_script(self : Realm, source : String, name? : String) -> Script raise EngineError
pub fn Realm::evaluate_script(self : Realm, script : Script, policy? : ExecutionPolicy) -> Value raise EngineError
pub fn Realm::eval(self : Realm, source : String, name? : String, policy? : ExecutionPolicy) -> Value raise EngineError

pub fn Realm::parse_module(self : Realm, source : String, specifier~ : String) -> Module raise EngineError
pub fn Realm::link_module(self : Realm, mod : Module) -> Unit raise EngineError
pub fn Realm::evaluate_module(self : Realm, mod : Module, policy? : ExecutionPolicy) -> Value raise EngineError
pub fn Realm::module_namespace(self : Realm, mod : Module) -> Value raise EngineError

// Global access & host functions (with operator overloading & cascade support)
pub fn Realm::global_this(self : Realm) -> Value
#alias("_[_]")
pub fn Realm::get(self : Realm, key : String) -> Value raise EngineError
#alias("_[_]=_")
pub fn Realm::set(self : Realm, key : String, value : Value) -> Unit raise EngineError
pub fn Realm::define_function(
  self : Realm,
  name : String,
  f : (CallContext, Array[Value]) -> Value raise,
) -> Unit raise EngineError
```

### Value, Conversions & Operator Overloading (ECMA-262 §6.1)

```moonbit
pub struct Value { /* private: Agent/Realm-bound opaque handle */ }

pub(all) enum ValueKind {
  Undefined
  Null
  Boolean
  Number
  BigInt
  String
  Symbol
  Object
  Function
}

pub(open) trait IntoValue {
  into_value(Self, Realm) -> Value raise EngineError
}

pub(open) trait FromValue {
  from_value(Value) -> Self raise EngineError
}

#alias("_[_]")
pub fn Value::get(self : Value, key : String) -> Value raise EngineError
#alias("_[_]=_")
pub fn Value::set(self : Value, key : String, value : Value) -> Unit raise EngineError
pub fn Value::call(self : Value, args : Array[&IntoValue], this? : Value, policy? : ExecutionPolicy) -> Value raise EngineError
pub fn[R : FromValue] Value::call_as(self : Value, args : Array[&IntoValue], this? : Value, policy? : ExecutionPolicy) -> R raise EngineError
pub fn Value::call_method(self : Value, name : String, args : Array[&IntoValue], policy? : ExecutionPolicy) -> Value raise EngineError
pub fn Value::construct(self : Value, args : Array[&IntoValue], policy? : ExecutionPolicy) -> Value raise EngineError
pub fn Value::strict_equal(self : Value, other : Value) -> Bool
pub fn Value::same_value(self : Value, other : Value) -> Bool
```

Non-raising MoonBit traits (`Add`, `Sub`, `Mul`, `Div`, `Compare`, `Eq`, `Iter`) are intentionally not overloaded on `Value`: JS coercions, Proxy traps, and `Symbol.iterator` can throw JS exceptions or trigger step limits. Raising index operators (`_[_]`, `_[_]=_`) and explicit raising methods (`to_array()`, `own_keys()`) preserve full ECMA-262 error semantics.

### HostHooks (ECMA-262 Host Hooks)

```moonbit
pub(open) trait HostHooks {
  load_imported_module(Self, referrer : String?, specifier : String) -> ModuleSource raise = _
  promise_rejection_tracker(Self, promise : Value, operation : RejectionOperation) -> Unit = _
  ensure_can_compile_strings(Self, realm : Realm) -> Unit raise = _
}
```

### Unified Error Model

```moonbit
pub(all) suberror EngineError {
  ParseFailed(Diagnostic)
  Thrown(Value, Diagnostic)
  Terminated(Error, Diagnostic)
  HostFailed(Error, Diagnostic)
  InvalidState(AgentState, Diagnostic)
  TypeMismatch(expected~ : String, actual~ : ValueKind)
  ForeignValue
  ExpiredCallback
}
```

## Phased Implementation Roadmap

1. **Phase 1 — Extract Non-ECMA-262 Host Layers**:
   - Move `Shell` out of root into `dowdiness/js_engine/shell` (and remove root's `interpreter/stdlib` dependency).
   - Separate WHATWG `console` and timer builtins into `dowdiness/js_engine/web_apis`.
2. **Phase 2 — Internal `Agent` / `Realm` & Job Queue Separation**:
   - Decouple Agent-scoped state (Job Queue, execution stack, `HostHooks`, `ExecutionPolicy`) from Realm-scoped state (`RealmState`, `globalThis`, module registry) inside `interpreter/runtime/`.
   - Unify microtask/job draining into one Job Queue path and make Script/Module preparation symmetric.
3. **Phase 3 — Root Facade Overhaul & Consumer Migration**:
   - Replace `Engine`, `Host`/`Session`, and `HostedSession` with `Agent`, `Realm`, `Script`, `Module`, `Value`, `IntoValue`/`FromValue`, and `HostHooks`.
   - Migrate all consumers (`cmd/main`, `playground/bridge`, `benchmarks`, `example/rule_engine`, `integration/*`) and update architecture audit manifests.
4. **Phase 4 — Documentation & Cleanup**:
   - Refresh `README.md` (including doctests) and embedding guides, and remove all superseded internals.
