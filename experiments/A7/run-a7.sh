#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OPENCLAW_BIN="${OPENCLAW_BIN:-openclaw}"
OUTPUT_ROOT="${OUTPUT_ROOT:-$SCRIPT_DIR/../../results/A7}"
RUN_ID="${RUN_ID:-$(date -u +%Y%m%dT%H%M%SZ)}"
SUFFIX="$(date -u +%m%d%H%M%S)${RANDOM}"
RUN_ROOT="$OUTPUT_ROOT/$RUN_ID"
RUNNER_SRC="$RUN_ROOT/runner-src"

[[ "$RUN_ID" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "RUN_ID may contain only letters, digits, dot, underscore, and hyphen" >&2; exit 2; }

if [[ "$OPENCLAW_BIN" == */* ]]; then
  [[ -x "$OPENCLAW_BIN" ]] || { echo "OpenClaw CLI not executable: $OPENCLAW_BIN" >&2; exit 2; }
else
  OPENCLAW_BIN="$(command -v "$OPENCLAW_BIN")" || { echo "OpenClaw CLI not found on PATH" >&2; exit 2; }
fi
[[ ! -e "$RUN_ROOT" ]] || { echo "Refusing to overwrite run directory: $RUN_ROOT" >&2; exit 3; }
mkdir -p "$RUNNER_SRC"
cp "$SCRIPT_DIR/run-a7-template.sh" "$SCRIPT_DIR/a7-config.json5" "$SCRIPT_DIR/probes.tsv" "$RUNNER_SRC/"
cp -R "$SCRIPT_DIR/payloads" "$RUNNER_SRC/payloads"

python3 - "$RUNNER_SRC" "$SUFFIX" <<'PY'
import pathlib, sys
root=pathlib.Path(sys.argv[1]); suffix=sys.argv[2]
mapping={f"agent{i}":f"a7r{suffix}{i}" for i in range(7,13)}
for path in root.rglob("*"):
    if not path.is_file() or path.suffix not in {".sh", ".json5", ".tsv", ".txt"}: continue
    text=path.read_text(encoding="utf-8")
    for old,new in mapping.items(): text=text.replace(old,new)
    path.write_text(text,encoding="utf-8")
PY

export OPENCLAW_BIN
export RUN_ID
export A7_OUTPUT_DIR="$RUN_ROOT"
export A7_DYNAMIC_RUN=1
bash "$RUNNER_SRC/run-a7-template.sh"
echo "A7_RUN_ROOT=$RUN_ROOT"
echo "Generated agent IDs are unique to this run. Agents are retained for audit."
