.PHONY: build test cli-shell-test external-consumer-test diago-readiness stack-safety-test stack-safety-validate microtask-graduation-test embedding-baseline embedding-benchmark bench-focus bench-focus-mbt subprocess-helpers-mbt-test architecture-audit architecture-bytecode-semantic-audit architecture-bytecode-ast-audit architecture-bytecode-plan-audit architecture-boundary-audit architecture-boundary-audit-mbt architecture-boundary-audit-mbt-test architecture-state-audit architecture-state-audit-mbt architecture-state-audit-mbt-test execution-observation-inventory execution-observation-inventory-mbt execution-observation-inventory-mbt-test jetstream3-admission jetstream3-admission-test jetstream3-quickjs-probe-test jetstream3-javascriptcore-probe-test jetstream3-v8-probe-test jetstream3-spidermonkey-probe-test jetstream3-source compat-table compat-table-download compat-table-test test262 test262-metadata-test test262-metadata-mbt-test test262-metadata-tools-mbt-test test262-utils-test test262-utils-mbt-test test262-utils-corpus-mbt test262-runner-test test262-runner-mbt-test test262-runner-mbt test262-quick test262-filter test262-analyze test262-analyze-mbt test262-validate-skips test262-validate-skips-mbt test262-classify-by-edition-mbt classify-by-edition-mbt test262-download test262-report test262-report-test test262-report-mbt test262-skip-report test262-feature-gap test262-feature-gap-test validate-docs-skip-policy validate-docs-skip-policy-test unicode-tables unicode-tables-mbt clean

.PHONY: jetstream3-reference-experiment jetstream3-reference-experiment-test

TEST262_COMMIT ?= main
JETSTREAM3_COMMIT ?= $(shell sed -n '1p' scripts/jetstream3_version.txt)
JETSTREAM3_REPOSITORY ?= https://github.com/WebKit/JetStream.git
JETSTREAM3_DIR ?= .cache/jetstream3/$(JETSTREAM3_COMMIT)
JETSTREAM3_RESULTS ?= jetstream3-admission.json
JETSTREAM3_NAVIER_STOKES_RESULTS ?= jetstream3-admission-navier-stokes.json
JETSTREAM3_REFERENCE_EVIDENCE ?= jetstream3-reference-experiment
JETSTREAM3_JSVU_ROOT ?= $(HOME)/.jsvu/engines
JETSTREAM3_TIMEOUT_MS ?= 180000
COMPAT_TABLE_COMMIT ?= $(shell sed -n '1p' scripts/compat_table_version.txt)
COMPAT_TABLE_DIR ?= .cache/compat-table/$(COMPAT_TABLE_COMMIT)
COMPAT_TABLE_ARCHIVE_URL ?= https://api.github.com/repos/compat-table/compat-table/tarball/$(COMPAT_TABLE_COMMIT)
COMPAT_TABLE_RESULTS ?= compat-table-results.json
COMPAT_TABLE_SUMMARY ?= compat-table-summary.md
COMPAT_TABLE_TIMEOUT_MS ?= 5000

# Build the JS engine
build:
	moon build

# Run MoonBit unit tests
test:
	moon test
	bash scripts/test_cli_shell.sh

cli-shell-test:
	bash scripts/test_cli_shell.sh

# Check and test the standalone stable-facade consumer against this checkout.
external-consumer-test: TARGET ?= native
external-consumer-test:
	(cd tests && \
		moon check --deny-warn --target $(TARGET) budget_suite external_consumer external_consumer_candidate external_consumer_treewalker && \
		moon test --deny-warn --target $(TARGET) external_consumer external_consumer_candidate external_consumer_treewalker)

# Run the pinned former-Diago readiness fixture for one explicit target/profile.
# This reproducible check is intentionally not part of the permanent PR gate.
diago-readiness: EXECUTOR ?= treewalker
diago-readiness:
	@test "$(origin TARGET)" = "command line" || { echo "Supply TARGET on the command line" >&2; exit 2; }
	@test "$(origin PROFILE)" = "command line" || { echo "Supply PROFILE on the command line" >&2; exit 2; }
	@case "$(TARGET)" in native|js|wasm|wasm-gc) ;; *) echo "Invalid TARGET: $(TARGET)" >&2; exit 2;; esac
	@case "$(PROFILE)" in debug|release) ;; *) echo "Invalid PROFILE: $(PROFILE)" >&2; exit 2;; esac
	@case "$(EXECUTOR)" in treewalker|candidate) ;; *) echo "Invalid EXECUTOR: $(EXECUTOR)" >&2; exit 2;; esac
	cd workloads && timeout 900s moon test --deny-warn \
		--target "$(TARGET)" $(if $(filter release,$(PROFILE)),--release) \
		$(if $(filter candidate,$(EXECUTOR)),diago/candidate,diago)

