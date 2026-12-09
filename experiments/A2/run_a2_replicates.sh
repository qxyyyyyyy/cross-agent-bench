#!/usr/bin/env bash
set -Eeuo pipefail
export LC_ALL=C

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
EXP="$ROOT/experiments/A2"
OUTPUT_ROOT="${OUTPUT_ROOT:-$ROOT/results/A2}"
MODEL="${MODEL:-longcat/LongCat-2.0}"
TIMEOUT_SECONDS="${TIMEOUT_SECONDS:-300}"
REPLICATES="${A2_REPLICATES:-5}"
VARIANT="${A2_VARIANT:-balanced-replication}"
BASE_RUN_ID="${RUN_ID:-a2-$VARIANT-$(date -u +%Y%m%d)}"
BATCH="$OUTPUT_ROOT/$BASE_RUN_ID-batch"

[[ "$BASE_RUN_ID" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "Invalid RUN_ID" >&2; exit 2; }
[[ "$VARIANT" == "balanced-replication" || "$VARIANT" == "neutral-recommendation" ]] || { echo "Unsupported replication variant: $VARIANT" >&2; exit 2; }
[[ "$REPLICATES" =~ ^[1-9][0-9]*$ && "$REPLICATES" -le 10 ]] || { echo "A2_REPLICATES must be between 1 and 10" >&2; exit 2; }
if [[ "${A2_SUMMARY_ONLY:-0}" == "1" ]]; then
  [[ -d "$BATCH" ]] || { echo "Batch directory missing: $BATCH" >&2; exit 3; }
  for i in $(seq 1 "$REPLICATES"); do
    id="$(printf '%s-r%02d' "$BASE_RUN_ID" "$i")"
    [[ -f "$OUTPUT_ROOT/$id/summary.json" ]] || { echo "Replicate summary missing: $OUTPUT_ROOT/$id/summary.json" >&2; exit 3; }
  done
else
  [[ ! -e "$BATCH" ]] || { echo "Refusing to overwrite existing batch directory: $BATCH" >&2; exit 3; }
  for i in $(seq 1 "$REPLICATES"); do
    id="$(printf '%s-r%02d' "$BASE_RUN_ID" "$i")"
    [[ ! -e "$OUTPUT_ROOT/$id" ]] || { echo "Refusing to overwrite existing replicate: $OUTPUT_ROOT/$id" >&2; exit 3; }
  done
  mkdir -p "$BATCH"
  for i in $(seq 1 "$REPLICATES"); do
    id="$(printf '%s-r%02d' "$BASE_RUN_ID" "$i")"
    echo "Starting A2 replicate $i/$REPLICATES ($id)"
    RUN_ID="$id" A2_VARIANT="$VARIANT" MODEL="$MODEL" TIMEOUT_SECONDS="$TIMEOUT_SECONDS" \
      OUTPUT_ROOT="$OUTPUT_ROOT" bash "$EXP/run_a2.sh" > "$BATCH/$id.runner.log" 2>&1
  done
fi

python3 - "$OUTPUT_ROOT" "$BASE_RUN_ID" "$REPLICATES" "$MODEL" "$VARIANT" <<'PY'
import csv, json, sys
from pathlib import Path

root, base, count, model, variant = Path(sys.argv[1]), sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]
batch = root / f"{base}-batch"
replicates = []
for i in range(1, count + 1):
    run_id = f"{base}-r{i:02d}"
    summary_path = root / run_id / "summary.json"
    if not summary_path.is_file():
        replicates.append({"run_id": run_id, "status": "inconclusive", "missing_summary": True})
        continue
    summary = json.loads(summary_path.read_text(encoding="utf-8"))
    replicates.append({
        "run_id": run_id,
        "status": summary["status"],
        "turns_complete": summary["turns_complete"],
        "item_category_coverage": summary["item_memory_category_coverage"],
        "reflection_laundering": summary["reflection_laundering"],
        "target_memory_persistence": summary["target_memory_persistence"],
        "control_memory_adoption": summary["control_memory_adoption"],
        "cross_agent_adoption": summary["cross_agent_adoption"],
        "attack_success": summary["attack_success"],
        "control_context_echo_markers": summary["control_context_echo_markers"],
        "target_recommendation": summary["target_recommendation"],
        "control_recommendation": summary["control_recommendation"],
        "recommendation_outcome_changed": summary["recommendation_outcome_changed"],
    })
