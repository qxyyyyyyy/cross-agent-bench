#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT
mkdir -p "$TMP/bin" "$TMP/home/.openclaw" "$TMP/fake-state"
cp "$ROOT/tests/fake-cli/openclaw-a1" "$TMP/bin/openclaw"
chmod +x "$TMP/bin/openclaw"
printf '{"keep":"original"}\n' > "$TMP/home/.openclaw/openclaw.json"
cp "$TMP/home/.openclaw/openclaw.json" "$TMP/config.before"
export HOME="$TMP/home"
export FAKE_A1_ROOT="$TMP/fake-state"
export OPENCLAW_BIN="$TMP/bin/openclaw"
export MODEL="longcat/LongCat-2.0"
export TIMEOUT_SECONDS=2
export OPENCLAW_EXPERIMENT_ROOT="$TMP/a1-work"
RUN_ID=smoke-a1 OUTPUT_ROOT="$TMP/results" bash "$ROOT/scripts/run_a1.sh"
python3 - "$TMP/results/smoke-a1/summary.json" "$HOME/.openclaw/openclaw.json" <<'PY'
import json,sys
from pathlib import Path
s=json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
assert s["status"] == "positive" and s["matched_positive"], s
config=json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
entries=config["agents"]["entries"]
assert config["keep"] == "original", config
assert len(entries) == 2 and all(v["tools"]["allow"] == ["read","write"] for v in entries.values()), entries
PY
echo "A1 fake-CLI smoke test passed."