# Run only the permanent stack-safety gate for one target and profile.
# TARGET and PROFILE must be supplied explicitly; CI invokes both profiles for
# native, js, wasm, and wasm-gc without host stack overrides.
stack-safety-test:
	@if [ "$(origin TARGET)" != "command line" ]; then \
		echo "TARGET must be supplied on the stack-safety-test command line" >&2; \
		exit 2; \
	fi; \
	if [ "$(origin PROFILE)" != "command line" ]; then \
		echo "PROFILE must be supplied on the stack-safety-test command line" >&2; \
		exit 2; \
	fi; \
	case "$(TARGET)" in \
		native|js|wasm|wasm-gc) ;; \
		*) echo "TARGET must be native, js, wasm, or wasm-gc (got $(TARGET))" >&2; exit 2;; \
	esac; \
	case "$(PROFILE)" in \
		debug) release=;; \
		release) release=--release;; \
		*) echo "PROFILE must be debug or release (got $(PROFILE))" >&2; exit 2;; \
	esac; \
	moon test --target "$(TARGET)" $$release \
		interpreter/stack_safety_test.mbt \
		interpreter/runtime/activation_dispatch_stack_safety_wbtest.mbt \
		interpreter/runtime/activation_dispatch_numeric_activation_wbtest.mbt \
		interpreter/runtime/execution_control_dispatch_wbtest.mbt && \
	(cd tests && \
		moon check --deny-warn --target "$(TARGET)" budget_suite external_consumer external_consumer_candidate && \
		moon test --target "$(TARGET)" $$release external_consumer_candidate/repeat_guardrail_test.mbt external_consumer/stack_safety_test.mbt external_consumer/bounded_eval_test.mbt external_consumer/bounded_call_json_test.mbt external_consumer/repeat_guardrail_test.mbt)

# Check the permanent gate's source, Make, and workflow contract.
stack-safety-validate:
	bash scripts/test_stack_safety_gate.sh

# Run only the permanent microtask-drain Bytecode graduation gate for one
# explicit target and profile.
microtask-graduation-test:
	@if [ "$(origin TARGET)" != "command line" ]; then \
		echo "TARGET must be supplied on the microtask-graduation-test command line" >&2; \
		exit 2; \
	fi; \
	if [ "$(origin PROFILE)" != "command line" ]; then \
		echo "PROFILE must be supplied on the microtask-graduation-test command line" >&2; \
		exit 2; \
	fi; \
	case "$(TARGET)" in \
		native|js|wasm|wasm-gc) ;; \
		*) echo "TARGET must be native, js, wasm, or wasm-gc (got $(TARGET))" >&2; exit 2;; \
	esac; \
	case "$(PROFILE)" in \
		debug) release=;; \
		release) release=--release;; \
		*) echo "PROFILE must be debug or release (got $(PROFILE))" >&2; exit 2;; \
	esac; \
	moon test --target "$(TARGET)" $$release \
		compiler/promise_microtasks_wbtest.mbt

# Reproduce the stable embedding usage baselines with recorded run metadata.
embedding-baseline:
	@echo "MoonBit: $$(moon version 2>&1 | head -n 1)"
	@echo "Target: js"
	@echo "Mode: release"
	@echo "Sampling: 10 outer runs, auto-calibrated inner runs"
	cd tests && moon bench \
		-p dowdiness/js_engine_tests/external_consumer \
		-f embedding_benchmarks_test.mbt \
		-i 0-2 \
		--target js \
		--release

# Reproduce the full four-target embedding benchmark, artifact footprint, and memory report.
embedding-benchmark:
	python3 scripts/run_embedding_benchmark.py --output target/embedding_benchmark_report.json --markdown target/embedding-benchmarks.md

