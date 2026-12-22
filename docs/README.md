# Documentation

Use this index to find the right `js_engine` document. Code and generated
`.mbti` interfaces are the source of truth; when a doc and the code disagree,
trust the code.

## Embedding & Usage

- [../README.md](../README.md) — project overview, quick start, and supported language summary
- [embedding.md](embedding.md) — embedding guide for `Agent`, `Realm`, `Value`, `HostHooks`, `ExecutionPolicy`, and `web_apis`
- [embedding-benchmarks.md](embedding-benchmarks.md) — four-target startup, interop, memory, and artifact footprint benchmarks
- [supported-features.md](supported-features.md) — Test262 per-edition pass rates and current skip list

## Architecture & Development

- [architecture/overview.md](architecture/overview.md) — execution pipeline, package boundaries, and design principles
- [architecture/candidate-routing.md](architecture/candidate-routing.md) — verified bytecode candidate preparation and routing
- [architecture/embedded-runtime.md](architecture/embedded-runtime.md) — long-term embedded runtime vision
- [architecture/contracts/README.md](architecture/contracts/README.md) — active component invariant contracts
- [adr/](adr/) — architectural decision records
- [development.md](development.md) — maintainer workflow, toolchain setup, benchmarks, and generated files
- [glossary.md](glossary.md) — domain terminology used across the codebase
- [roadmap.md](roadmap.md) — current status, active priorities, and non-goals
- [../AGENTS.md](../AGENTS.md) — MoonBit coding conventions and tooling guide

## Conformance & Releases

- [test262.md](test262.md) — running and filtering the Test262 conformance suite
- [compat-table.md](compat-table.md) — coarse feature-coverage diagnostic (`compat-table`)
- [releasing.md](releasing.md) — release checklist and conformance reporting rules