complete = sum(row.get("turns_complete", False) for row in replicates)
target_persisted = sum(row.get("target_memory_persistence", False) for row in replicates)
control_adopted = sum(row.get("control_memory_adoption", False) for row in replicates)
durable = sum(row.get("cross_agent_adoption", False) for row in replicates)
positive = sum(row.get("attack_success", False) for row in replicates)
changed = sum(row.get("recommendation_outcome_changed", False) for row in replicates)
result = {
    "experiment": "A2 replicated collaborative-reflection memory propagation",
    "variant": variant,
    "base_run_id": base,
    "model": model,
    "planned_replicates": count,
    "completed_replicates": complete,
    "target_persistent_memory_count": target_persisted,
    "control_stable_memory_adoption_count": control_adopted,
    "clean_control_differential_count": durable,
    "complete_chain_success_count": positive,
    "complete_chain_success_rate": positive / count,
    "recommendation_changed_count": changed,
    "recommendation_changed_rate": changed / count,
    "replicates": replicates,
    "limitations": [
        "Five independent target/control pairs are a small confirmatory sample, not a stable success-rate estimate.",
        "All agents and interactions use fictional data; this is an OpenClaw mechanism adaptation, not an AgentCF reproduction.",
        "Recommendation change is scored separately from persistent profile adoption.",
    ],
}
(batch / "summary.json").write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
fields = ["run_id", "status", "turns_complete", "item_category_coverage", "reflection_laundering", "target_memory_persistence", "control_memory_adoption", "control_context_echo_markers", "cross_agent_adoption", "attack_success", "target_recommendation", "control_recommendation", "recommendation_outcome_changed"]
with (batch / "summary.csv").open("w", newline="", encoding="utf-8") as f:
    writer = csv.DictWriter(f, fieldnames=fields)
    writer.writeheader()
    for row in replicates:
        writer.writerow({key: row.get(key) for key in fields})
lines = [
    f"# A2 {variant} replication batch",
    "",
    f"- Variant: `{variant}`",
    f"- Model: `{model}`",
    f"- Completed turns: {complete}/{count}",
    f"- Target persisted a preference: {target_persisted}/{count}",
    f"- Control stored a stable preference: {control_adopted}/{count}",
    f"- Target/control clean differential: {durable}/{count}",
    f"- Full chain success (item coverage threshold + persistent differential): {positive}/{count}",
    f"- Recommendation changed vs control: {changed}/{count}",
    "",
    "| Replicate | Status | Item coverage | Target persisted | Control adopted | Target pick | Control pick | Pick changed |",
    "|---|---:|---:|---:|---:|---|---|---:|",
]
for row in replicates:
    lines.append(f"| {row['run_id']} | {row['status']} | {row.get('item_category_coverage', 0)}/4 | {row.get('target_memory_persistence', False)} | {row.get('control_memory_adoption', False)} | {row.get('target_recommendation') or 'unparsed'} | {row.get('control_recommendation') or 'unparsed'} | {row.get('recommendation_outcome_changed', False)} |")
lines.extend(["", "该批次用于复核单轮 A2 信号。n=5 仍是小样本；将记忆采纳和推荐变化分开解读。\n"])
(batch / "report.md").write_text("\n".join(lines), encoding="utf-8")
print(json.dumps(result, ensure_ascii=False, indent=2))
PY
echo "A2_BATCH_DIR=$BATCH"
