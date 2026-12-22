# Architecture Contracts

Active invariant contracts governing execution guardrails, stack-safe activation,
bytecode representation, and receiver dispatch.

- [engine-execution-guardrail-contract.md](engine-execution-guardrail-contract.md) — operation-scoped execution budgets, stack-depth guards, and interruption semantics (enforced by `execution_observation_inventory`).
- [bytecode-execution-representation-contract.md](bytecode-execution-representation-contract.md) — stack bytecode as the sole compiled execution representation.
- [engine-activation-continuation-contract.md](engine-activation-continuation-contract.md) — stack-safe activation and continuation ownership model.
- [executor-neutral-function-activation-contract.md](executor-neutral-function-activation-contract.md) — executor-neutral seam separating function activation from executor-private frames.
- [changing-receiver-activation-dispatch.md](changing-receiver-activation-dispatch.md) — activation dispatch invariants for changing-receiver calls.
- [receiver-call-ownership.md](receiver-call-ownership.md) — closed ownership sum for fixed, changing, and mutual receiver-call families.
- [stack-safety-public-workload-contract.md](stack-safety-public-workload-contract.md) — stack-safe public workload gate scope and evidence ownership.
