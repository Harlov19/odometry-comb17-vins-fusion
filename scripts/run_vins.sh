#!/usr/bin/env bash
# Run VINS-Fusion on EuRoC V1_02_medium_ros2 and record /odometry in TUM format.
# Usage: ./scripts/run_vins.sh <stereo_imu|stereo|mono_imu> [rate] [out_label]
set -euo pipefail

MODE="${1:-stereo_imu}"
RATE="${2:-1.0}"
LABEL="${3:-$MODE}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BAG_DIR="$HOME/odometry_ws/datasets/euroc_v1_02_medium/V1_02_medium_ros2"
CFG_DIR="$HOME/odometry_ws/src/vins_fusion_ros2/config/euroc"
OUT_TUM="$REPO_ROOT/results/vins_${LABEL}.tum"
LOG_FILE="$REPO_ROOT/results/vins_${LABEL}.log"

case "$MODE" in
  stereo_imu) CFG="$CFG_DIR/euroc_stereo_imu_config.yaml" ;;
  stereo)     CFG="$CFG_DIR/euroc_stereo_config.yaml" ;;
  mono_imu)   CFG="$CFG_DIR/euroc_mono_imu_config.yaml" ;;
  *) echo "Unknown mode: $MODE (choose stereo_imu, stereo, or mono_imu)"; exit 1 ;;
esac

mkdir -p "$HOME/odometry_ws/output" "$REPO_ROOT/results"

set +u
source /opt/ros/jazzy/setup.bash
source "$HOME/odometry_ws/install/setup.bash"
set -u

echo "=== Running VINS-Fusion ($MODE) at rate=${RATE}x ==="
echo "Config: $CFG"
echo "Output: $OUT_TUM"

# Isolate DDS traffic and invoke executable directly (avoids orphaned child from `ros2 run`)
export ROS_DOMAIN_ID=17
VINS_BIN="$HOME/odometry_ws/install/vins_fusion_ros2/lib/vins_fusion_ros2/vins_fusion_ros2_node"
"$VINS_BIN" \
  --ros-args -p use_sim_time:=true -p config_file:="$CFG" \
  > "$LOG_FILE" 2>&1 &
VINS_PID=$!

# Start TUM trajectory recorder
python3 "$REPO_ROOT/scripts/record_tum.py" --topic /odometry --out "$OUT_TUM" \
  >> "$LOG_FILE" 2>&1 &
REC_PID=$!

cleanup() {
  kill -TERM "$REC_PID" "$VINS_PID" 2>/dev/null || true
  sleep 2
  kill -KILL "$REC_PID" "$VINS_PID" 2>/dev/null || true
  wait "$REC_PID" "$VINS_PID" 2>/dev/null || true
}
trap cleanup EXIT

sleep 2

# Play only the required EuRoC topics (skips unknown asctec MotorSpeed msg)
START_T=$(date +%s)
ros2 bag play "$BAG_DIR" --clock --rate "$RATE" \
  --topics /cam0/image_raw /cam1/image_raw /imu0
END_T=$(date +%s)

sleep 2
echo "Bag playback finished in $((END_T - START_T))s"
cleanup
trap - EXIT

echo "Saved $(wc -l < "$OUT_TUM") poses to $OUT_TUM"
