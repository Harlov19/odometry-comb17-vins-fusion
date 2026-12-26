#!/usr/bin/env bash
# Evaluate a TUM trajectory estimate against ground truth using evo.
# Usage: ./scripts/eval_evo.sh <est_tum> <label> [gt_tum]
set -euo pipefail

if [ $# -lt 2 ]; then
  echo "Usage: $0 <est.tum> <label> [gt.tum]"
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EST="$1"
LABEL="$2"
GT="${3:-$REPO_ROOT/results/V1_02_medium_gt.tum}"
EVO_BIN="$REPO_ROOT/../.venv/bin"

mkdir -p "$REPO_ROOT/results" "$REPO_ROOT/plots"
rm -f "$REPO_ROOT/plots/${LABEL}_ape_"*.png "$REPO_ROOT/plots/${LABEL}_rpe_"*.png "$REPO_ROOT/plots/${LABEL}_traj_"*.png "$REPO_ROOT/results/${LABEL}_ape.zip" "$REPO_ROOT/results/${LABEL}_rpe.zip"

echo "=== ATE (SE(3) aligned) for $LABEL ==="
"$EVO_BIN/evo_ape" tum "$GT" "$EST" -a -v \
  --save_plot "$REPO_ROOT/plots/${LABEL}_ape.png" \
  --plot_mode xy \
  --save_results "$REPO_ROOT/results/${LABEL}_ape.zip" \
  | tee "$REPO_ROOT/results/${LABEL}_ape.txt"

echo "=== RPE (SE(3) aligned, 1 m delta) for $LABEL ==="
"$EVO_BIN/evo_rpe" tum "$GT" "$EST" -a -v --delta 1 --delta_unit m \
  --save_plot "$REPO_ROOT/plots/${LABEL}_rpe.png" \
  --plot_mode xy \
  --save_results "$REPO_ROOT/results/${LABEL}_rpe.zip" \
  | tee "$REPO_ROOT/results/${LABEL}_rpe.txt"

echo "=== Trajectory overlay plot for $LABEL ==="
"$EVO_BIN/evo_traj" tum "$EST" --ref="$GT" -a -v \
  --save_plot "$REPO_ROOT/plots/${LABEL}_traj.png" \
  --plot_mode xyz

echo "Saved metrics to results/${LABEL}_{ape,rpe}.txt and plots to plots/${LABEL}_{ape,rpe,traj}.png"