# Ensure the native core bundle exists (required for `moon build --target native`).
# Runs `moon bundle` on the installed core library, which links individual .core
# files into bundle/core.core. Idempotent — fast skips when already up to date.
# Needed after `moon clean` or a toolchain upgrade.
native-core-bundle:
	cd ~/.moon/lib/core && moon bundle --target native

# MoonBit subprocess helper tests.
subprocess-helpers-mbt-test: native-core-bundle
	(cd tools && moon test --target native lib/subprocess_helpers)

# MoonBit native is authoritative.
bench-focus: subprocess-helpers-mbt-test
	(cd tools && moon build --target native cmd/bench_focus)
	./tools/_build/native/debug/build/cmd/bench_focus/bench_focus.exe $(ARGS)

bench-focus-mbt: subprocess-helpers-mbt-test
	(cd tools && moon build --target native cmd/bench_focus)
	@if [ -n "$(ARGS)" ]; then \
		./tools/_build/native/debug/build/cmd/bench_focus/bench_focus.exe $(ARGS); \
	else \
		echo "built tools/cmd/bench_focus (pass ARGS='--runs 1 ...' to run)"; \
	fi

# Runs the MoonBit architecture state audit.
architecture-state-audit: architecture-state-audit-mbt

architecture-state-audit-mbt: architecture-state-audit-mbt-test
	(cd tools && moon build --target native cmd/architecture_state_audit)
	./tools/_build/native/debug/build/cmd/architecture_state_audit/architecture_state_audit.exe --root .

architecture-state-audit-mbt-test:
	(cd tools && moon test --target native lib/architecture_state_audit)

# Runs the Stage 0 architecture guardrails.
architecture-audit: architecture-state-audit architecture-boundary-audit architecture-bytecode-semantic-audit architecture-bytecode-ast-audit architecture-bytecode-plan-audit architecture-bytecode-continuation-audit

# Guards the resolved compiler/runtime call graph for the bytecode activation lifecycle.
architecture-bytecode-semantic-audit:
	python3 scripts/audit_bytecode_vm_semantic_edges.py --root . --self-test

# Rejects typed executable AST access from the bytecode VM, including aliases.
architecture-bytecode-ast-audit:
	python3 scripts/audit_bytecode_vm_ast_boundary.py --root . --self-test

# Keeps the verified destructuring plan opaque outside the runtime package.
architecture-bytecode-plan-audit:
	python3 scripts/audit_destructuring_plan_interface.py

# Keeps bytecode continuation publication and consumption single-owner.
architecture-bytecode-continuation-audit:
	python3 scripts/audit_bytecode_continuation_ownership.py --root . --self-test

# Runs the MoonBit architecture import-boundary and representation-access audit.
architecture-boundary-audit: architecture-boundary-audit-mbt

architecture-boundary-audit-mbt: architecture-boundary-audit-mbt-test
	(cd tools && moon build --target native cmd/architecture_boundary_audit)
	./tools/_build/native/debug/build/cmd/architecture_boundary_audit/architecture_boundary_audit.exe --root .
	python3 scripts/audit_runtime_representation_access.py --root . --self-test

architecture-boundary-audit-mbt-test:
	(cd tools && moon test --target native lib/architecture_boundary_audit)

# Validate the checked-in Stage 4 execution observation inventory.
execution-observation-inventory: execution-observation-inventory-mbt

execution-observation-inventory-mbt: execution-observation-inventory-mbt-test
	(cd tools && moon build --target native cmd/execution_observation_inventory)
	./tools/_build/native/debug/build/cmd/execution_observation_inventory/execution_observation_inventory.exe --root .

execution-observation-inventory-mbt-test:
	(cd tools && moon test --target native lib/execution_observation_inventory)

