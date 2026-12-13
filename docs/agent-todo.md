# Contributor Task Queue

Self-contained follow-up tasks for `js_engine`.

Before starting a task:

1. Verify the issue reproduces against current `main`.
2. Read the relevant Test262 `info` field and ECMAScript specification algorithm.
3. Land narrow fixes with targeted tests before widening scope.
4. For performance work, write an isolated microbenchmark that reproduces the
   bottleneck before designing an optimization.

---

## Conformance tasks

### ES2022 class & private-member edge cases

ES2022 currently has the largest concentration of executed Test262 failures
(56.3% strict Passed / Executed, ~2,201 failing tests). Run a focused filter
(such as `make test262-filter FILTER=language/statements/class`) to isolate one
spec requirement at a time and add targeted unit tests for each fix.

### Async-generator destructuring in `for await`

`scripts/test262_skip_metadata.json` contains 146 path-specific exceptions for
async-generator destructuring in `for-await-of`. Reproduce one skipped file
locally, inspect its Test262 `info` field and the spec algorithm, land a narrow
fix, and remove matching paths from `skip_path_suffixes` once they pass.

### RegExp gaps

Known remaining RegExp edge cases:

- Supplementary-plane `.` matching without the `u` flag.
- RegExp flag getters called on plain objects.
- `flags` getter property coercion behavior.
- RegExp subclass `exec` / `match` / `replace` forwarding through the prototype
  chain.
- Duplicate named capture groups in disjoint alternatives.

Work one cohort at a time and verify against the exact spec algorithm.

### Algorithmic timeouts

Identify any remaining timeout files from fresh Test262 CI artifacts, reduce
one timeout to an isolated microbenchmark first, and fix the measured path only
if the benchmark reproduces a genuine engine bottleneck. (Test-side workloads
such as `decodeURI` loops or `Function.prototype.toString` intrinsic walks are
not engine bugs.)

---

## Runtime & compiler tasks

### Bytecode VM coverage

Expand verified bytecode lowering and VM execution to remaining AST constructs
and scope/binding edge cases so fewer activations fall back to the tree-walking
evaluator.

### Proxy internal operation forwarding

Known proxy-forwarding gaps:

- `create_list_from_array_like` reads array storage directly in some paths
  instead of forwarding through Proxy traps.
- `unwrap_proxy_target` assumes Object targets and rejects non-Object proxy
  targets.

### Function parameter/body environment edge cases (§10.2.11)

In some parameter-default cases, the runtime collapses `env → varEnv → lexEnv`
into fewer environment records than specified in ECMA-262 §10.2.11. Keep fixes
narrow and test interactions with `arguments`, rest/destructuring parameters,
class constructors, generators, and async functions.

---

## Large / multi-PR projects

These require a design note and phased rollout before implementation:

- `BigInt` value representation, literal parsing, operators, and TypedArray/DataView integration.
- `Temporal`.
- RegExp Unicode property tables (`regexp-unicode-property-escapes`, `regexp-v-flag`).
- Iterator helpers (`iterator-helpers`).
