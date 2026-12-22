# Documentation

Use this index to find the right `js_engine` document. Code is the source of
truth; when a doc and the code disagree, trust the code.

## Using `js_engine`

- [../README.md](../README.md) — project overview, quick start, and supported language summary
- [embedding.md](embedding.md) — embedding guide for `Agent`, `Realm`, `Value`, `HostHooks`, and `web_apis`
- [embedding-benchmarks.md](embedding-benchmarks.md) — four-target embedding startup, interop, memory, and artifact footprint benchmarks
- [advanced-embedding.md](advanced-embedding.md) — low-level `@interpreter` / `@runtime` host-object cookbook
- [supported-features.md](supported-features.md) — Test262 per-edition pass rates and current skip list

## Contributing & Architecture

- [architecture/overview.md](architecture/overview.md) — design principles, package boundaries, and value model
- [development.md](development.md) — maintainer workflow, toolchain setup, benchmarks, and generated files
- [glossary.md](glossary.md) — domain terminology used across the codebase
- [roadmap.md](roadmap.md) — current status, active priorities, and non-goals
- [../AGENTS.md](../AGENTS.md) — MoonBit coding conventions and tooling guide

## Conformance & Testing

- [test262.md](test262.md) — running and filtering the Test262 conformance suite
- [compat-table.md](compat-table.md) — coarse feature-coverage diagnostic (`compat-table`)
- [releasing.md](releasing.md) — release checklist and conformance reporting rules

## Architecture & Decision Records

Active architecture documents live in [architecture/](architecture/), component
invariant contracts live in [architecture/contracts/](architecture/contracts/),
and architectural decision records live in [adr/](adr/).
