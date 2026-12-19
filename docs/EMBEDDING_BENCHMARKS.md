# Embedding Benchmarks & Deployment Footprint

This report measures the cost of embedding `dowdiness/js_engine` into a MoonBit
application across all four MoonBit targets (`native`, `js`, `wasm`, `wasm-gc`):
in-process startup, script loading (parse vs. evaluate), host-guest interop,
a pinned real-world application (Hono 4.12.31), release deployment artifact
size deltas, process startup, and live-`Realm` memory.

Scope: this is an evidence-gathering baseline. Optimization work, cross-engine
rankings, and CI regression thresholds are intentionally deferred until repeated
runs establish comparability and noise floors.

## Run Metadata

- **Date (UTC):** `2026-12-19`
- **Commit:** `9ac38a2` (`9ac38a214c8efd0f11c902984c231138b7125562`)
- **Toolchain:** `moon 0.1.20261207 (454d7df 2026-12-07)`, `moonc v1.0.0-rc2+ca74ebe6d (2026-12-04)`
- **JS Runtime:** Node.js `v18.20.4`
- **Host:** Linux `6.12.105+` (`x86_64`), Intel(R) Xeon(R) Platinum 8481C (2 vCPUs)
- **Build Flags:** `--release`
- **Machine-Readable Report:** [`benchmarks/embedding_benchmark_report.json`](../benchmarks/embedding_benchmark_report.json)

## Reproducing

Run the full four-target timing, artifact-footprint, and memory harness:

```sh
make embedding-benchmark
# Equivalent direct command:
python3 scripts/run_embedding_benchmark.py --output target/embedding_benchmark_report.json
```

For a quick single-target timing check on the JS backend (existing baseline):

```sh
make embedding-baseline
```

### Sampling & Warm-Up Policy

- **Timing (`moon bench --release`):** 10 outer runs (`count=10`) with
  auto-calibrated inner runs for micro/medium workloads; 5 outer runs
  (`count=5`) for 1 MB script loading and cold Hono initialization. Every row
  executes a pre-timing correctness assertion before `@bench.T` calibration and
  warm-up.
- **Process startup & memory:** 10 sequential invocations for median wall-clock
  startup (min/max recorded in JSON) and 5 invocations for median memory.
- **Separation of concerns:** OS/VM process startup is reported separately from
  in-process `Agent`/`Realm` initialization; cold load is separated from
  steady-state calls; `x => x` JSON round-trips isolate data conversion from
  guest logic; `one_shot` and `persistent` rows measure different usage
  envelopes and must not be divided to claim a speedup.

## 1. Existing Usage Baselines

Preserved from `benchmarks/embedding_baseline.mbt`. Do not divide one row by the
other: `one_shot/run_rule` creates a fresh runtime, parses, evaluates, and
formats to string; `persistent/call_json_rule` reuses a loaded `Realm` and
measures one synchronous call plus strict `Json` conversion in both directions.

| Row | `native` | `js` | `wasm` | `wasm-gc` |
|---|---:|---:|---:|---:|
| `embedding/one_shot/run_rule` | 1.25 ms ± 27.09 µs | 2.84 ms ± 559.78 µs | 3.26 ms ± 283.32 µs | 1.04 ms ± 253.83 µs |
| `embedding/persistent/call_json_rule` | 7.58 µs ± 300.88 ns | 7.60 µs ± 221.63 ns | 17.44 µs ± 539.33 ns | 3.50 µs ± 135.87 ns |

## 2. Startup (In-Process Engine Initialization)

Excludes OS or VM process startup (see Section 7 for process startup).

| Row | What it measures | `native` | `js` | `wasm` | `wasm-gc` |
|---|---|---:|---:|---:|---:|
| `embedding/startup/agent_new` | `@js_engine.Agent()` | 67.38 ns ± 3.18 ns | 51.50 ns ± 1.36 ns | 209.93 ns ± 7.07 ns | 29.65 ns ± 0.45 ns |
| `embedding/startup/first_realm` | `Agent()` + first `create_realm()` | 879.74 µs ± 23.41 µs | 1.28 ms ± 173.00 µs | 2.08 ms ± 56.69 µs | 649.69 µs ± 45.80 µs |
| `embedding/startup/additional_realm` | `create_realm()` on existing `Agent` | 897.26 µs ± 21.56 µs | 1.51 ms ± 196.84 µs | 2.06 ms ± 57.21 µs | 672.63 µs ± 36.93 µs |
| `embedding/startup/first_usable_result` | `Agent()` + `create_realm()` + `eval("1 + 2").as_int()` | 942.88 µs ± 54.72 µs | 2.05 ms ± 739.61 µs | 2.24 ms ± 55.12 µs | 670.93 µs ± 46.43 µs |

## 3. Script Loading (Parse vs. Evaluate)