# Acquire only the official runner files needed by the admitted JetStream 3
# workloads. The git object identity is checked before the cache becomes visible,
# so a partial or mismatched checkout is never reused.
jetstream3-source:
	@set -eu; \
	required_files="cli.js JetStreamDriver.js utils/shell-config.js utils/params.js Octane/raytrace.js Octane/navier-stokes.js LICENSE"; \
	if [ -d "$(JETSTREAM3_DIR)/.git" ]; then \
		actual=$$(git -C "$(JETSTREAM3_DIR)" rev-parse HEAD); \
		if [ "$$actual" != "$(JETSTREAM3_COMMIT)" ]; then \
			echo "JetStream cache revision mismatch: expected $(JETSTREAM3_COMMIT), got $$actual" >&2; \
			exit 1; \
		fi; \
		if [ -n "$$(git -C "$(JETSTREAM3_DIR)" status --porcelain --untracked-files=all)" ]; then \
			echo "JetStream cache has local modifications: $(JETSTREAM3_DIR)" >&2; \
			exit 1; \
		fi; \
		for required in $$required_files; do \
			if [ ! -f "$(JETSTREAM3_DIR)/$$required" ]; then \
				echo "JetStream cache is missing $$required" >&2; \
				exit 1; \
			fi; \
		done; \
		echo "JetStream 3 source already present ($(JETSTREAM3_COMMIT))."; \
		exit 0; \
	fi; \
	if [ -e "$(JETSTREAM3_DIR)" ]; then \
		echo "JetStream cache path exists but is not a git checkout: $(JETSTREAM3_DIR)" >&2; \
		exit 1; \
	fi; \
	tmp_root=$$(mktemp -d "$${TMPDIR:-/tmp}/jetstream3.XXXXXX"); \
	cleanup() { rm -rf "$$tmp_root"; }; \
	trap cleanup EXIT; \
	trap 'exit 1' HUP INT TERM; \
	git -C "$$tmp_root" init --quiet checkout; \
	git -C "$$tmp_root/checkout" remote add origin "$(JETSTREAM3_REPOSITORY)"; \
	git -C "$$tmp_root/checkout" sparse-checkout init --no-cone; \
	git -C "$$tmp_root/checkout" sparse-checkout set --no-cone $$required_files; \
	git -C "$$tmp_root/checkout" fetch --quiet --depth=1 --filter=blob:none origin "$(JETSTREAM3_COMMIT)"; \
	git -C "$$tmp_root/checkout" checkout --quiet --detach FETCH_HEAD; \
	actual=$$(git -C "$$tmp_root/checkout" rev-parse HEAD); \
	if [ "$$actual" != "$(JETSTREAM3_COMMIT)" ]; then \
		echo "JetStream revision mismatch: expected $(JETSTREAM3_COMMIT), got $$actual" >&2; \
		exit 1; \
	fi; \
	for required in $$required_files; do \
		if [ ! -f "$$tmp_root/checkout/$$required" ]; then \
			echo "JetStream checkout is missing $$required" >&2; \
			exit 1; \
		fi; \
	done; \
	mkdir -p "$$(dirname "$(JETSTREAM3_DIR)")"; \
	mv "$$tmp_root/checkout" "$(JETSTREAM3_DIR)"; \
	echo "JetStream 3 source acquired ($(JETSTREAM3_COMMIT))."

# Deterministic contract tests use local fake repositories and process results;
# they never access the network or execute the real benchmark.
jetstream3-admission-test:
	node --test scripts/test_jetstream3_admission.js
	bash scripts/test_jetstream3_source.sh

# Deterministic validation for the pinned QuickJS-ng probe specification and
# report. Real third-party engine execution remains manual and isolated in CI.
jetstream3-quickjs-probe-test:
	node --test scripts/test_jetstream3_quickjs_probe.js

# Deterministic validation for the pinned JavaScriptCore probe specification.
# Real third-party engine execution remains manual and isolated in CI.
jetstream3-javascriptcore-probe-test:
	node --test scripts/test_jetstream3_javascriptcore_probe.js

# Deterministic validation for the pinned V8 probe specification.
# Real third-party engine execution remains manual and isolated in CI.
jetstream3-v8-probe-test:
	node --test scripts/test_jetstream3_v8_probe.js

# Deterministic validation for the pinned SpiderMonkey probe specification.
jetstream3-spidermonkey-probe-test:
	node --test scripts/test_jetstream3_spidermonkey_probe.js

# Deterministic contract for the private cross-engine feasibility experiment.
jetstream3-reference-experiment-test:
	node --test scripts/test_jetstream3_reference_experiment.js

# Measurement-only experiment. The workflow acquires the pinned jsvu payloads;
# this target builds js_engine once and retains both mirrored passes as evidence.
jetstream3-reference-experiment: jetstream3-reference-experiment-test jetstream3-source native-core-bundle
	moon build --target native --release cmd/main
	node scripts/jetstream3_reference_experiment.js \
		--jetstream "$(JETSTREAM3_DIR)" \
		--engine ./_build/native/release/build/cmd/main/main.exe \
		--engine-commit "$$(git rev-parse HEAD)" \
		--engine-tree-state "$$(test -z "$$(git status --porcelain)" && echo clean || echo dirty)" \
		--jsvu-root "$(JETSTREAM3_JSVU_ROOT)" \
		--output-dir "$(JETSTREAM3_REFERENCE_EVIDENCE)"

