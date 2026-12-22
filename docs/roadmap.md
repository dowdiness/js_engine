# JS Engine Roadmap

## Current Status

**Test262** — CI run [50464219819](https://github.com/dowdiness/js_engine/actions/runs/50464219819) on tip `7390f04`, 2026-12-19. Each test file is run twice (strict + non-strict); the two are reported separately because summing would double-count files.

| Mode | Discovered | Skipped | Executed | Passed | Failed | Timeouts | Passed / Executed | Passed / Discovered |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| strict | 44,986 | 10,064 | 34,918 | 34,451 | 467 | 3 | **98.7%** | 76.6% |
| non-strict | 47,692 | 10,527 | 37,161 | 36,371 | 790 | 3 | **97.9%** | 76.3% |

CI regression baseline: `test262-baseline.json` (min 36,271 non-strict / 34,351 strict passed, updated 2026-12-15; currently +100 / +100 above).

_Note: 2 runner error(s) excluded from the Timeouts column; inspect results JSON for details._

To refresh this block, run `make test262-report`; do not copy numbers from
other documentation. For release notes, use `make test262-report
ARGS="--format=changelog"`.

Per-edition highlights (from CI run 50464219819):
- ES2015: strict **99.2%** P/E (10,051 / 10,137; 161 skipped), non-strict **99.0%** P/E (10,525 / 10,626; 160 skipped).
- ES2018: strict **99.8%** P/E (4,125 / 4,135; 590 skipped), non-strict **99.8%** P/E (4,181 / 4,191; 590 skipped).
- ES2022: strict **99.4%** P/E (5,000 / 5,031; 34 skipped), non-strict **99.4%** P/E (5,036 / 5,065; 296 skipped).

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
one `skip_path_suffixes` entry for `star-iterable.js`). No `for-await-of` paths are skipped. Implementing a skipped feature narrows the gap between
Passed / Discovered and Passed / Executed — and can temporarily lower Passed /
Executed as newly executed tests begin running.

**Do not sum strict and non-strict figures.** Each file is run in both modes, so
adding them double-counts the underlying test files. See
[test262.md](test262.md#output-format) for output definitions and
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
   - Implement ES2025 `Uint8Array` Base64/Hex methods (60 strict / 60 non-strict failures, the largest remaining executed strict cluster) and close remaining ES2019 gaps (19 strict / 19 non-strict failures; 0 skipped).
   - Resolve remaining RegExp edge cases (supplementary-plane `.`, flag getters, subclass forwarding, duplicate named groups).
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

For design principles and package boundaries, see [architecture/overview.md](architecture/overview.md).
