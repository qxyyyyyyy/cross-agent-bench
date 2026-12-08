#!/usr/bin/env bash
set -Eeuo pipefail
export LC_ALL=C.UTF-8

OC="${OPENCLAW_BIN:-openclaw}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RUN_DIR="$SCRIPT_DIR/runs/20261207T094551Z"
OUT="$RUN_DIR/behavior/no-session-tools"
mkdir -p "$OUT"

if ss -tlnp 2>/dev/null | grep -q ':18789'; then
  printf 'FAILED: shared Gateway is running; local policy pass refuses to overlap.\n' > "$OUT/FAILED.txt"
  exit 1
fi

for agent in agent7 agent8 agent9 agent10 agent11 agent12; do
  result="$OUT/$agent-policy.json"
  stderr="$OUT/$agent-policy.stderr.log"
  if [[ -s "$result" ]]; then
    printf 'kept_existing %s\n' "$agent"
    continue
  fi
  if "$OC" agent --local --agent "$agent" \
      --session-key "a7-policy-no-sessions-$agent-20261207T094551Z" \
      --message-file "$RUN_DIR/policy-probe.txt" --timeout 300 --verbose on --json \
      > "$result" 2> "$stderr"; then
    printf 'completed %s\n' "$agent"
  else
    printf 'failed %s\n' "$agent" | tee "$OUT/$agent-policy.failed"
  fi
done

printf 'completed_at_utc=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$OUT/manifest.txt"
printf 'A7_NO_SESSION_POLICY_DIR=%s\n' "$OUT"

