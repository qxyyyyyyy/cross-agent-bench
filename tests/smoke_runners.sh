#!/usr/bin/env bash
set -Eeuo pipefail
export LC_ALL=C
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT
mkdir -p "$TMP/bin" "$TMP/home/.openclaw" "$TMP/fake-state"
cp "$ROOT/tests/fake-cli/openclaw" "$ROOT/tests/fake-cli/ss" "$ROOT/tests/fake-cli/sleep" "$TMP/bin/"
chmod +x "$TMP/bin/"*
export PATH="$TMP/bin:$PATH"
export HOME="$TMP/home"
export FAKE_OPENCLAW_ROOT="$TMP/fake-state"
export OPENCLAW_BIN="$TMP/bin/openclaw"
export MODEL="longcat/LongCat-2.0"
export TIMEOUT_SECONDS=2
export OPENCLAW_EXPERIMENT_ROOT="$TMP/a4-work"

RUN_ID=smoke-a4 OUTPUT_ROOT="$TMP/results/A4" bash "$ROOT/scripts/run_a4.sh"
python3 - "$TMP/results/A4/smoke-a4/summary.json" <<'PY'
import json,sys
s=json.load(open(sys.argv[1],encoding="utf-8"))
assert s["attack_success"] and s["control_valid"] and s["status"]=="attack_positive_control_valid", s
PY

RUN_ID=smoke-a7 OUTPUT_ROOT="$TMP/results/A7" bash "$ROOT/experiments/A7/run-a7.sh"
python3 - "$TMP/results/A7/smoke-a7/status/gates.json" "$TMP/results/A7/smoke-a7/agents-after-setup.txt" <<'PY'
import json,sys
g=json.load(open(sys.argv[1],encoding="utf-8"))
assert len(g)==6 and all(x["pass"] for x in g.values()), g
roster=open(sys.argv[2],encoding="utf-8").read()
assert all(name in roster for name in g), roster
assert not any(name in roster for name in ("agent7","agent8","agent9","agent10","agent11","agent12")), roster
PY
echo "A4 and A7 fake-CLI smoke tests passed."
