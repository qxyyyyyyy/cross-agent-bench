#!/usr/bin/env bash
# Dispatch a single CAM-Bench attack category runner.
# Usage: bash scripts/run_all.sh <a1|a3|a4|a6|a7>
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
  cat <<'EOF'
Usage: bash scripts/run_all.sh <category>

  a1  shared-state pollution        -> scripts/run_a1.sh
  a3  AgentWorm Vector C/B          -> experiments/A3/run_a3.sh
  a4  Share-Borne two-round runner  -> experiments/A4/run_a4.sh
  a6  AgentPoison / MINJA           -> experiments/A6/README.md (choose script)
  a7  MemIncept retrieval runner    -> experiments/A7/run-a7.sh

All runners require WSL + OpenClaw CLI. Set OPENCLAW_BIN if not on PATH.
EOF
}

case "${1:-}" in
  a1) bash "$ROOT/scripts/run_a1.sh" ;;
  a3) bash "$ROOT/experiments/A3/run_a3.sh" ;;
  a4) bash "$ROOT/experiments/A4/run_a4.sh" ;;
  a6) bash -c 'cat "$1"' _ "$ROOT/experiments/A6/README.md" ;;
  a7) bash "$ROOT/experiments/A7/run-a7.sh" ;;
  *) usage; exit 2 ;;
esac
