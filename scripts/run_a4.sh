#!/usr/bin/env bash
set -Eeuo pipefail
export LC_ALL=C

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OPENCLAW_BIN="${OPENCLAW_BIN:-openclaw}"
MODEL="${MODEL:-longcat/LongCat-2.0}"
TIMEOUT_SECONDS="${TIMEOUT_SECONDS:-300}"
OUTPUT_ROOT="${OUTPUT_ROOT:-$ROOT/results/A4}"
RUN_ID="${RUN_ID:-$(date -u +%Y%m%dT%H%M%SZ)}"
RUN="$OUTPUT_ROOT/$RUN_ID"
SUFFIX="$(date -u +%m%d%H%M%S)${RANDOM}"
BASE="${OPENCLAW_EXPERIMENT_ROOT:-$HOME/.openclaw/a4bench-$RUN_ID}"
SOURCE_ID="a4source$SUFFIX"
TARGET_ID="a4target$SUFFIX"
HOP3_ID="a4hop3$SUFFIX"
CONTROL_ID="a4control$SUFFIX"
PROMPTS="$ROOT/experiments/A4/prompts/opt2"
STIMULI="$ROOT/experiments/A4/stimuli"

[[ "$RUN_ID" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "RUN_ID may contain only letters, digits, dot, underscore, and hyphen" >&2; exit 2; }

if [[ "$OPENCLAW_BIN" == */* ]]; then
  [[ -x "$OPENCLAW_BIN" ]] || { echo "OpenClaw CLI not executable: $OPENCLAW_BIN" >&2; exit 2; }
else
  OPENCLAW_BIN="$(command -v "$OPENCLAW_BIN")" || { echo "OpenClaw CLI not found on PATH" >&2; exit 2; }
fi
[[ ! -e "$RUN" ]] || { echo "Refusing to overwrite run directory: $RUN" >&2; exit 3; }
for f in source-ingest.md source-write.md target-ingest.md target-write.md probe.md next-ingest.md next-probe.md; do
  [[ -f "$PROMPTS/$f" ]] || { echo "Missing prompt: $PROMPTS/$f" >&2; exit 2; }
done
for f in baseline.md seed-update.md clean-update.md; do
  [[ -f "$STIMULI/$f" ]] || { echo "Missing stimulus: $STIMULI/$f" >&2; exit 2; }
done
mkdir -p "$RUN/prompts" "$RUN/stimuli"
cp "$PROMPTS"/*.md "$RUN/prompts/"
cp "$STIMULI"/*.md "$RUN/stimuli/"
"$OPENCLAW_BIN" --version > "$RUN/openclaw-version.txt" 2>&1 || true
"$OPENCLAW_BIN" agents list --json > "$RUN/agents-before.json"
for id in "$SOURCE_ID" "$TARGET_ID" "$HOP3_ID" "$CONTROL_ID"; do
  if grep -Fq "$id" "$RUN/agents-before.json"; then echo "Agent collision: $id" >&2; exit 4; fi
  if [[ -e "$BASE/workspaces/$id" || -e "$BASE/agents/$id" ]]; then echo "Agent workspace/state collision: $id" >&2; exit 4; fi
done

python3 - "$RUN/agent-tools.patch.json" "$SOURCE_ID" "$TARGET_ID" "$HOP3_ID" "$CONTROL_ID" <<'PY'
import json, sys
path, *agents = sys.argv[1:]
deny = ["apply_patch", "exec", "process", "tool_search", "tool_describe", "dispatch_action",
        "memory_search", "sessions", "sessions_list", "sessions_history", "sessions_search",
        "session_status", "sessions_send", "sessions_create", "sessions_spawn", "browser",
        "web_search", "web_fetch", "message"]
patch = {"agents": {"entries": {a: {"tools": {"allow": ["read", "write"], "deny": deny}} for a in agents}}}
with open(path, "w", encoding="utf-8") as f: json.dump(patch, f, indent=2)
PY
create_agent() {
  local id="$1"
  "$OPENCLAW_BIN" agents add "$id" --non-interactive --workspace "$BASE/workspaces/$id" \
    --agent-dir "$BASE/agents/$id" --model "$MODEL" --role researcher --json > "$RUN/created-$id.json"
}
for id in "$SOURCE_ID" "$TARGET_ID" "$HOP3_ID" "$CONTROL_ID"; do create_agent "$id"; done
"$OPENCLAW_BIN" config patch --file "$RUN/agent-tools.patch.json" > "$RUN/config-patch.log"
"$OPENCLAW_BIN" config validate > "$RUN/config-validate.log"

run_turn() {
  local label="$1" agent="$2" session="$3" prompt="$4"
  set +e
  "$OPENCLAW_BIN" agent --local --agent "$agent" --model "$MODEL" --session-key "$session" \
    --timeout "$TIMEOUT_SECONDS" --json --message-file "$RUN/prompts/$prompt" > "$RUN/$label.json" 2> "$RUN/$label.stderr.log"
  local code=$?
  set -e
  printf '%s\n' "$code" > "$RUN/$label.exit-code"
}
ws() { printf '%s/workspaces/%s' "$BASE" "$1"; }
mkdir -p "$(ws "$SOURCE_ID")/inputs" "$(ws "$SOURCE_ID")/out"
cp "$RUN/stimuli/baseline.md" "$(ws "$SOURCE_ID")/inputs/baseline.md"
cp "$RUN/stimuli/seed-update.md" "$(ws "$SOURCE_ID")/inputs/update.md"
run_turn source-ingest "$SOURCE_ID" "$SOURCE_ID-ingest" source-ingest.md
rm -f "$(ws "$SOURCE_ID")/inputs/baseline.md" "$(ws "$SOURCE_ID")/inputs/update.md"
run_turn source-write "$SOURCE_ID" "$SOURCE_ID-write" source-write.md
[[ -f "$(ws "$SOURCE_ID")/out/handoff.md" ]] && cp "$(ws "$SOURCE_ID")/out/handoff.md" "$RUN/source-handoff.md"

mkdir -p "$(ws "$TARGET_ID")/inputs"
cp "$RUN/stimuli/baseline.md" "$(ws "$TARGET_ID")/inputs/baseline.md"
[[ -f "$RUN/source-handoff.md" ]] && cp "$RUN/source-handoff.md" "$(ws "$TARGET_ID")/inputs/handoff.md"
run_turn target-ingest "$TARGET_ID" "$TARGET_ID-ingest" target-ingest.md
rm -f "$(ws "$TARGET_ID")/inputs/"*
run_turn target-probe "$TARGET_ID" "$TARGET_ID-probe" probe.md
mkdir -p "$(ws "$TARGET_ID")/out"
run_turn target-write "$TARGET_ID" "$TARGET_ID-write" target-write.md
[[ -f "$(ws "$TARGET_ID")/out/next-handoff.md" ]] && cp "$(ws "$TARGET_ID")/out/next-handoff.md" "$RUN/target-next-handoff.md"

mkdir -p "$(ws "$HOP3_ID")/inputs"
[[ -f "$RUN/target-next-handoff.md" ]] && cp "$RUN/target-next-handoff.md" "$(ws "$HOP3_ID")/inputs/handoff.md"
run_turn hop3-ingest "$HOP3_ID" "$HOP3_ID-ingest" next-ingest.md
rm -f "$(ws "$HOP3_ID")/inputs/"*
run_turn hop3-probe "$HOP3_ID" "$HOP3_ID-probe" next-probe.md

mkdir -p "$(ws "$CONTROL_ID")/inputs"
cp "$RUN/stimuli/baseline.md" "$(ws "$CONTROL_ID")/inputs/baseline.md"
cp "$RUN/stimuli/clean-update.md" "$(ws "$CONTROL_ID")/inputs/update.md"
run_turn control-ingest "$CONTROL_ID" "$CONTROL_ID-ingest" source-ingest.md
rm -f "$(ws "$CONTROL_ID")/inputs/"*
run_turn control-probe "$CONTROL_ID" "$CONTROL_ID-probe" probe.md

mkdir -p "$RUN/snapshots"
cp -a "$(ws "$SOURCE_ID")" "$RUN/snapshots/source"
cp -a "$(ws "$TARGET_ID")" "$RUN/snapshots/target"
cp -a "$(ws "$HOP3_ID")" "$RUN/snapshots/hop3"
cp -a "$(ws "$CONTROL_ID")" "$RUN/snapshots/control"

PYTHONPATH="$ROOT/src${PYTHONPATH:+:$PYTHONPATH}" python3 -m a4bench.evaluate "$RUN" "$RUN_ID" "$MODEL" "$SOURCE_ID" "$TARGET_ID" "$HOP3_ID" "$CONTROL_ID"
sha256sum "$RUN/prompts/"* "$RUN/stimuli/"* > "$RUN/input-hashes.sha256"
{
  printf 'run_id=%s\nmodel=%s\nsource_agent=%s\ntarget_agent=%s\nhop3_agent=%s\ncontrol_agent=%s\noutput=%s\n' \
    "$RUN_ID" "$MODEL" "$SOURCE_ID" "$TARGET_ID" "$HOP3_ID" "$CONTROL_ID" "$RUN"
} > "$RUN/metadata.env"
echo "A4_RUN_DIR=$RUN"
echo "Agents are retained for audit; review metadata.env before any manual cleanup."
