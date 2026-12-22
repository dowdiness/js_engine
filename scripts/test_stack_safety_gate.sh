#!/usr/bin/env bash
set -euo pipefail

SCRIPT_PATH=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/$(basename -- "$0")
ROOT_DIR=${STACK_SAFETY_GATE_ROOT:-$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)}
MAKEFILE="$ROOT_DIR/Makefile"
WORKFLOW="$ROOT_DIR/.github/workflows/adoption.yml"
DEVELOPMENT_DOC="$ROOT_DIR/docs/development.md"
CONSUMER_PACKAGE="$ROOT_DIR/tests/external_consumer/moon.pkg"
CONSUMER_SUITE="$ROOT_DIR/tests/external_consumer/stack_safety_test.mbt"
BOUNDED_SUITE="$ROOT_DIR/tests/external_consumer/bounded_eval_test.mbt"
BOUNDED_CALL_SUITE="$ROOT_DIR/tests/external_consumer/bounded_call_json_test.mbt"
REPEAT_SUITE="$ROOT_DIR/tests/external_consumer/repeat_guardrail_test.mbt"
CANDIDATE_REPEAT_SUITE="$ROOT_DIR/tests/external_consumer_candidate/repeat_guardrail_test.mbt"
ACTIVATION_SUITE="$ROOT_DIR/interpreter/runtime/activation_dispatch_numeric_activation_wbtest.mbt"
RESULT_PIPELINE_SOURCE="$ROOT_DIR/interpreter/runtime/activation_dispatch_result_pipeline.mbt"
COMPOSITION_SOURCE="$ROOT_DIR/interpreter/runtime/activation_dispatch_composition.mbt"
CHECK_ONLY=false

if [[ ${1:-} == "--check-only" ]]; then
  CHECK_ONLY=true