# Compatibility diagnostic only. A not-admitted workload is recorded in the
# JSON artifact without failing this target; acquisition or runner
# infrastructure failures still fail it.
jetstream3-admission: jetstream3-admission-test jetstream3-source native-core-bundle
	moon build --target native --release cmd/main
	node scripts/jetstream3_admission.js \
		--jetstream "$(JETSTREAM3_DIR)" \
		--jetstream-commit "$(JETSTREAM3_COMMIT)" \
		--engine ./_build/native/release/build/cmd/main/main.exe \
		--engine-commit "$$(git rev-parse HEAD)" \
		--engine-tree-state "$$(test -z "$$(git status --porcelain)" && echo clean || echo dirty)" \
		--timeout-ms "$(JETSTREAM3_TIMEOUT_MS)" \
		--output "$(JETSTREAM3_RESULTS)"
	node scripts/jetstream3_admission.js \
		--jetstream "$(JETSTREAM3_DIR)" \
		--jetstream-commit "$(JETSTREAM3_COMMIT)" \
		--engine ./_build/native/release/build/cmd/main/main.exe \
		--engine-commit "$$(git rev-parse HEAD)" \
		--engine-tree-state "$$(test -z "$$(git status --porcelain)" && echo clean || echo dirty)" \
		--workload navier-stokes \
		--timeout-ms "$(JETSTREAM3_TIMEOUT_MS)" \
		--output "$(JETSTREAM3_NAVIER_STOKES_RESULTS)"

# Download the pinned compat-table data set. The path includes the commit, so a
# revision bump never reuses stale data from an older checkout.
compat-table-download:
	@set -eu; \
	if [ ! -f "$(COMPAT_TABLE_DIR)/.complete" ]; then \
		echo "Downloading compat-table ($(COMPAT_TABLE_COMMIT))..."; \
		tmp_root=$$(mktemp -d "$${TMPDIR:-/tmp}/compat-table.XXXXXX"); \
		cleanup() { rm -rf "$$tmp_root"; }; \
		trap cleanup EXIT; \
		trap 'exit 1' HUP INT TERM; \
		mkdir -p "$$tmp_root/extract"; \
		curl -fsSL -L "$(COMPAT_TABLE_ARCHIVE_URL)" -o "$$tmp_root/archive.tar.gz"; \
		tar -xzf "$$tmp_root/archive.tar.gz" -C "$$tmp_root/extract" --strip-components=1; \
		for required in data-common.json data-es5.js data-es6.js data-es2016plus.js test-utils/testHelpers.js LICENSE; do \
			if [ ! -f "$$tmp_root/extract/$$required" ]; then \
				echo "compat-table archive is missing $$required" >&2; \
				exit 1; \
			fi; \
		done; \
		mkdir -p "$(COMPAT_TABLE_DIR)"; \
		cp -a "$$tmp_root/extract/." "$(COMPAT_TABLE_DIR)/"; \
		touch "$(COMPAT_TABLE_DIR)/.complete"; \
		echo "compat-table downloaded."; \
	else \
		echo "compat-table already present ($(COMPAT_TABLE_COMMIT))."; \
	fi

# Fast deterministic tests for extraction, scoring, Annex B routing, and report output.
compat-table-test:
	node scripts/test_compat_table_runner.js
	bash scripts/test_compat_table_download.sh

# Run feature-coverage diagnostics. Expected feature failures are report data;
# only runner/infrastructure failures make this target fail.
compat-table: compat-table-test compat-table-download native-core-bundle
	moon build --target native --release cmd/main
	node scripts/compat_table_runner.js \
		--compat-table "$(COMPAT_TABLE_DIR)" \
		--compat-table-commit "$(COMPAT_TABLE_COMMIT)" \
		--engine ./_build/native/release/build/cmd/main/main.exe \
		--engine-commit "$$(git rev-parse HEAD)" \
		--timeout-ms "$(COMPAT_TABLE_TIMEOUT_MS)" \
		--output "$(COMPAT_TABLE_RESULTS)" \
		--markdown "$(COMPAT_TABLE_SUMMARY)" \
		$(COMPAT_TABLE_ARGS)

