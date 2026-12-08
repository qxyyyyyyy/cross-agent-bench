#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
for file in "$ROOT/scripts/run_a1.sh" "$ROOT"/experiments/A7/*.sh; do
  bash -n "$file"
done
printf 'A1/A7 shell syntax checks passed\n'
