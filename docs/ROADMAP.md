# JS Engine Roadmap

## Current Status

**Test262** — CI run [49114418850](https://github.com/dowdiness/js_engine/actions/runs/49114418850) on tip `37f7170`, 2026-12-13. Each test file is run twice (strict + non-strict); the two are reported separately because summing would double-count files.

| Mode | Discovered | Skipped | Executed | Passed | Failed | Timeouts | Passed / Executed | Passed / Discovered |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| strict | 44,986 | 10,201 | 34,781 | 31,978 | 2,803 | 3 | **91.9%** | 71.1% |
| non-strict | 47,692 | 10,672 | 37,016 | 33,880 | 3,136 | 3 | **91.5%** | 71.0% |

CI regression baseline: `test262-baseline.json` (min 33,780 non-strict / 31,878 strict passed, updated 2026-12-14; currently +100 / +100 above).

_Note: 2 runner error(s) excluded from the Timeouts column; inspect results JSON for details._

To refresh this block, run `make test262-report`; do not copy numbers from
other documentation. For release notes, use `make test262-report
ARGS="--format=changelog"`.

ES2015 specifically: strict **99.1%** P/E (10,047 / 10,137; 161 skipped),
non-strict **99.0%** P/E (10,521 / 10,626; 160 skipped).

**Unit tests**: run `moon test` for the current local count; this page tracks
the checked-in Test262 snapshot.

### How to read these rates

Quote **both** denominators whenever you cite a test262 figure, and always say
which mode you mean.

| Column | What it means | Pitfall |
|---|---|---|
| **Passed / Executed** | The headline rate engines usually quote. Numerator and denominator both exclude skipped files. | Rises mechanically when more tests get skipped, so it is not a reliability signal on its own. A feature whose tests are 100% skipped contributes 0 to this ratio. |
| **Passed / Discovered** | Broader spec-coverage figure. Skipped files count as un-passed, so it only moves when the engine itself improves. | Falls when the test262 suite adds new-edition tests faster than we implement them, even if the engine is unchanged. |

Skips account for most of the gap between the two rates: `Temporal`, `BigInt`,
RegExp Unicode property escapes, iterator helpers, and the remaining entries in
`scripts/test262_skip_metadata.json` (`skip_features`, `skip_flags`, and
147 `skip_path_suffixes`). Implementing a skipped feature narrows the gap between
Passed / Discovered and Passed / Executed — and can temporarily lower Passed /
Executed as newly executed tests begin running.

**Do not sum strict and non-strict figures.** Each file is run in both modes, so
adding them double-counts the underlying test files. See
[TEST262.md](TEST262.md#output-format) for output definitions and
[supported-features.md](supported-features.md) for per-edition pass rates and
skipped features.

---

## What Works Today

- **Pure ECMA-262 embedding API (`dowdiness/js_engine`):** `Agent` (shared Job Queue, `HostHooks`, `ExecutionPolicy`), `Realm` (isolated globals, intrinsics, scripts, and ES modules), opaque `Value` handles with `IntoValue` / `FromValue` and strict JSON conversion, `CallContext`, and structured `EngineError` / `Diagnostic` reporting.
- **Companion host packages:** `dowdiness/js_engine/web_apis` for opt-in `console`, timers (`setTimeout` / `setInterval`), and `queueMicrotask`, and `dowdiness/js_engine/shell` for CLI/harness script loading.
- **Bytecode VM + tree-walking fallback:** eligible activations execute on a verified bytecode VM by default and fall back seamlessly to the tree-walking evaluator for unsupported syntax.
- **Four-target portability:** tested on `native`, `js`, `wasm`, and `wasm-gc` via the standalone [external-consumer module](../integration/external_consumer/).

---

## Active Priorities

1. **Language & Test262 conformance**
   - Close remaining **ES2022** failures (currently 56.3% strict Passed / Executed, ~2,201 failing tests, concentrated around class private/static edge cases).
   - Resolve the 146 path-skipped `for-await-of` async-generator destructuring tests and remaining RegExp edge cases (supplementary-plane `.`, flag getters, subclass forwarding, duplicate named groups).
   - Plan and implement large skipped ECMAScript features (`BigInt`, iterator helpers, `Temporal`) incrementally with skip-list graduation.
2. **Bytecode VM coverage & performance**
   - Expand verified bytecode compilation coverage across remaining language constructs so fewer activations fall back to the tree-walking evaluator.
   - Base any performance optimization on an isolated microbenchmark that reproduces the measured bottleneck (see [development.md](development.md#benchmarks)).
3. **Embedding ergonomics & verification**
   - Keep the public `Agent` / `Realm` / `web_apis` / `shell` guides, runnable examples, and four-target external-consumer tests synchronized with the codebase.

---

## Non-goals

- Browser compatibility, DOM APIs, or full Web Platform implementation.
- Process/memory sandboxing or untrusted-code security isolation.
- Drop-in C/JS API compatibility with V8 or QuickJS.

For design principles and package boundaries, see [design/architecture.md](design/architecture.md).