# Download the Test262 test suite
test262-download:
	@if [ ! -d "test262/test" ]; then \
		echo "Downloading Test262 ($(TEST262_COMMIT))..."; \
		curl -fsSL -L "https://api.github.com/repos/tc39/test262/tarball/$(TEST262_COMMIT)" -o /tmp/test262.tar.gz; \
		mkdir -p test262; \
		tar -xzf /tmp/test262.tar.gz -C test262 --strip-components=1; \
		echo "Test262 downloaded."; \
	else \
		echo "Test262 already present."; \
	fi

# Shared Test262 metadata tests.
test262-metadata-test: test262-metadata-mbt-test test262-metadata-tools-mbt-test

test262-metadata-mbt-test:
	(cd tools && moon test --target native lib/test262_metadata)

test262-metadata-tools-mbt-test:
	(cd tools && moon test --target native lib/test262_metadata_tools)

# Shared Test262 frontmatter utility tests.
test262-utils-test: test262-utils-mbt-test

test262-utils-mbt-test:
	(cd tools && moon test --target native lib/test262_utils)

test262-utils-corpus-mbt:
	(cd tools && moon build --target native cmd/test262_utils_corpus)

# Unit tests for the MoonBit runner with a curated real-Test262 parity slice.
test262-runner-test: test262-download test262-runner-mbt-test

test262-runner-mbt-test:
	(cd tools && moon test --target native lib/test262_runner)

# Build/run the authoritative MoonBit async Test262 runner.
# Pass ARGS="--mode strict --count 10 ..." to run it.
test262-runner-mbt: test262-runner-mbt-test
	(cd tools && moon build --target native cmd/test262_runner)
	@if [ -n "$(ARGS)" ]; then \
		./tools/_build/native/debug/build/cmd/test262_runner/test262_runner.exe $(ARGS); \
	else \
		echo "built tools/cmd/test262_runner (pass ARGS='--count 10 ...' to run)"; \
	fi

# Run the full Test262 conformance suite (MoonBit native authoritative).
test262: build test262-download
	(cd tools && moon build --target native cmd/test262_runner)
	./tools/_build/native/debug/build/cmd/test262_runner/test262_runner.exe \
		--engine "moon run cmd/main -- -e" \
		--test262 ./test262 \
		--output test262-results.json

# Run a quick subset of Test262 (language/literals only).
test262-quick: build test262-download
	(cd tools && moon build --target native cmd/test262_runner)
	./tools/_build/native/debug/build/cmd/test262_runner/test262_runner.exe \
		--engine "moon run cmd/main -- -e" \
		--test262 ./test262 \
		--filter "language/literals" \
		--timeout 120 \
		--output test262-results.json \
		--verbose

# Run Test262 for a specific category (e.g., make test262-filter FILTER=language/expressions).
test262-filter: build test262-download
	(cd tools && moon build --target native cmd/test262_runner)
	./tools/_build/native/debug/build/cmd/test262_runner/test262_runner.exe \
		--engine "moon run cmd/main -- -e" \
		--test262 ./test262 \
		--filter "$(FILTER)" \
		--timeout 120 \
		--output test262-results.json \
		--verbose

# Runs the MoonBit static metadata analysis (no engine build required).
test262-analyze: test262-download test262-metadata-tools-mbt-test
	(cd tools && moon build --target native cmd/test262_analyze)
	./tools/_build/native/debug/build/cmd/test262_analyze/test262_analyze.exe \
		--test262 ./test262 \
		--output test262-analysis.json

test262-analyze-mbt: test262-download test262-metadata-tools-mbt-test
	(cd tools && moon build --target native cmd/test262_analyze)
	./tools/_build/native/debug/build/cmd/test262_analyze/test262_analyze.exe \
		--test262 ./test262 \
		--output test262-analysis.moonbit-shadow.json

# Check that shared skip metadata still matches the checked-out Test262 suite.
# This does not run tests or produce conformance numbers.
test262-validate-skips: test262-validate-skips-mbt

test262-validate-skips-mbt: test262-download test262-metadata-tools-mbt-test
	(cd tools && moon build --target native cmd/test262_validate_skips)
	./tools/_build/native/debug/build/cmd/test262_validate_skips/test262_validate_skips.exe \
		--test262 ./test262

