# Advanced embedding with js_engine

How to run JavaScript with custom host objects (DOM-style globals, native
methods, and private host state). This guide is for embedders that go beyond
the root `@js_engine` facade described in [EMBEDDING.md](EMBEDDING.md).

Code is the source of truth. If this document and the API disagree, trust the
code and open a docs fix.

## Quick path (recommended)

Create a wired interpreter with `@interpreter.new_interpreter()`, attach host
objects and builtins, parse source with `@parser.parse`, run statements, and
drain the Job Queue:

```moonbit
// Import aliases are up to the host:
//   dowdiness/js_engine/interpreter          → @interpreter
//   dowdiness/js_engine/interpreter/runtime  → @runtime
//   dowdiness/js_engine/parser               → @parser
//   dowdiness/js_engine/errors               → @errors

fn run_with_document(code : String) -> @runtime.Value raise {
  let interp = @interpreter.new_interpreter()
  let object_proto = @runtime.get_obj_proto(
    realm_state=Some(interp.realm_state),
  )

  // Pass realm_state so the method gets %Function.prototype%.
  // def_builtin does NOT stamp callables nested under host objects.
  let query_selector = @runtime.make_method_func(
    name="querySelector",
    length=1,
    realm_state=Some(interp.realm_state),
    fn(_this, args) {
      match args {
        [@runtime.Value::String_(sel), ..] =>
          @runtime.Value::String_("matched:" + sel)
        _ => raise @errors.TypeError(message="querySelector expects a string")
      }
    },
  )

  let document = @runtime.make_host_object(
    name="Document",
    proto=object_proto,
    methods={ "querySelector": query_selector },
  )
  // Global binding only — does not set globalThis.document (see below).
  interp.global.def_builtin("document", document)

  let prog = @parser.parse(code) // parse failures raise a MoonBit Error
  let result = interp.run(prog.stmts)
  // Interpreter::run does not drain Promise jobs automatically.
  interp.drain_jobs()
  result
}

// JS: document.querySelector("h1")  →  "matched:h1"
```

**Why this works:** `new_interpreter()` wires the standard library and
`stdlib_hooks` method dispatch automatically. You only add host bindings
afterward.

**Key details in the example:**

1. **`realm_state=` on every host callable** — omitting it leaves
   `[[Prototype]] == Null` (no `.call` / `.apply` / `instanceof Function`).
2. **Drain jobs** with `interp.drain_jobs()` after `run` if scripts enqueue
   Promise reactions.
