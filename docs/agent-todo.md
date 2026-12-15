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

### ES2025 Uint8Array Base64 / Hex methods

`Uint8Array.{fromBase64, fromHex}` and `Uint8Array.prototype.{toBase64, toHex, setFromBase64, setFromHex}` account for the largest remaining executed strict Test262 cluster (60 strict / 60 non-strict failures). Implement per the spec and verify with `make test262-filter FILTER=built-ins/Uint8Array`.

### ES2019 remaining gaps

Close the remaining 19 strict / 19 non-strict ES2019 failures (0 skipped): `Object.fromEntries` (11 failures) and well-formed `JSON.stringify` (8 failures).

### Private elements on non-Object exotic receivers

ES2022 is now 99.4% strict Passed / Executed (31 failures remaining). Most remaining private-element failures involve non-`Object` exotic receivers (`Proxy`, `Array`, `Map`, `Set`, `Promise`).

### Yield delegation

Review the only remaining `skip_path_suffixes` entry, `star-iterable.js`, against
the current iterator result rules. No `for-await-of` paths are skipped.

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