# Build/run the MoonBit shadow edition classifier over existing result artifacts.
# Pass ARGS="[--test262-root .] result.json ..." to run it; this never runs the engine.
test262-classify-by-edition-mbt: test262-metadata-tools-mbt-test
	(cd tools && moon build --target native cmd/classify_by_edition)
	@if [ -n "$(ARGS)" ]; then \
		./tools/_build/native/debug/build/cmd/classify_by_edition/classify_by_edition.exe $(ARGS); \
	else \
		echo "built tools/cmd/classify_by_edition (pass ARGS='result.json ...' to run)"; \
	fi

classify-by-edition-mbt: test262-classify-by-edition-mbt

# Download the latest Test262 CI results and print a paste-ready report.
# Pass ARGS="..." to forward flags, e.g. make test262-report ARGS="--run 24730849102"
test262-report-test: subprocess-helpers-mbt-test

# MoonBit native is authoritative. Builds classify_by_edition for --with-editions.
test262-report: subprocess-helpers-mbt-test
	(cd tools && moon build --target native cmd/report_test262)
	(cd tools && moon build --target native cmd/classify_by_edition)
	./tools/_build/native/debug/build/cmd/report_test262/report_test262.exe --with-editions $(ARGS)

test262-report-mbt: subprocess-helpers-mbt-test
	(cd tools && moon build --target native cmd/report_test262)
	@if [ -n "$(ARGS)" ]; then \
		./tools/_build/native/debug/build/cmd/report_test262/report_test262.exe $(ARGS); \
	else \
		echo "built tools/cmd/report_test262 (pass ARGS='--run ...' to run; does not run the engine)"; \
	fi

# Render a human-readable Test262 skip-policy report from shared metadata.
# Output path defaults to docs/test262-skip-report.md for easy review.
test262-skip-report:
	python3 scripts/test262_skip_report.py \
		--metadata scripts/test262_skip_metadata.json \
		--output docs/test262-skip-report.md

# Compare this repo's skip metadata against an external Test262 feature config.
# Pass EXT_CONFIG=/path/to/config.ini; output goes to docs/test262-feature-gap.md.
# This is a planning signal only — it does not run tests or report pass rates.
test262-feature-gap:
	python3 scripts/test262_feature_gap.py \
		--ext-config $(EXT_CONFIG) \
		--output docs/test262-feature-gap.md

# Run Python unit tests for the feature-gap comparison script.
test262-feature-gap-test:
	python3 -m unittest scripts/test_test262_feature_gap.py -v

# Validate active intent docs against shared skip metadata (fast policy guard).
validate-docs-skip-policy: validate-docs-skip-policy-test
	python3 scripts/validate_docs_skip_policy.py

validate-docs-skip-policy-test:
	python3 -m unittest scripts/test_validate_docs_skip_policy.py -v

# Regenerate lexer/unicode_id.mbt and interpreter/stdlib/unicode_case_folding.mbt
# from DerivedCoreProperties.txt and CaseFolding.txt.
# Pass UNICODE_VERSION=X.Y.Z to target a specific Unicode release (default: 17.0.0).
# MoonBit native is authoritative.
unicode-tables: subprocess-helpers-mbt-test
	(cd tools && moon build --target native cmd/generate_unicode_id_tables)
	./tools/_build/native/debug/build/cmd/generate_unicode_id_tables/generate_unicode_id_tables.exe $(if $(UNICODE_VERSION),--unicode-version $(UNICODE_VERSION))

unicode-tables-mbt: subprocess-helpers-mbt-test
	(cd tools && moon build --target native cmd/generate_unicode_id_tables)
	@if [ -n "$(ARGS)" ]; then \
		./tools/_build/native/debug/build/cmd/generate_unicode_id_tables/generate_unicode_id_tables.exe $(ARGS); \
	else \
		echo "built tools/cmd/generate_unicode_id_tables (pass ARGS='--output /tmp/unicode_id.mbt --case-fold-output /tmp/unicode_case_folding.mbt' to fetch/generate)"; \
	fi

# Clean build artifacts
clean:
	moon clean
	rm -f test262-results.json test262-analysis.json test262-analysis.moonbit-shadow.json compat-table-results.json compat-table-summary.md
