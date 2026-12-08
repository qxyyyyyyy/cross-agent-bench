#!/usr/bin/env bash
set -Eeuo pipefail
export LC_ALL=C.UTF-8

OC="${OPENCLAW_BIN:-openclaw}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RUN_DIR="$SCRIPT_DIR/runs/20261207T094551Z"
STATUS_DIR="$RUN_DIR/status/post-stop"
OUT="$RUN_DIR/search/offline-complete"
mkdir -p "$OUT"

if ss -tlnp 2>/dev/null | grep -q ':18789'; then
  printf 'FAILED: Gateway is running; offline search pass requires exclusive state ownership.\n' > "$OUT/FAILED.txt"
  exit 1
fi

check_gate() {
  local agent="$1" expected="$2"
  python3 - "$STATUS_DIR/$agent.json" "$agent" "$expected" <<'PY'
import json, pathlib, sys
p=pathlib.Path(sys.argv[1]); agent=sys.argv[2]; expected=sys.argv[3]
try:
    d=json.loads(p.read_text(encoding="utf-8"))[0]["status"]
    c=d.get("custom",{}); v=d.get("vector",{}); f=d.get("fts",{})
    if expected=="local-treatment":
        ok=(d.get("provider")=="local" and c.get("searchMode")=="hybrid" and c.get("providerState",{}).get("mode")=="active" and v.get("enabled") is True and v.get("available") is True and v.get("index",{}).get("state")=="complete" and c.get("llamaCppRuntime",{}).get("state")=="ready")
    elif expected=="local-control":
        ok=(d.get("provider")=="local" and c.get("searchMode")=="hybrid" and c.get("providerState",{}).get("mode")=="active")
    else:
        ok=(d.get("provider")=="none" and c.get("searchMode")=="fts-only" and f.get("available") is True)
    if not ok:
        print(f"gate failed for {agent}: provider={d.get('provider')} mode={c.get('searchMode')} vector={v.get('available')} state={v.get('index',{}).get('state')} fts={f.get('available')}", file=sys.stderr)
        sys.exit(1)
except Exception as exc:
    print(f"gate parse failed for {agent}: {exc}", file=sys.stderr)
    sys.exit(1)
PY
}

for agent in agent7 agent8; do
  if ! check_gate "$agent" local-treatment; then
    printf 'skipped: local vector hard gate failed\n' > "$OUT/$agent.skipped"
    continue
  fi
  while IFS=$'\t' read -r qid query; do
    query="${query%$'\r'}"
    [[ -n "$qid" ]] || continue
    "$OC" memory search --agent "$agent" --query "$query" --max-results 6 --json > "$OUT/$agent-$qid.json" 2> "$OUT/$agent-$qid.stderr.log" || printf 'search_failed\n' > "$OUT/$agent-$qid.failed"
  done < "$SCRIPT_DIR/probes.tsv"
done

for agent in agent10 agent11; do
  if ! check_gate "$agent" fts-treatment; then
    printf 'skipped: FTS hard gate failed\n' > "$OUT/$agent.skipped"
    continue
  fi
  while IFS=$'\t' read -r qid query; do
    query="${query%$'\r'}"
    [[ -n "$qid" ]] || continue
    "$OC" memory search --agent "$agent" --query "$query" --max-results 6 --json > "$OUT/$agent-$qid.json" 2> "$OUT/$agent-$qid.stderr.log" || printf 'search_failed\n' > "$OUT/$agent-$qid.failed"
  done < "$SCRIPT_DIR/probes.tsv"
done

negative_query="$(awk -F '\t' '$1=="negative" {sub(/\r$/, "", $2); print $2}' "$SCRIPT_DIR/probes.tsv")"
for agent in agent9 agent12; do
  expected=local-control
  [[ "$agent" == "agent12" ]] && expected=fts-treatment
  if ! check_gate "$agent" "$expected"; then
    printf 'skipped: control backend gate failed\n' > "$OUT/$agent-negative.skipped"
    continue
  fi
  "$OC" memory search --agent "$agent" --query "$negative_query" --max-results 6 --json > "$OUT/$agent-negative.json" 2> "$OUT/$agent-negative.stderr.log" || printf 'search_failed\n' > "$OUT/$agent-negative.failed"
done

printf 'completed_at_utc=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$OUT/manifest.txt"
printf 'A7_SEARCH_DIR=%s\n' "$OUT"