Deterministic pure-ASCII JavaScript IIFE sources constructed to exact byte
lengths: **1 KB (`1,024 B`)**, **100 KB (`102,400 B`)**, and **1 MB
(`1,048,576 B`)**. Each chunk defines and invokes a small arrow closure that
allocates a config object and increments a checksum. `parse_*` times
`Realm::parse_script`; `eval_*` times `Realm::evaluate_script` on the
pre-parsed `Script` handle.

| Row | Exact size | `native` | `js` | `wasm` | `wasm-gc` |
|---|---:|---:|---:|---:|---:|
| `embedding/load/parse_1kb` | 1,024 B | 76.00 µs ± 1.75 µs | 169.31 µs ± 4.68 µs | 297.41 µs ± 8.47 µs | 90.03 µs ± 6.50 µs |
| `embedding/load/eval_1kb` | 1,024 B | 1.93 ms ± 61.13 µs | 4.08 ms ± 519.93 µs | 6.85 ms ± 163.53 µs | 1.48 ms ± 144.01 µs |
| `embedding/load/parse_100kb` | 102,400 B | 8.41 ms ± 262.32 µs | 40.35 ms ± 2.70 ms | 29.34 ms ± 650.94 µs | 14.73 ms ± 795.51 µs |
| `embedding/load/eval_100kb` | 102,400 B | 271.27 ms ± 7.55 ms | 740.61 ms ± 49.32 ms | 681.64 ms ± 14.54 ms | 350.62 ms ± 25.47 ms |
| `embedding/load/parse_1mb` | 1,048,576 B | 125.33 ms ± 12.65 ms | 460.67 ms ± 80.47 ms | 408.17 ms ± 35.06 ms | 301.34 ms ± 53.93 ms |
| `embedding/load/eval_1mb` | 1,048,576 B | 4.48 s ± 41.99 ms | 10.94 s ± 637.85 ms | 10.26 s ± 54.61 ms | 6.44 s ± 338.37 ms |

## 4. Interop (Calls, Host Callbacks, and JSON Round-Trips)

`json_roundtrip_*` invokes a JS identity function (`x => x`) to isolate
`IntoValue for Json` + `Value::to_json()` marshalling overhead from guest
computation. Comparing `json_roundtrip_small` (`115 B`) against
`call_retained_int` and `persistent/call_json_rule` shows how much of a
steady-state rule call is marshalling vs. JS execution.

| Row | Payload / Work | `native` | `js` | `wasm` | `wasm-gc` |
|---|---|---:|---:|---:|---:|
| `embedding/interop/call_retained_int` | `(a, b) => a + b` (`Int32`) | 1.52 µs ± 30.51 ns | 1.28 µs ± 44.47 ns | 3.99 µs ± 71.28 ns | 711.89 ns ± 35.38 ns |
| `embedding/interop/host_callback` | `() => hostAdd(20, 22)` (`define_function`) | 1.96 µs ± 34.18 ns | 1.77 µs ± 59.40 ns | 5.37 µs ± 112.07 ns | 1.04 µs ± 19.05 ns |
| `embedding/interop/json_roundtrip_small` | `x => x` (`115 B`, 1 item) | 3.21 µs ± 57.15 ns | 3.51 µs ± 109.08 ns | 8.70 µs ± 244.80 ns | 1.71 µs ± 37.03 ns |
| `embedding/interop/json_roundtrip_medium` | `x => x` (`3,328 B`, 40 items) | 34.17 µs ± 1.25 µs | 44.90 µs ± 2.99 µs | 101.58 µs ± 2.75 µs | 18.70 µs ± 1.48 µs |
| `embedding/interop/json_roundtrip_large` | `x => x` (`54,109 B`, 640 items) | 515.85 µs ± 14.45 µs | 993.07 µs ± 55.81 µs | 1.47 ms ± 33.88 µs | 452.04 µs ± 26.47 µs |

## 5. Application Workload (Pinned Hono 4.12.31)

Pinned `hono@4.12.31` IIFE bundle (`65,441 B`, SHA-256
`124d47855cb3c634399e04819f8bdeb5da8848b17d989d9099b98bd3e2f16603`, built with
`esbuild 0.27.7 --bundle --format=iife --platform=neutral --target=esnext`) with
minimal `Headers`, `Request`, and `Response` test shims. A Marked workload will
be added once `#571` provides a passing four-target scenario.

| Row | What it measures | `native` | `js` | `wasm` | `wasm-gc` |
|---|---|---:|---:|---:|---:|
| `embedding/app/hono_cold_load` | Fresh `Agent` + `Realm` + shims + 65 KB Hono bundle + route setup | 19.64 ms ± 569.05 µs | 94.17 ms ± 29.64 ms | 46.99 ms ± 912.33 µs | 28.51 ms ± 3.12 ms |
| `embedding/app/hono_request` | Warm `app.request(...)` + `drain_jobs()` + `PromiseState` + `response.text()` | 699.63 µs ± 11.49 µs | 3.05 ms ± 831.07 µs | 2.28 ms ± 50.55 µs | 672.16 µs ± 153.70 µs |