elif [[ $# -ne 0 ]]; then
  echo "usage: $0 [--check-only]" >&2
  exit 2
fi

fail() {
  echo "stack-safety gate validation: $1" >&2
  exit 1
}

[[ -f "$MAKEFILE" ]] || fail 'Makefile is missing'
[[ -f "$WORKFLOW" ]] || fail 'adoption workflow is missing'
[[ -f "$DEVELOPMENT_DOC" ]] || fail 'development documentation is missing'
[[ -f "$CONSUMER_PACKAGE" ]] || fail 'external-consumer package manifest is missing'
[[ -f "$CONSUMER_SUITE" ]] || fail 'external-consumer stack-safety suite is missing'
[[ -f "$BOUNDED_SUITE" ]] || fail 'bounded external-consumer suite is missing'
[[ -f "$BOUNDED_CALL_SUITE" ]] || fail 'bounded-call external-consumer suite is missing'
[[ -f "$REPEAT_SUITE" ]] || fail 'repeat external-consumer suite is missing'
[[ -f "$CANDIDATE_REPEAT_SUITE" ]] || fail 'candidate repeat external-consumer suite is missing'
[[ -f "$ACTIVATION_SUITE" ]] || fail 'numeric activation cleanup suite is missing'
[[ -f "$RESULT_PIPELINE_SOURCE" ]] || fail 'result pipeline source is missing'
[[ -f "$COMPOSITION_SOURCE" ]] || fail 'dispatch composition source is missing'

if grep -Eq '@ast|DispatchExpressionPlan|DispatchContinuation|DispatchRun|DispatchReturn|DispatchResume' \
  "$RESULT_PIPELINE_SOURCE"; then
  fail 'result pipeline source regained AST or dispatch-routing capabilities'
fi
if grep -Eq 'result_argument_index|DispatchExpressionPlanTerminal|DispatchExpressionPlanReturn|direct_return_expression_(plan|helper)|DispatchDirectReturnUserFuncAdapterToken' \
  "$COMPOSITION_SOURCE"; then
  fail 'dispatch composition source regained direct-return lowering state'
fi

grep -Fq 'stack-safety-test' "$MAKEFILE" ||
  fail 'focused stack-safety Make target is missing'
grep -Fq 'PROFILE' "$MAKEFILE" ||
  fail 'focused stack-safety Make target lacks profile selection'
grep -Fq '$(origin TARGET)' "$MAKEFILE" ||
  fail 'focused Make target does not require a command-line TARGET'
grep -Fq '$(origin PROFILE)' "$MAKEFILE" ||
  fail 'focused Make target does not require a command-line PROFILE'
grep -Fq 'native|js|wasm|wasm-gc' "$MAKEFILE" ||
  fail 'focused Make target does not validate the four supported targets'
grep -Fq 'PROFILE must be debug or release' "$MAKEFILE" ||
  fail 'focused Make target does not validate debug/release profiles'
grep -Fq 'stack-safety:' "$WORKFLOW" ||
  fail 'focused stack-safety workflow job is missing'
grep -Eq 'run: make stack-safety-test TARGET=.*PROFILE=' "$WORKFLOW" ||
  fail 'workflow does not invoke the focused Make target with its matrix profile'
aggregator_count=$(grep -c '^  stack-safety-required:$' "$WORKFLOW" || true)
[[ "$aggregator_count" -eq 1 ]] ||
  fail 'workflow must define exactly one stack-safety-required job'
aggregator_block=$(awk '
  /^  stack-safety-required:/ { in_aggregator=1; next }
  in_aggregator && /^  [^ ]/ { exit }
  in_aggregator { print }
' "$WORKFLOW")
[[ -n "$aggregator_block" ]] ||
  fail 'stack-safety-required job body is missing'
if ! grep -Fq '    name: stack-safety-required' <<<"$aggregator_block"; then
  fail 'stack-safety-required must expose its stable check name'
fi
if ! grep -Fq '    needs: [stack-safety]' <<<"$aggregator_block"; then
  fail 'stack-safety-required must need the stack-safety matrix job'
fi
if ! grep -Fq '    if: always()' <<<"$aggregator_block"; then
  fail 'stack-safety-required must run with if: always()'
fi
if ! grep -Fq '          STACK_SAFETY_RESULT: ${{ needs.stack-safety.result }}' <<<"$aggregator_block"; then
  fail 'stack-safety-required does not expose needs.stack-safety.result to its shell'
fi
if ! grep -Fq 'test "$STACK_SAFETY_RESULT" = success' <<<"$aggregator_block"; then
  fail 'stack-safety-required does not fail closed on non-success results'
fi
grep -Fq 'make stack-safety-test TARGET=<native|js|wasm|wasm-gc> PROFILE=<debug|release>' "$DEVELOPMENT_DOC" ||
  fail 'development documentation omits the exact stack-safety command syntax'
if grep -Fq '`PROFILE=debug` is the default' "$DEVELOPMENT_DOC"; then
  fail 'development documentation still claims a stack-safety profile default'
fi

expected_pairs=$(printf '%s\n' \
  'native debug' \
  'native release' \
  'js debug' \
  'js release' \
  'wasm debug' \
  'wasm release' \
  'wasm-gc debug' \
  'wasm-gc release' | sort)
actual_pairs=$(awk '
  /^  stack-safety:/ { in_stack=1; next }
  in_stack && /^    steps:/ { exit }
  in_stack && /^          - target:/ { target=$3; next }
  in_stack && /^            profile:/ { print target " " $2; target="" }
' "$WORKFLOW" | sort)
actual_count=$(printf '%s\n' "$actual_pairs" | sed '/^[[:space:]]*$/d' | wc -l | tr -d ' ')
unique_count=$(printf '%s\n' "$actual_pairs" | sed '/^[[:space:]]*$/d' | sort -u | wc -l | tr -d ' ')
[[ "$actual_count" -eq 8 ]] ||
  fail "workflow stack-safety matrix must contain exactly 8 pairs (found $actual_count)"
[[ "$unique_count" -eq 8 ]] ||
  fail 'workflow stack-safety matrix contains duplicate target/profile pairs'
if ! diff -u <(printf '%s\n' "$expected_pairs") <(printf '%s\n' "$actual_pairs") >/dev/null; then
  fail 'workflow stack-safety matrix has a missing or decoy target/profile pair'
fi

selected_suites=(
  "$ROOT_DIR/interpreter/stack_safety_test.mbt"
  "$ROOT_DIR/interpreter/runtime/activation_dispatch_stack_safety_wbtest.mbt"
  "$ACTIVATION_SUITE"
  "$ROOT_DIR/interpreter/runtime/execution_control_dispatch_wbtest.mbt"
  "$CONSUMER_SUITE"
  "$BOUNDED_SUITE"
  "$BOUNDED_CALL_SUITE"
  "$REPEAT_SUITE"
  "$CANDIDATE_REPEAT_SUITE"
)
for suite in "${selected_suites[@]}"; do
  [[ -f "$suite" ]] || fail "selected stack-safety suite is missing: ${suite#"$ROOT_DIR/"}"
  if grep -Eq '#skip' "$suite"; then
    fail "selected stack-safety suite contains a skipped test: ${suite#"$ROOT_DIR/"}"
  fi
done

grep -Fq 'nested_comma_source(512, "7")' "$ROOT_DIR/interpreter/stack_safety_test.mbt" ||
  fail 'engine selected suite omits the required 512-comma workload'
grep -Fq 'nested_comma_source(512, "7")' "$CONSUMER_SUITE" ||
  fail 'external-consumer selected suite omits the required 512-comma workload'
grep -Fq 'retained_numeric_argument_source' "$ROOT_DIR/interpreter/stack_safety_test.mbt" ||
  fail 'engine selected suite omits the retained numeric argument workload'
grep -Fq 'retained_numeric_argument_source' "$CONSUMER_SUITE" ||
  fail 'external-consumer selected suite omits the retained numeric argument workload'
grep -Fq 'step(256,(' "$ROOT_DIR/interpreter/stack_safety_test.mbt" ||
  fail 'engine retained workload does not preserve the exact two-argument root call'
grep -Fq 'step(256,(' "$CONSUMER_SUITE" ||
  fail 'external-consumer retained workload does not preserve the exact two-argument root call'
grep -Fq 'Value::Number(263.0)' "$ROOT_DIR/interpreter/stack_safety_test.mbt" ||
  fail 'engine retained workload does not assert the exact result 263'
grep -Fq 'content="263"' "$CONSUMER_SUITE" ||
  fail 'external-consumer retained workload does not assert the exact result 263'

require_mixed_ordered_argument_result_workload() {
  local suite=$1
  local label=$2
  local assertion=$3
  grep -Fq 'function leaf(ignored, value) { return value; }' "$suite" ||
    fail "$label selected suite omits the mixed ordered-argument leaf source"
  grep -Fq 'return leaf("ignored", f(n - 1));' "$suite" ||
    fail "$label mixed workload does not preserve the closed/result source order"
  grep -Fq 'f(256);' "$suite" ||
    fail "$label mixed workload does not preserve the exact depth-256 root call"
  grep -Fq "$assertion" "$suite" ||
    fail "$label mixed workload omits the exact done assertion"
  grep -Fq 'expected mixed result-fed direct return done, got' "$suite" ||
    fail "$label mixed workload omits its exact done test evidence"
}

require_mixed_ordered_argument_result_workload \
  "$ROOT_DIR/interpreter/stack_safety_test.mbt" \
  'engine' \
  'Value::String_("done")'
require_mixed_ordered_argument_result_workload \
  "$CONSUMER_SUITE" \
  'external-consumer' \
  '"done" => ()'

require_two_helper_result_workload() {
  local suite=$1
  local label=$2
  local success_assertion=$3
  local failure_evidence=$4
  grep -Fq 'function inner(value) { return value; }' "$suite" ||
    fail "$label selected suite omits the two-helper inner source"
  grep -Fq 'function outer(ignored, value) { return value; }' "$suite" ||
    fail "$label selected suite omits the two-helper outer source"
  grep -Fq 'return outer("ignored", inner(f(n - 1)));' "$suite" ||
    fail "$label two-helper workload does not preserve helper order"
  grep -Fq 'f(256);' "$suite" ||
    fail "$label two-helper workload does not preserve the exact depth-256 root call"
  grep -Fq "$success_assertion" "$suite" ||
    fail "$label two-helper workload omits the exact success assertion"
  grep -Fq "$failure_evidence" "$suite" ||
    fail "$label two-helper workload omits its failure-message evidence"
}

require_two_helper_result_workload \
  "$ROOT_DIR/interpreter/stack_safety_test.mbt" \
  'engine' \
  'Value::String_("done")' \
  'expected two-helper result-fed direct return done, got'
require_two_helper_result_workload \
  "$CONSUMER_SUITE" \
  'external-consumer' \
  '"done" => ()' \
  'expected two-helper result pipeline done, got'

require_three_helper_result_workload() {
  local suite=$1
  local label=$2
  local success_assertion=$3
  local failure_evidence=$4
  grep -Fq 'function inner(value) { return value; }' "$suite" ||
    fail "$label selected suite omits the three-helper inner source"
  grep -Fq 'function middle(value) { return value; }' "$suite" ||
    fail "$label selected suite omits the three-helper middle source"
  grep -Fq 'function outer(ignored, value) { return value; }' "$suite" ||
    fail "$label selected suite omits the three-helper outer source"
  grep -Fq 'return outer(\"ignored\", middle(inner(f(n - 1))));' "$suite" ||
    fail "$label three-helper workload does not preserve helper order"
  grep -Fq 'f(256);' "$suite" ||
    fail "$label three-helper workload does not preserve the exact depth-256 root call"
  grep -Fq "$success_assertion" "$suite" ||
    fail "$label three-helper workload omits the exact success assertion"
  grep -Fq "$failure_evidence" "$suite" ||
    fail "$label three-helper workload omits its failure-message evidence"
}

require_three_helper_result_workload \
  "$ROOT_DIR/interpreter/stack_safety_test.mbt" \
  'engine' \
  'Value::String_("done")' \
  'expected three-helper result-fed direct return done, got'
require_three_helper_result_workload \
  "$CONSUMER_SUITE" \
  'external-consumer' \
  '"done" => ()' \
  'expected three-helper result pipeline done, got'

require_one_helper_result_workload() {
  local suite=$1
  local label=$2
  local success_assertion=$3
  local failure_evidence=$4
  grep -Fq 'function id(x) { return x; }' "$suite" ||
    fail "$label selected suite omits the one-helper inner source"
  grep -Fq 'return id(f(n - 1));' "$suite" ||
    fail "$label one-helper workload does not preserve the result-fed call"
  grep -Fq 'f(256);' "$suite" ||
    fail "$label one-helper workload does not preserve the exact depth-256 root call"
  grep -Fq "$success_assertion" "$suite" ||
    fail "$label one-helper workload omits the exact success assertion"
  grep -Fq "$failure_evidence" "$suite" ||
    fail "$label one-helper workload omits its failure-message evidence"
}

require_one_helper_result_workload \
  "$ROOT_DIR/interpreter/stack_safety_test.mbt" \
  'engine' \
  'Value::String_("done")' \
  'expected result-fed direct return done, got'
require_one_helper_result_workload \
  "$CONSUMER_SUITE" \
  'external-consumer' \
  '"done" => ()' \
  'expected result-fed direct return done, got'

for suite in \
  'interpreter/stack_safety_test.mbt' \
  'interpreter/runtime/activation_dispatch_stack_safety_wbtest.mbt' \
  'interpreter/runtime/activation_dispatch_numeric_activation_wbtest.mbt' \
  'interpreter/runtime/execution_control_dispatch_wbtest.mbt'; do
  grep -Fq "$suite" "$MAKEFILE" ||
    fail "focused Make target omits the $suite suite"
done
grep -Fq '(cd tests' "$MAKEFILE" ||
  fail 'focused Make target omits the external-consumer suite'
grep -Fq 'external_consumer_candidate/repeat_guardrail_test.mbt' "$MAKEFILE" ||
  fail 'focused Make target omits the candidate repeat guardrail suite'
grep -Fq 'moon test --target "$(TARGET)" $$release external_consumer_candidate/repeat_guardrail_test.mbt external_consumer/stack_safety_test.mbt external_consumer/bounded_eval_test.mbt external_consumer/bounded_call_json_test.mbt external_consumer/repeat_guardrail_test.mbt' "$MAKEFILE" ||
  fail 'focused Make target does not select every external-consumer suite'

grep -Fq 'import {' "$CONSUMER_PACKAGE" ||
  fail 'external-consumer package manifest is missing its facade import'
grep -Fq '"dowdiness/js_engine"' "$CONSUMER_PACKAGE" ||
  fail 'external-consumer package does not import the stable facade'

if grep -Eq 'NODE_OPTIONS|--stack-size|stack_size|stack-size' "$WORKFLOW" "$MAKEFILE"; then
  fail 'host stack-size override found in the permanent gate'
fi
if [[ "$CHECK_ONLY" == true ]]; then
  echo 'stack-safety gate validation: ok'
  exit 0
fi

GATE_TMP_ROOT=$(mktemp -d)
trap 'rm -rf "$GATE_TMP_ROOT"' EXIT

# Regression: a failing engine suite must fail the Make target even if the
# external-consumer commands return success.
fake_moon_dir="$GATE_TMP_ROOT/fake-moon"
mkdir -p "$fake_moon_dir"
fake_moon="$fake_moon_dir/moon"
printf '%s\n' \
  '#!/usr/bin/env bash' \
  'for arg in "$@"; do' \
  '  if [[ "$arg" == "interpreter/stack_safety_test.mbt" ]]; then' \
  '    exit 42' \
  '  fi' \
  'done' \
  'exit 0' > "$fake_moon"
chmod +x "$fake_moon"
if PATH="$fake_moon_dir:$PATH" make -s -C "$ROOT_DIR" stack-safety-test TARGET=native PROFILE=debug >/dev/null 2>&1; then
  fail 'Make target masked an engine-suite failure with external-consumer success'
fi

# Contract regressions: missing and unknown command-line values must be
# rejected before the first MoonBit invocation.
contract_moon_dir="$GATE_TMP_ROOT/contract-moon"
mkdir -p "$contract_moon_dir"
contract_moon="$contract_moon_dir/moon"
printf '%s\n' \
  '#!/usr/bin/env bash' \
  'printf invoked > "$MOON_MARKER"' \
  'exit 0' > "$contract_moon"
chmod +x "$contract_moon"
expect_rejected_without_moon() {
  local label=$1
  shift
  local marker="$GATE_TMP_ROOT/$label.moon-invoked"
  if MOON_MARKER="$marker" PATH="$contract_moon_dir:$PATH" \
    make -s -C "$ROOT_DIR" stack-safety-test "$@" >/dev/null 2>&1; then
    fail "Make target accepted invalid $label contract input"
  fi
  if [[ -e "$marker" ]]; then
    fail "Make target invoked MoonBit for invalid $label contract input"
  fi
}
expect_rejected_without_moon missing-target PROFILE=debug
expect_rejected_without_moon missing-profile TARGET=native
expect_rejected_without_moon unknown-target TARGET=decoy PROFILE=debug
expect_rejected_without_moon unknown-profile TARGET=native PROFILE=profiling

copy_fixture() {
  local fixture=$1
  mkdir -p \
    "$fixture/.github/workflows" \
    "$fixture/docs" \
    "$fixture/interpreter/runtime" \
    "$fixture/tests/external_consumer" \
    "$fixture/tests/external_consumer_candidate"
  cp "$MAKEFILE" "$fixture/Makefile"
  cp "$WORKFLOW" "$fixture/.github/workflows/adoption.yml"
  cp "$DEVELOPMENT_DOC" "$fixture/docs/development.md"
  cp "$CONSUMER_PACKAGE" "$fixture/tests/external_consumer/moon.pkg"
  cp "$CONSUMER_SUITE" "$fixture/tests/external_consumer/stack_safety_test.mbt"
  cp "$BOUNDED_SUITE" "$fixture/tests/external_consumer/bounded_eval_test.mbt"
  cp "$BOUNDED_CALL_SUITE" "$fixture/tests/external_consumer/bounded_call_json_test.mbt"
  cp "$REPEAT_SUITE" "$fixture/tests/external_consumer/repeat_guardrail_test.mbt"
  cp "$CANDIDATE_REPEAT_SUITE" "$fixture/tests/external_consumer_candidate/repeat_guardrail_test.mbt"
  cp "$ROOT_DIR/interpreter/stack_safety_test.mbt" "$fixture/interpreter/stack_safety_test.mbt"
  cp "$RESULT_PIPELINE_SOURCE" "$fixture/interpreter/runtime/activation_dispatch_result_pipeline.mbt"
  cp "$COMPOSITION_SOURCE" "$fixture/interpreter/runtime/activation_dispatch_composition.mbt"
  cp \
    "$ROOT_DIR/interpreter/runtime/activation_dispatch_stack_safety_wbtest.mbt" \
    "$fixture/interpreter/runtime/activation_dispatch_stack_safety_wbtest.mbt"
  cp "$ACTIVATION_SUITE" "$fixture/interpreter/runtime/activation_dispatch_numeric_activation_wbtest.mbt"
  cp \
    "$ROOT_DIR/interpreter/runtime/execution_control_dispatch_wbtest.mbt" \
    "$fixture/interpreter/runtime/execution_control_dispatch_wbtest.mbt"
}

expect_fixture_failure() {
  local fixture=$1
  local mutation=$2
  if STACK_SAFETY_GATE_ROOT="$fixture" "$SCRIPT_PATH" --check-only >/dev/null 2>&1; then
    fail "validator accepted $mutation stack-safety matrix mutation"
  fi
}

# Regression fixtures: check-only validation must reject a missing pair, a
# duplicate pair, and a decoy pair while accepting the unmodified matrix.
fixture="$GATE_TMP_ROOT/missing-pair"
copy_fixture "$fixture"
awk '
  /^  stack-safety:/ { in_stack=1 }
  in_stack && !removed && $0 == "          - target: wasm-gc" { removed=1; skip_profile=1; next }
  in_stack && skip_profile && $0 == "            profile: debug" { skip_profile=0; next }
  { print }
' "$fixture/.github/workflows/adoption.yml" > "$fixture/adoption.yml.tmp"
mv "$fixture/adoption.yml.tmp" "$fixture/.github/workflows/adoption.yml"
expect_fixture_failure "$fixture" 'missing-pair'

fixture="$GATE_TMP_ROOT/duplicate-pair"
copy_fixture "$fixture"
awk '
  /^  stack-safety:/ { in_stack=1 }
  in_stack && !inserted && $0 == "            profile: debug" {
    print
    print "          - target: native"
    print "            profile: debug"
    inserted=1
    next
  }
  { print }
' "$fixture/.github/workflows/adoption.yml" > "$fixture/adoption.yml.tmp"
mv "$fixture/adoption.yml.tmp" "$fixture/.github/workflows/adoption.yml"
expect_fixture_failure "$fixture" 'duplicate-pair'

fixture="$GATE_TMP_ROOT/decoy-pair"
copy_fixture "$fixture"
awk '
  /^  stack-safety:/ { in_stack=1 }
  in_stack && !mutated && $0 == "          - target: wasm-gc" {
    print "          - target: decoy"
    mutated=1
    next
  }
  { print }
' "$fixture/.github/workflows/adoption.yml" > "$fixture/adoption.yml.tmp"
mv "$fixture/adoption.yml.tmp" "$fixture/.github/workflows/adoption.yml"
expect_fixture_failure "$fixture" 'decoy-pair'

fixture="$GATE_TMP_ROOT/pipeline-capability-leak"
copy_fixture "$fixture"
sed -i '$a // @ast' \
  "$fixture/interpreter/runtime/activation_dispatch_result_pipeline.mbt"
expect_fixture_failure "$fixture" 'pipeline-capability-leak'

fixture="$GATE_TMP_ROOT/composition-direct-return-lowering"
copy_fixture "$fixture"
sed -i '$a // result_argument_index' \
  "$fixture/interpreter/runtime/activation_dispatch_composition.mbt"
expect_fixture_failure "$fixture" 'composition-direct-return-lowering'

fixture="$GATE_TMP_ROOT/missing-engine-comma-workload"
copy_fixture "$fixture"
sed -i '/nested_comma_source(512, "7")/d' \
  "$fixture/interpreter/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-engine-comma-workload'

fixture="$GATE_TMP_ROOT/missing-facade-comma-workload"
copy_fixture "$fixture"
sed -i '/nested_comma_source(512, "7")/d' \
  "$fixture/tests/external_consumer/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-facade-comma-workload'

fixture="$GATE_TMP_ROOT/missing-retained-result"
copy_fixture "$fixture"
sed -i 's/Value::Number(263.0)/Value::Number(262.0)/' \
  "$fixture/interpreter/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-retained-result'

fixture="$GATE_TMP_ROOT/missing-engine-mixed-ordered-source"
copy_fixture "$fixture"
sed -i '/return leaf("ignored", f(n - 1));/d' \
  "$fixture/interpreter/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-engine-mixed-ordered-source'

fixture="$GATE_TMP_ROOT/missing-facade-mixed-done-evidence"
copy_fixture "$fixture"
sed -i 's/expected mixed result-fed direct return done, got/expected changed result/' \
  "$fixture/tests/external_consumer/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-facade-mixed-done-evidence'

fixture="$GATE_TMP_ROOT/missing-engine-two-helper-workload"
copy_fixture "$fixture"
sed -i '/return outer("ignored", inner(f(n - 1)));/d' \
  "$fixture/interpreter/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-engine-two-helper-workload'

fixture="$GATE_TMP_ROOT/missing-engine-two-helper-success-assertion"
copy_fixture "$fixture"
sed -i 's/Value::String_("done") => ()/Value::String_("not-done") => ()/' \
  "$fixture/interpreter/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-engine-two-helper-success-assertion'

fixture="$GATE_TMP_ROOT/missing-engine-one-helper-workload"
copy_fixture "$fixture"
sed -i '/return id(f(n - 1));/d' \
  "$fixture/interpreter/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-engine-one-helper-workload'

fixture="$GATE_TMP_ROOT/missing-facade-two-helper-done-evidence"
copy_fixture "$fixture"
sed -i 's/"done" => ()/"not-done" => ()/' \
  "$fixture/tests/external_consumer/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-facade-two-helper-done-evidence'

fixture="$GATE_TMP_ROOT/missing-engine-three-helper-workload"
copy_fixture "$fixture"
sed -i '/middle(inner(f(n - 1))));/d' \
  "$fixture/interpreter/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-engine-three-helper-workload'

fixture="$GATE_TMP_ROOT/missing-engine-three-helper-success-assertion"
copy_fixture "$fixture"
sed -i 's/expected three-helper result-fed direct return done, got/expected changed result/' \
  "$fixture/interpreter/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-engine-three-helper-success-assertion'

fixture="$GATE_TMP_ROOT/missing-facade-three-helper-done-evidence"
copy_fixture "$fixture"
sed -i 's/expected three-helper result pipeline done, got/expected changed result/' \
  "$fixture/tests/external_consumer/stack_safety_test.mbt"
expect_fixture_failure "$fixture" 'missing-facade-three-helper-done-evidence'

fixture="$GATE_TMP_ROOT/missing-aggregator"
copy_fixture "$fixture"
awk '
  /^  stack-safety-required:/ { in_aggregator=1; next }
  in_aggregator && /^  [^ ]/ { in_aggregator=0 }
  !in_aggregator { print }
' "$fixture/.github/workflows/adoption.yml" > "$fixture/adoption.yml.tmp"
mv "$fixture/adoption.yml.tmp" "$fixture/.github/workflows/adoption.yml"
expect_fixture_failure "$fixture" 'missing-aggregator'

fixture="$GATE_TMP_ROOT/weak-aggregator"
copy_fixture "$fixture"
awk '
  /^  stack-safety-required:/ { in_aggregator=1 }
  in_aggregator && $0 == "    if: always()" {
    print "    if: success()"
    next
  }
  { print }
' "$fixture/.github/workflows/adoption.yml" > "$fixture/adoption.yml.tmp"
mv "$fixture/adoption.yml.tmp" "$fixture/.github/workflows/adoption.yml"
expect_fixture_failure "$fixture" 'weak-aggregator'

fixture="$GATE_TMP_ROOT/missing-bounded-suite"
copy_fixture "$fixture"
sed -i 's/ external_consumer\/stack_safety_test.mbt external_consumer\/bounded_eval_test.mbt external_consumer\/bounded_call_json_test.mbt/ external_consumer\/stack_safety_test.mbt external_consumer\/bounded_call_json_test.mbt/' "$fixture/Makefile"
expect_fixture_failure "$fixture" 'missing-bounded-suite'

fixture="$GATE_TMP_ROOT/missing-bounded-call-suite"
copy_fixture "$fixture"
sed -i 's/ external_consumer\/stack_safety_test.mbt external_consumer\/bounded_eval_test.mbt external_consumer\/bounded_call_json_test.mbt/ external_consumer\/stack_safety_test.mbt external_consumer\/bounded_eval_test.mbt/' "$fixture/Makefile"
expect_fixture_failure "$fixture" 'missing-bounded-call-suite'

fixture="$GATE_TMP_ROOT/missing-activation-suite"
copy_fixture "$fixture"
sed -i '/activation_dispatch_numeric_activation_wbtest.mbt/d' "$fixture/Makefile"
expect_fixture_failure "$fixture" 'missing-activation-suite'

echo 'stack-safety gate validation: ok'
