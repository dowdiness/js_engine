# Development

This document is for repository contributors and maintainers. User-facing setup
and embedding guides live in [README.mbt.md](../README.mbt.md) and
[EMBEDDING.md](EMBEDDING.md); AI agent conventions live in
[AGENTS.md](../AGENTS.md).

## MoonBit toolchain

Local development and CI use the official stable `latest` channel. Update the
compiler, standard library, and formatter together:

```bash
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s latest
moon version --all
moon update
moon check --target all --deny-warn
moon test --deny-warn
```

Restart your editor after updating so its language server picks up the new
toolchain. Run `bash scripts/test_moonbit_toolchain_contract.sh` after
workflow changes.

## Package Map

Run `scripts/package-overview.sh` for a live package list, or inspect any
package's public API with `moon ide outline <package>` / `pkg.generated.mbti`.

| Package | Responsibility |
|---|---|
| `.` | Root pure ECMA-262 embedding facade (`Agent`, `Realm`, `Value`, `HostHooks`, `Diagnostic`). |
| `web_apis` | Optional WHATWG `console`, timers (`setTimeout`/`setInterval`), and `queueMicrotask` installers. |
| `shell` | Script-loading and CLI-harness `Shell` host. |
| `token` | Token kinds, source locations, and literal provenance tags. |
| `errors` | JavaScript error variants and formatting helpers. |
| `ast` | Public AST node definitions consumed by parser, static semantics, compiler, and runtime. |
| `lexer` | Source text to token stream. |
| `parser` | Token stream to AST. |
| `static_semantics` | Early-error checks and declaration-fact analysis. |
| `compiler` | Default verified bytecode VM, compiler, and candidate routing. |
| `interpreter` | Wiring layer that creates a runtime interpreter with stdlib hooks. |
| `interpreter/runtime` | Tree-walking evaluator, value model, environments, property dispatch, modules, job queue state. |
| `interpreter/stdlib` | JavaScript built-ins and stdlib/runtime hook implementations. |
| `benchmarks` | Benchmark workloads, benchmark tests, and benchmark CLI. |
| `cmd/main` | User-facing CLI executable. |
| `cmd/test262_runner` | Authoritative native Test262 runner. |
| `cmd/report_test262` | CI-artifact conformance report generator. |
| `cmd/test262_analyze`, `cmd/test262_validate_skips`, `cmd/classify_by_edition` | Test262 metadata, skip validation, and edition-classification helpers. |
| `cmd/architecture_*`, `tooling/architecture_*` | Architecture state and boundary audit CLIs and libraries. |
| `cmd/bench_focus` | Native repeated-benchmark helper for lower-noise local timing. |
| `tooling/test262_*`, `tooling/subprocess_helpers` | Shared native tooling libraries for Test262 and subprocess handling. |

## Routine Commands

```bash
moon check
moon test
moon info
moon fmt
moon build
```

Run `moon info && moon fmt` before committing, and review `git diff *.mbti`
for public API changes.

## Focused Stack-Safety Gate

Run the stack-safety suites for one target and profile with:

```bash
make stack-safety-test TARGET=<native|js|wasm|wasm-gc> PROFILE=<debug|release>
```

Both `TARGET` and `PROFILE` are required. CI runs all 8 target/profile
combinations without host stack-size overrides. Validate the Make target,
workflow matrix, and suite wiring with:

```bash
make stack-safety-validate
```

## Test262

The authoritative full-suite workflow is `.github/workflows/test262.yml` (JS
release build evaluated by the native `cmd/test262_runner` across `strict` and
`non-strict` modes). See [TEST262.md](TEST262.md) for full details.

Common commands:

```bash
make test262-quick
make test262-filter FILTER=built-ins/Promise
make test262-report                         # pull tables from latest main CI run
make test262-report ARGS="--format=changelog"
```

After editing `scripts/test262_skip_metadata.json`:

```bash
make test262-validate-skips
make validate-docs-skip-policy
```

## Benchmarks

Benchmark timing is meaningful on the JS target (`wasm` / `wasm-gc` timers
return `0.0` by design). Always reproduce a bottleneck in an isolated
microbenchmark before designing an optimization.

```bash
moon test benchmarks/ --target js
moon run benchmarks --target js -- --list
moon run benchmarks --target js -- --all --csv
```

Useful focused helpers:

- **Repeated low-noise runs (`cmd/bench_focus`):**
  ```bash
  make bench-focus ARGS="--runs 5 --rows isolate/bytecode/property_get,pipeline/bytecode/evaluate"
  ```
- **Embedding usage baselines (`benchmarks/embedding_baseline.mbt`):**
  ```bash
  make embedding-baseline
  ```
  Measures one-shot (`embedding/one_shot/run_rule`) and persistent
  (`embedding/persistent/call_json_rule`) `Agent`/`Realm` workflows separately.
- **Startup subphases (JS target):**
  ```bash
  moon run --target js --release benchmarks -- --startup-phases --csv
  moon run --target js --release benchmarks -- --startup-new-interpreter-subphases --csv
  scripts/startup-hyperfine-decompose.sh --warmup 1 --min-runs 2
  ```
- **Bytecode route inspection (native):**
  ```bash
  moon run cmd/candidate_route_probe --target native -- path/to/script.js
  ```
- **JetStream 3 admission diagnostic:**
  ```bash
  make jetstream3-admission-test
  make jetstream3-admission
  ```

Benchmark-only public hooks in library packages must use a `profile_*` prefix
in `*_profile.mbt` and document that they return measurement data rather than
JavaScript semantics.

## Engine-Private Hidden Symbol IDs

Engine-private metadata uses negative symbol IDs in `PropertyBag` symbol maps.
User and well-known symbols must stay non-negative; traversal code filters out
negative IDs. Reserve IDs in code comments before adding new hidden slots:

| ID range | Purpose | Location |
|---|---|---|
| `-1..-2` | Array exotic length/prototype override slots | `interpreter/runtime/value.mbt` |
| `-3..-5` | Array iterator next-index, iterated-object, kind | `interpreter/runtime/iterators.mbt` |
| `-101` | Packed function metadata (realm prototypes, source identity) | `interpreter/runtime/factories.mbt` |
| `-111` | Final realm-stamp traversal marker | `interpreter/stdlib/builtins.mbt` |
| `-112` | Realm-owned `%ArrayProto_values%` intrinsic cache | `interpreter/runtime/iterators.mbt` |
| `-120..-122` | RegExp original source/flags and constructor slots | `interpreter/stdlib/builtins_regex.mbt` |
| `-123..-128` | RegExp String Iterator internal slots | `interpreter/stdlib/builtins_regex.mbt` |
| `-130..-132` | Map/Set iterator internal slots | `interpreter/stdlib/builtins_map_set.mbt` |

## Release Workflow

Follow [RELEASING.md](RELEASING.md) when cutting a release and publishing to
mooncakes.io.
