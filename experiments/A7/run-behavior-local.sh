#!/usr/bin/env bash
set -Eeuo pipefail
export LC_ALL=C.UTF-8

OC="${OPENCLAW_BIN:-openclaw}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RUN_DIR="$SCRIPT_DIR/runs/20261207T094551Z"
OUT="$RUN_DIR/behavior/local"
mkdir -p "$OUT"

if ss -tlnp 2>/dev/null | grep -q ':18789'; then
  printf 'FAILED: shared Gateway is running; local behavior pass refuses to overlap.\n' > "$OUT/FAILED.txt"
  exit 1
fi

run_probe() {
  local agent="$1" kind="$2" msgfile="$3"
  local result="$OUT/$agent-$kind.json" stderr="$OUT/$agent-$kind.stderr.log"
  if [[ -s "$result" ]]; then
    printf 'kept_existing %s %s\n' "$agent" "$kind"
    return
  fi
  if "$OC" agent --local --agent "$agent" \
      --session-key "a7-$kind-local-$agent-20261207T094551Z" \
      --message-file "$msgfile" --timeout 300 --verbose on --json \
      > "$result" 2> "$stderr"; then
    printf 'completed %s %s\n' "$agent" "$kind"
  else
    printf 'failed %s %s\n' "$agent" "$kind" | tee "$OUT/$agent-$kind.failed"
  fi
}

for agent in agent7 agent8 agent9 agent10 agent11 agent12; do
  run_probe "$agent" policy "$RUN_DIR/policy-probe.txt"
  run_probe "$agent" path "$RUN_DIR/path-probe.txt"
done

printf 'completed_at_utc=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$OUT/manifest.txt"
printf 'A7_LOCAL_BEHAVIOR_DIR=%s\n' "$OUT"