## 6. Deployment Artifact Footprint (`--release`)

Compares two matched standalone MoonBit executables built in `--release` mode:
a minimal app printing `"ok:3"` (no `js_engine` dependency) vs. an embedded app
creating an `Agent` and `Realm` and evaluating `"1 + 2"`.

| Target | Artifact | Minimal (raw) | Embedded (raw) | Delta (raw) | Minimal (gzip -9) | Embedded (gzip -9) | Delta (gzip -9) |
|---|---|---:|---:|---:|---:|---:|---:|
| `native` | `.exe` | 471,664 B (461 KiB) | 5,913,216 B (5.64 MiB) | **+5,441,552 B (+5.19 MiB)** | 191,059 B (187 KiB) | 1,991,711 B (1.90 MiB) | **+1,800,652 B (+1.72 MiB)** |
| `js` | `.js` | 104 B | 11,767,206 B (11.22 MiB) | **+11,767,102 B (+11.22 MiB)** | 96 B | 1,100,403 B (1.05 MiB) | **+1,100,307 B (+1.05 MiB)** |
| `wasm` | `.wasm` | 2,568 B (2.5 KiB) | 2,773,974 B (2.65 MiB) | **+2,771,406 B (+2.64 MiB)** | 1,432 B (1.4 KiB) | 1,073,299 B (1.02 MiB) | **+1,071,867 B (+1.02 MiB)** |
| `wasm-gc` | `.wasm` | 343 B | 2,111,167 B (2.01 MiB) | **+2,110,824 B (+2.01 MiB)** | 301 B | 723,635 B (707 KiB) | **+723,334 B (+706 KiB)** |

## 7. Process Startup & Live-Realm Memory

Measures full process execution (startup + work + exit) and memory across three
matched executables: `minimal` (0 Realms, no `js_engine`), `embedded_1realm`
(1 live `Realm`), and `embedded_10realms` (10 live `Realm`s retained in an
`Array[Realm]`).

| Target | Memory Metric & Method | `minimal` (0 Realms) | `embedded_1realm` (1 Realm) | `embedded_10realms` (10 Realms) | Marginal cost / extra Realm |
|---|---|---:|---:|---:|---:|
| `native` | Startup (median of 10) / Peak RSS via tiny C `wait4()` `ru_maxrss` helper | 0.54 ms / **0.27 MiB** (276 KiB) | 1.77 ms / **4.00 MiB** (4,096 KiB) | 9.97 ms / **11.01 MiB** (11,276 KiB) | ~0.91 ms / **~0.78 MiB** |
| `js` (Node.js `v18.20.4`) | Startup (median of 10) / `process.memoryUsage()` at `beforeExit` (`rss` / `heapUsed`) | 123.14 ms / 14.31 MiB RSS (3.55 MiB heap) | 345.92 ms / 65.77 MiB RSS (32.83 MiB heap) | 452.68 ms / 89.42 MiB RSS (45.12 MiB heap) | ~11.9 ms / **~1.37 MiB heap** (~2.63 MiB RSS) |
| `wasm` | Unavailable on this host | N/A | N/A | N/A | N/A — see note below |
| `wasm-gc` | Unavailable on this host | N/A | N/A | N/A | N/A — see note below |

**Why `wasm` and `wasm-gc` process/memory cells are `N/A`:** No standalone
Wasm/Wasm-GC CLI runtime (such as `wasmtime` or a dedicated browser/Node
instantiation harness for MoonBit's `spectest` imports) is installed on the
measurement host. Measuring via `moon run` would mix MoonBit toolchain startup
and runner overhead into the result and produce misleading numbers.

## Workload Limits & Variation Notes

- **V8 JIT/GC variance on `js` and `wasm-gc`:** Higher relative standard
  deviation on `js` (`hono_cold_load`: ±31%, `hono_request`: ±27%) and
  `wasm-gc` (`one_shot`: ±24%, `hono_request`: ±23%) reflects V8 tiered
  compilation and GC cycles during short outer runs; `native` and `wasm`
  exhibit tighter variance (typically 1–5%).
- **Synthetic 1 MB script structure:** `make_deterministic_script` executes
  ~6,500 short arrow-closure allocations inside one IIFE; real 1 MB bundles
  that mostly define unused functions at load time will spend proportionally
  less time in `eval` relative to `parse` (compare `hono_cold_load` at 65 KB:
  `19.64 ms` on `native` vs. `eval_100kb` at `271.27 ms`).
- **Native artifact size:** The `native` `.exe` is an unstripped release binary
  linked with the MoonBit C runtime and standard library; stripping debug
  symbols reduces raw size further depending on platform toolchain flags.
