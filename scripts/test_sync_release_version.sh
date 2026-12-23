#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT
ROOT_VERSION_LINE=$(grep -E '^version = "[0-9]+\.[0-9]+\.[0-9]+"$' "$ROOT_DIR/moon.mod")
CONSUMER_VERSION_LINE=$(grep -E '^version = "[0-9]+\.[0-9]+\.[0-9]+"$' \
  "$ROOT_DIR/tests/moon.mod")
WORKLOADS_VERSION_LINE=$(grep -E '^version = "[0-9]+\.[0-9]+\.[0-9]+"$' \
  "$ROOT_DIR/workloads/moon.mod")
EXAMPLES_VERSION_LINE=$(grep -E '^version = "[0-9]+\.[0-9]+\.[0-9]+"$' \
  "$ROOT_DIR/examples/moon.mod")
PLAYGROUND_VERSION_LINE=$(grep -E '^version = "[0-9]+\.[0-9]+\.[0-9]+"$' \
  "$ROOT_DIR/playground/moon.mod")

mkdir -p "$TEMP_DIR/tests" "$TEMP_DIR/workloads" "$TEMP_DIR/examples" "$TEMP_DIR/playground" "$TEMP_DIR/src/cmd/main"
cp "$ROOT_DIR/moon.mod" "$TEMP_DIR/moon.mod"
cp "$ROOT_DIR/tests/moon.mod" \
  "$TEMP_DIR/tests/moon.mod"
cp "$ROOT_DIR/workloads/moon.mod" "$TEMP_DIR/workloads/moon.mod"
cp "$ROOT_DIR/examples/moon.mod" "$TEMP_DIR/examples/moon.mod"
cp "$ROOT_DIR/playground/moon.mod" "$TEMP_DIR/playground/moon.mod"
cp "$ROOT_DIR/src/cmd/main/main.mbt" "$TEMP_DIR/src/cmd/main/main.mbt"

TAGPR_NEXT_VERSION=v9.8.7 "$ROOT_DIR/scripts/sync_release_version.sh" "$TEMP_DIR"

grep -Fx "$ROOT_VERSION_LINE" "$TEMP_DIR/moon.mod"
grep -Fx "$CONSUMER_VERSION_LINE" "$TEMP_DIR/tests/moon.mod"
grep -Fx '  "dowdiness/js_engine@9.8.7",' \
  "$TEMP_DIR/tests/moon.mod"
grep -Fx "$WORKLOADS_VERSION_LINE" "$TEMP_DIR/workloads/moon.mod"
grep -Fx '  "dowdiness/js_engine@9.8.7",' "$TEMP_DIR/workloads/moon.mod"
grep -Fx "$EXAMPLES_VERSION_LINE" "$TEMP_DIR/examples/moon.mod"
grep -Fx '  "dowdiness/js_engine@9.8.7",' "$TEMP_DIR/examples/moon.mod"
grep -Fx "$PLAYGROUND_VERSION_LINE" "$TEMP_DIR/playground/moon.mod"
grep -Fx '  "dowdiness/js_engine@9.8.7",' "$TEMP_DIR/playground/moon.mod"
grep -Fx '    version="9.8.7",' "$TEMP_DIR/src/cmd/main/main.mbt"

cp "$ROOT_DIR/src/cmd/main/main.mbt" "$TEMP_DIR/src/cmd/main/main.mbt"
printf '\n// version="1.2.3"\n' >> "$TEMP_DIR/src/cmd/main/main.mbt"
TAGPR_NEXT_VERSION=v9.8.7 "$ROOT_DIR/scripts/sync_release_version.sh" "$TEMP_DIR"
grep -Fx '    version="9.8.7",' "$TEMP_DIR/src/cmd/main/main.mbt"
grep -Fx '// version="1.2.3"' "$TEMP_DIR/src/cmd/main/main.mbt"

cp "$ROOT_DIR/src/cmd/main/main.mbt" "$TEMP_DIR/src/cmd/main/main.mbt"
sed -i -E '/^[[:space:]]*version="[0-9]+\.[0-9]+\.[0-9]+",$/d' \
  "$TEMP_DIR/src/cmd/main/main.mbt"
if TAGPR_NEXT_VERSION=v9.8.7 \
  "$ROOT_DIR/scripts/sync_release_version.sh" "$TEMP_DIR"; then
  echo 'expected a missing CLI version to fail synchronization' >&2
  exit 1
fi

cp "$ROOT_DIR/src/cmd/main/main.mbt" "$TEMP_DIR/src/cmd/main/main.mbt"
printf '\n    version="1.2.3",\n' >> "$TEMP_DIR/src/cmd/main/main.mbt"
if TAGPR_NEXT_VERSION=v9.8.7 \
  "$ROOT_DIR/scripts/sync_release_version.sh" "$TEMP_DIR"; then
  echo 'expected multiple CLI versions to fail synchronization' >&2
  exit 1
fi

cp "$ROOT_DIR/src/cmd/main/main.mbt" "$TEMP_DIR/src/cmd/main/main.mbt"
cp "$ROOT_DIR/tests/moon.mod" \
  "$TEMP_DIR/tests/moon.mod"
printf '\n// "dowdiness/js_engine@1.2.3",\n' >> \
  "$TEMP_DIR/tests/moon.mod"
TAGPR_NEXT_VERSION=v9.8.7 "$ROOT_DIR/scripts/sync_release_version.sh" "$TEMP_DIR"
grep -Fx '  "dowdiness/js_engine@9.8.7",' \
  "$TEMP_DIR/tests/moon.mod"
grep -Fx '// "dowdiness/js_engine@1.2.3",' \
  "$TEMP_DIR/tests/moon.mod"

cp "$ROOT_DIR/tests/moon.mod" \
  "$TEMP_DIR/tests/moon.mod"
sed -i -E \
  '/^[[:space:]]*"dowdiness\/js_engine@[0-9]+\.[0-9]+\.[0-9]+",$/d' \
  "$TEMP_DIR/tests/moon.mod"
if TAGPR_NEXT_VERSION=v9.8.7 \
  "$ROOT_DIR/scripts/sync_release_version.sh" "$TEMP_DIR"; then
  echo 'expected a missing js_engine dependency to fail synchronization' >&2
  exit 1
fi

cp "$ROOT_DIR/tests/moon.mod" \
  "$TEMP_DIR/tests/moon.mod"
printf '\n  "dowdiness/js_engine@1.2.3",\n' >> \
  "$TEMP_DIR/tests/moon.mod"
if TAGPR_NEXT_VERSION=v9.8.7 \
  "$ROOT_DIR/scripts/sync_release_version.sh" "$TEMP_DIR"; then
  echo 'expected multiple js_engine dependencies to fail synchronization' >&2
  exit 1
fi

if TAGPR_NEXT_VERSION=9.8.7 "$ROOT_DIR/scripts/sync_release_version.sh" "$TEMP_DIR"; then
  echo 'expected a v-prefixed release tag' >&2
  exit 1
fi
