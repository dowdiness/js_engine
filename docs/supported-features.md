# Supported Features

This page reports `js_engine`'s current ECMAScript conformance on
[Test262](https://github.com/tc39/test262) and lists the features currently
skipped by the Test262 runner. For active priorities, see
[ROADMAP.md](ROADMAP.md); for instructions on running Test262 locally, see
[TEST262.md](TEST262.md).

Each Test262 file is run in both strict and non-strict modes and reported per
mode. Do **not** sum strict and non-strict counts; that double-counts files.

## Refreshing

Generate updated conformance tables from CI artifacts with:

```bash
make test262-report
make test262-report ARGS="--format=readme"
make test262-report ARGS="--format=changelog"
```

To inspect failures in a specific Test262 category locally, run:

```bash
make test262-filter FILTER=built-ins/Promise
```

---

## Test262 Conformance by Edition

Test262 conformance by edition — CI run [49114418850](https://github.com/dowdiness/js_engine/actions/runs/49114418850), tip `37f7170`, 2026-12-13. P/E = passed ÷ executed (excludes skipped tests). Refresh: `make test262-report ARGS="--format=readme"`.

### strict

| Edition | Discovered | Skipped | Executed | Passed | Failed | Timeout/Err | Passed / Executed | Passed / Discovered |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Pre-ES2015 (baseline) | 13,281 | 0 | 13,279 | 13,106 | 173 | 2 | 98.7% | 98.7% |
| ES2015 | 10,300 | 161 | 10,137 | 10,047 | 90 | 2 | 99.1% | 97.5% |
| ES2016 | 100 | 0 | 100 | 100 | 0 | 0 | 100.0% | 100.0% |
| ES2017 | 736 | 344 | 392 | 392 | 0 | 0 | 100.0% | 53.3% |
| ES2018 | 4,725 | 727 | 3,998 | 3,829 | 169 | 0 | 95.8% | 81.0% |
| ES2019 | 128 | 0 | 128 | 109 | 19 | 0 | 85.2% | 85.2% |
| ES2020 | 1,784 | 1,537 | 247 | 244 | 3 | 0 | 98.8% | 13.7% |
| ES2021 | 468 | 128 | 340 | 332 | 8 | 0 | 97.6% | 70.9% |
| ES2022 | 5,065 | 34 | 5,031 | 2,830 | 2,201 | 0 | 56.3% | 55.9% |
| ES2023 | 254 | 33 | 221 | 218 | 3 | 0 | 98.6% | 85.8% |
| ES2024 | 1,072 | 866 | 206 | 196 | 10 | 0 | 95.1% | 18.3% |
| ES2025 | 1,148 | 779 | 369 | 296 | 73 | 0 | 80.2% | 25.8% |
| Annex B | 365 | 44 | 321 | 273 | 48 | 0 | 85.0% | 74.8% |
| Stage 3 | 5,531 | 5,519 | 12 | 6 | 6 | 0 | 50.0% | 0.1% |
| **Total** | **44,986** | **10,201** | **34,781** | **31,978** | **2,803** | **4** | **91.9%** | **71.1%** |

_Fully-skipped buckets (no tests executed) folded into Total: Unmapped (29)._

### non-strict

| Edition | Discovered | Skipped | Executed | Passed | Failed | Timeout/Err | Passed / Executed | Passed / Discovered |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Pre-ES2015 (baseline) | 13,917 | 0 | 13,915 | 13,667 | 248 | 2 | 98.2% | 98.2% |
| ES2015 | 10,788 | 160 | 10,626 | 10,521 | 105 | 2 | 99.0% | 97.5% |
| ES2016 | 100 | 0 | 100 | 100 | 0 | 0 | 100.0% | 100.0% |
| ES2017 | 775 | 344 | 431 | 431 | 0 | 0 | 100.0% | 55.6% |
| ES2018 | 4,781 | 735 | 4,046 | 3,877 | 169 | 0 | 95.8% | 81.1% |
| ES2019 | 127 | 0 | 127 | 108 | 19 | 0 | 85.0% | 85.0% |
| ES2020 | 1,984 | 1,604 | 380 | 377 | 3 | 0 | 99.2% | 19.0% |
| ES2021 | 444 | 128 | 316 | 308 | 8 | 0 | 97.5% | 69.4% |
| ES2022 | 5,361 | 296 | 5,065 | 2,856 | 2,209 | 0 | 56.4% | 53.3% |
| ES2023 | 277 | 56 | 221 | 218 | 3 | 0 | 98.6% | 78.7% |
| ES2024 | 1,077 | 870 | 207 | 196 | 11 | 0 | 94.7% | 18.2% |
| ES2025 | 1,180 | 813 | 367 | 294 | 73 | 0 | 80.1% | 24.9% |
| Annex B | 1,156 | 44 | 1,112 | 917 | 195 | 0 | 82.5% | 79.3% |
| Stage 3 | 5,696 | 5,593 | 103 | 10 | 93 | 0 | 9.7% | 0.2% |
| **Total** | **47,692** | **10,672** | **37,016** | **33,880** | **3,136** | **4** | **91.5%** | **71.0%** |

_Fully-skipped buckets (no tests executed) folded into Total: Unmapped (29)._

---

## Current Test262 Skip List

Shared skip metadata lives in `scripts/test262_skip_metadata.json` and is
validated by `make test262-validate-skips`. It currently defines:

- **37 feature tags (`skip_features`):**
  - Built-ins & data types: `Atomics`, `BigInt`, `FinalizationRegistry`,
    `Float16Array`, `IsHTMLDDA`, `RegExp.escape`, `ShadowRealm`,
    `SharedArrayBuffer`, `Temporal`, `WeakRef`
  - Modules & syntax: `await-dictionary`, `caller`, `cross-realm`,
    `decorators`, `dynamic-import`, `explicit-resource-management`,
    `for-in-order`, `hashbang`, `immutable-arraybuffer`, `import-attributes`,
    `import.meta`, `intl-normative-optional`, `iterator-helpers`,
    `iterator-sequencing`, `joint-iteration`, `json-modules`,
    `json-parse-with-source`, `source-phase-imports`,
    `source-phase-imports-module-source`, `tail-call-optimization`,
    `top-level-await`
  - RegExp extensions: `regexp-match-indices`, `regexp-modifiers`,
    `regexp-unicode-property-escapes`, `regexp-v-flag`
  - ArrayBuffer extensions: `arraybuffer-transfer`, `resizable-arraybuffer`
- **2 runner flags (`skip_flags`):** `CanBlockIsFalse`, `CanBlockIsTrue`
- **147 path-specific suffixes (`skip_path_suffixes`):** 146
  `for-await-of` async-generator destructuring exceptions and 1 `star-iterable.js`
  spec-draft exception.
