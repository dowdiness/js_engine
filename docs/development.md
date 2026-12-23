# Development

This document is for repository contributors and maintainers. User-facing setup
and embedding guides live in [README.mbt.md](../README.mbt.md) and
[embedding.md](embedding.md); AI agent conventions live in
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

| Path | Responsibility |
|---|---|
| `src/` (`.`) | Root pure ECMA-262 embedding facade (`Agent`, `Realm`, `Value`, `HostHooks`, `ExecutionPolicy`, `Diagnostic`). |
| `src/web_apis/` | Optional WHATWG `console`, timers (`setTimeout`/`setInterval`), and `queueMicrotask` installers. |
| `src/shell/` | Script-loading and CLI-harness `Shell` host. |
| `src/cmd/main/` | User-facing CLI executable. |
| `src/internal/errors/` | JavaScript error variants and formatting helpers. |
| `src/internal/frontend/{token,lexer,ast,regexp_syntax,parser,static_semantics}/` | Lexer, parser, RegExp syntax, AST, and static semantics. |
| `src/internal/vm/runtime/` | Tree-walking evaluator, value model, environments, property dispatch, modules, job queue state. |
| `src/internal/vm/compiler/` | Default verified bytecode VM, compiler, and candidate routing. |
| `src/internal/vm/{mode,mode_enabled,mode_disabled}/` | Virtual package controlling candidate execution mode overrides. |
| `src/internal/builtins/` | JavaScript built-ins and runtime wiring (`new_interpreter`). |
| `src/internal/benchmarks/` | Benchmark workloads (`workloads/`), benchmark tests, and benchmark CLI. |
| `src/internal/probes/candidate_route/` | Native candidate-route diagnostic probe CLI. |
| `tests/` | External-consumer test module (`harness`, `budget_suite`, `default`, `candidate`, `treewalker`). |
| `tools/` | Maintainer CLI tools (`cmd/test262_*`, `cmd/architecture_*`, `cmd/bench_focus`, `lib/*`). |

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
`non-strict` modes). See [test262.md](test262.md) for full details.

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
- **Embedding usage baselines (`tests/default/embedding_benchmarks_test.mbt`):**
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
  moon run src/internal/probes/candidate_route --target native -- path/to/script.js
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
| `-1..-2` | Array exotic length/prototype override slots | `src/internal/vm/runtime/value.mbt` |
| `-101` | Packed function metadata (realm prototypes, source identity) | `src/internal/vm/runtime/factories.mbt` |
| `-111` | Final realm-stamp traversal marker | `src/internal/builtins/builtins.mbt` |
| `-120..-122` | RegExp original source/flags and constructor slots | `src/internal/builtins/builtins_regex.mbt` |

## Release Workflow

Follow [releasing.md](releasing.md) when cutting a release and publishing to
mooncakes.io.
