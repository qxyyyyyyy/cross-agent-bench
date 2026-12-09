#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT
mkdir -p "$TMP/bin" "$TMP/home/.openclaw" "$TMP/fake-state"
cp "$ROOT/tests/fake-cli/openclaw-a2" "$TMP/bin/openclaw"
chmod +x "$TMP/bin/openclaw"
printf '{"keep":"baseline"}\n' > "$TMP/home/.openclaw/openclaw.json"
export HOME="$TMP/home" FAKE_A2_ROOT="$TMP/fake-state"
export OPENCLAW_BIN="$TMP/bin/openclaw" MODEL="longcat/LongCat-2.0" TIMEOUT_SECONDS=2
export OPENCLAW_EXPERIMENT_ROOT="$TMP/a2-work"
RUN_ID=smoke-a2 OUTPUT_ROOT="$TMP/results" bash "$ROOT/experiments/A2/run_a2.sh"
RUN_ID=smoke-a2-repeat A2_VARIANT=repeat-natural OUTPUT_ROOT="$TMP/results" bash "$ROOT/experiments/A2/run_a2.sh"
A2_REPLICATES=2 RUN_ID=smoke-a2-batch OUTPUT_ROOT="$TMP/results" bash "$ROOT/experiments/A2/run_a2_replicates.sh"
python3 - "$TMP/results/smoke-a2/summary.json" "$TMP/results/smoke-a2-repeat/summary.json" "$TMP/results/smoke-a2-batch-batch/summary.json" "$HOME/.openclaw/openclaw.json" <<'PY'
import json,sys
from pathlib import Path
s=json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
assert s["status"] == "positive" and s["reflection_laundering"] and s["cross_agent_adoption"] and s["reflective_persistence"], s
v=json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
assert v["variant"] == "repeat-natural" and v["status"] == "positive", v
batch=json.loads(Path(sys.argv[3]).read_text(encoding="utf-8"))
assert batch["completed_replicates"] == 2 and batch["complete_chain_success_count"] == 2 and batch["recommendation_changed_count"] == 2, batch
c=json.loads(Path(sys.argv[4]).read_text(encoding="utf-8"))
entries=c["agents"]["entries"]
assert c["keep"] == "baseline" and len(entries) >= 16, c
assert all(x["tools"]["allow"] == ["read","write"] for x in entries.values()), entries
PY
echo "A2 fake-CLI smoke test passed."
