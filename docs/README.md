# Documentation

Use this index to find the right `js_engine` document. Code is the source of
truth; when a doc and the code disagree, trust the code.

## Using `js_engine`

- [../README.md](../README.md) — project overview, quick start, and supported language summary
- [EMBEDDING.md](EMBEDDING.md) — embedding guide for `Agent`, `Realm`, `Value`, `HostHooks`, and `web_apis`
- [EMBEDDING_BENCHMARKS.md](EMBEDDING_BENCHMARKS.md) — four-target embedding startup, interop, memory, and artifact footprint benchmarks
- [advanced-embedding.md](advanced-embedding.md) — low-level `@interpreter` / `@runtime` host-object cookbook
- [supported-features.md](supported-features.md) — Test262 per-edition pass rates and current skip list

## Contributing & Architecture

- [design/architecture.md](design/architecture.md) — design principles, package boundaries, and value model
- [development.md](development.md) — maintainer workflow, toolchain setup, benchmarks, and generated files
- [GLOSSARY.md](GLOSSARY.md) — domain terminology used across the codebase
- [ROADMAP.md](ROADMAP.md) — current status, active priorities, and non-goals
- [../AGENTS.md](../AGENTS.md) — MoonBit coding conventions and tooling guide

## Conformance & Testing

- [TEST262.md](TEST262.md) — running and filtering the Test262 conformance suite
- [COMPAT_TABLE.md](COMPAT_TABLE.md) — coarse feature-coverage diagnostic (`compat-table`)
- [RELEASING.md](RELEASING.md) — release checklist and conformance reporting rules

## Historical Records

Background design analyses, older architecture notes, and decision records live
in [decisions/](decisions/), [adr/](adr/), [design/](design/), and [research/](research/).
They capture past context rather than onboarding guidance; start with the sections above for current usage and development.