3. **`def_builtin` ≠ `globalThis` property** — see [`def_builtin` vs `globalThis`](#def_builtin-vs-globalthis).

## Packages you will import

| Package path | Typical alias | Typical use |
|---|---|---|
| `dowdiness/js_engine/interpreter` | `@interpreter` | `new_interpreter()` |
| `dowdiness/js_engine/interpreter/runtime` | `@runtime` | `Value`, factories, `make_host_object`, host slots, `raise_js_exception`, `get_obj_proto` |
| `dowdiness/js_engine/parser` | `@parser` | `parse` |
| `dowdiness/js_engine/errors` | `@errors` | `TypeError`, `RangeError`, … for native callbacks |
| `dowdiness/js_engine/interpreter/stdlib` | `@stdlib` | Only for the `Interpreter::new` escape hatch |

Use the root `dowdiness/js_engine` facade (`Agent`, `Realm`, `Value`,
`HostHooks`) when you do not need custom host objects or private host slots.

## Choosing a native function factory

All of these return a callable `Value`. Prefer the smallest signature that fits.

| Factory | Callback shape | `realm_state?` | Use when |
|---|---|---|---|
| `make_native_func` | `(Array[Value]) -> Value raise` | yes | Free function / static method; no `this` |
| `make_method_func` | `(Value, Array[Value]) -> Value raise` | yes | Method; needs `this`, not the interpreter |
| `make_interp_method_func` | `(Interpreter, Value, Array[Value]) -> Value raise` | yes | Method that must call back into the engine |
| `make_interp_static_func` | `(Interpreter, Array[Value]) -> Value raise` | **no** | Free/static that needs the interpreter; stamp via top-level `def_builtin` or accept `Null` proto until stamped |
| `make_interp_method_func_with_context` | `(Interpreter, CallContext, Value, Array[Value]) -> Value raise` | **no** | Rare; needs call/construct context |

Optional labelled params where present: `name~`, `length?`, `realm_state?`.

**Rule of thumb:** start with `make_method_func(..., realm_state=Some(interp.realm_state))`
for host methods. Reach for `make_interp_*` only when the callback must use
`Interpreter` APIs.

## Building host objects

### `make_host_object` (preferred)

One call returns a `Value` — no `ObjectData` construction needed. Installs
methods, paired accessors, non-writable/frozen data properties, and embedder
host slots.

```moonbit
let nid_slot = @runtime.HostSlotKey::reserve() // once per slot kind, module init

let slots : Map[@runtime.HostSlotKey, @runtime.Value] = {}
slots[nid_slot] = @runtime.Value::Number(nid.to_double())

let object_proto = @runtime.get_obj_proto(
  realm_state=Some(interp.realm_state),
)
let set_attr = @runtime.make_method_func(
  name="setAttribute",
  length=2,
  realm_state=Some(interp.realm_state),
  fn(_this, _args) { @runtime.Value::Undefined },
)

let el = @runtime.make_host_object(
  name="Element",
  proto=object_proto, // Null = no Object.prototype methods
  methods={ "setAttribute": set_attr },
  accessors={
    "textContent": (Some(text_get), Some(text_set)),
    "nodeType": (Some(node_type_get), None),
  },
  host_slots=slots,
)
```

Notes:

- Default `proto` is `Null`, **not** `%Object.prototype%`. Use
  `@runtime.get_obj_proto(realm_state=Some(interp.realm_state))` when the
  object should inherit ordinary Object methods.
- Accessors are paired `(getter?, setter?)`. Use `None` for an absent side.
  `(None, None)` aborts.
- There is no catch-all writable `properties` map — use `non_writable` /
  `frozen` for rare constant data, or host slots for private identity.
- Same string key across install maps: later step wins. Do not dual-define the
  same name.
- `HostSlotKey` map literals like `{key: value}` do not work for custom keys;
  build with `slots[key] = value`.

### Host slots (private state)

Do **not** stash host bookkeeping in ordinary JS properties. Prefer
`host_slots=` at `make_host_object` time.

Post-hoc access takes `ObjectData`, not `Value`:

```moonbit
match el {
  @runtime.Value::Object(data) => {
    @runtime.set_host_slot(data, nid_slot, @runtime.Value::Number(1.0))
    let _ = @runtime.get_host_slot(data, nid_slot)
  }
  _ => ()
}
```

Slots are invisible to `Object.keys`, `for…in`, and `JSON.stringify`.
`HostSlotKey::reserve` IDs are unique within one loaded runtime package instance
(not per-interpreter isolation).

### Lower-level install helpers

If you already hold `ObjectData`, the same descriptor policies are available as
`install_builtin_method`, `install_builtin_accessor`,
`install_builtin_non_writable`, and `install_builtin_frozen_data`. Prefer
`make_host_object` for new code.

## Errors from native callbacks

Native callbacks use MoonBit `raise`.

### Inside JavaScript

1. **Preferred for typed errors:** `raise @errors.TypeError(message="...")`
   (also `RangeError`, `ReferenceError`, …). At JS `try` / `catch` boundaries
   (and if still uncaught when `Interpreter::run` finishes), these become
   proper JS Error objects (with realm prototypes when available).
2. **Throw an arbitrary JS value:** `@runtime.raise_js_exception(value)`.
3. **`abort` / non-JsError:** not a JS exception — engine defect. Do not use
   `abort` for expected host validation failures.

### On the MoonBit side

`interp.run(...)` does **not** return a thrown JS value. Uncaught JS errors
surface as `@runtime.JsException(Value)`. Catch that at the host boundary;
do not expect a bare `@errors.TypeError` to propagate out of `run`.

Example:

```moonbit
@runtime.make_method_func(
  name="querySelector",
  length=1,
  realm_state=Some(interp.realm_state),
  fn(_this, args) {
    guard args is [@runtime.Value::String_(_), ..] else {
      raise @errors.TypeError(message="Failed to execute 'querySelector'")
    }
    // ...
  },
)
```

## `def_builtin` vs `globalThis`

`interp.global.def_builtin(name, value)` installs a global `var`-style binding
and stamps function realm metadata **only when `value` itself is callable**.
It does **not**:

- stamp callables nested under a host object (pass `realm_state=` when building
  those methods instead)
- mirror the binding onto `globalThis` / the global object

`Interpreter::new` mirrors a fixed list of standard builtins onto
`globalThis` once at construction. Post-hoc host globals like `document` are
visible as bare identifiers (`document.querySelector(...)`) but
`globalThis.document` stays `undefined` unless you also write the property on
`interp.global_this` yourself.

## Job Queue

`Interpreter::run` does **not** drain Promise reaction jobs automatically. After
`run`, call:

```moonbit
interp.drain_jobs()
```

Or use `interp.drain_jobs_observed()` when you want structured job failure
results (`Result[Unit, MicrotaskRunFailure]`). For timers and `console` on top of
the root facade, use `dowdiness/js_engine/web_apis`.

## Custom `setup_builtins` (escape hatch)

Use `Interpreter::new` directly only when you must alter builtin installation
itself (replace a builtin, omit Annex B wiring, omit the test harness, or share
an explicit `AgentState`).

Do **not** confuse `Interpreter::new`'s `setup_builtins` callback with
`@stdlib.setup_builtins` (different signature). Prefer
`@stdlib.setup_builtins_with_realm_state`.

`Interpreter::new` accepts:

```moonbit
annex_b? : Bool
agent? : @runtime.AgentState
setup_builtins? : (@runtime.Environment, @runtime.RealmState, Bool) -> Unit
setup_harness? : (@runtime.Environment, @runtime.Value) -> Unit
stdlib_hooks? : @runtime.StdlibHooks
```

`new_interpreter()` already supplies standard builtins and `stdlib_hooks`, and
accepts `annex_b?`, `agent?`, and `setup_test262_harness?`. If you pass your
own `setup_builtins` to `Interpreter::new`, **you** must install the standard
library (or consciously omit it). `stdlib_hooks` must match the wiring in
`interpreter/wiring.mbt` (`make_stdlib_hooks`). Prefer the **quick path** unless
you have a concrete reason to open `Interpreter::new`.

## Checklist for a new host binding

1. `let interp = @interpreter.new_interpreter()`
2. Build callables with `realm_state=Some(interp.realm_state)` (where the
   factory supports it)
3. Assemble objects with `make_host_object` + realm `proto` + host slots
4. `interp.global.def_builtin("name", value)` (and mirror onto
   `global_this` if needed)
5. `@parser.parse` (MoonBit `Error` on syntax failure) + `interp.run`
6. `interp.drain_jobs()` when queued Promise jobs should run
7. Raise `@errors.TypeError` (etc.) from callbacks; catch `@runtime.JsException`
   around `run` on the MoonBit side

## Related docs

- [design/architecture.md](design/architecture.md) — design principles and package boundaries
- [development.md](development.md) — maintainer workflow
- [../README.mbt.md](../README.mbt.md) — quick start
