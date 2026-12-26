#!/usr/bin/env bash
# Downloads ONLY EuRoC V1_02_medium.bag (832 MB compressed) from ETH Research
# Collection's 5.7 GB vicon_room1.zip using a resumable HTTP Range request,
# inflates the raw deflate stream, verifies exact size & CRC32, and converts
# it to a ROS 2 bag using rosbags-convert.
set -euo pipefail

OUT_DIR="${1:-$HOME/odometry_ws/datasets/euroc_v1_02_medium}"
mkdir -p "$OUT_DIR"

URL="https://www.research-collection.ethz.ch/server/api/core/bitstreams/02ecda9a-298f-498b-970c-b7c44334d880/content"
DATA_START=264
DATA_END=872423274
EXPECTED_CSIZE=872423011
EXPECTED_USIZE=1251654819
EXPECTED_CRC="0x540b042f"

DEFLATE_FILE="$OUT_DIR/V1_02_medium.bag.deflate"
BAG1_FILE="$OUT_DIR/V1_02_medium.bag"
BAG2_DIR="$OUT_DIR/V1_02_medium_ros2"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ROSBAGS_CONVERT="$REPO_ROOT/../.venv/bin/rosbags-convert"

# 1. Resumable Range download (safe to Ctrl-C and re-run)
if [ ! -f "$BAG1_FILE" ]; then
  HAVE=0
  [ -f "$DEFLATE_FILE" ] && HAVE=$(stat -c%s "$DEFLATE_FILE")
  if [ "$HAVE" -lt "$EXPECTED_CSIZE" ]; then
    RANGE_START=$((DATA_START + HAVE))
    echo "[1/3] Downloading compressed stream bytes $RANGE_START-$DATA_END ($(( (EXPECTED_CSIZE - HAVE) / 1048576 )) MB remaining)..."
    curl -fL --retry 10 --retry-delay 5 \
      -r "${RANGE_START}-${DATA_END}" \
      "$URL" >> "$DEFLATE_FILE"
  fi

  ACTUAL_CSIZE=$(stat -c%s "$DEFLATE_FILE")
  if [ "$ACTUAL_CSIZE" -ne "$EXPECTED_CSIZE" ]; then
    echo "ERROR: Expected $EXPECTED_CSIZE bytes, got $ACTUAL_CSIZE. Re-run script to resume."
    exit 1
  fi

  # 2. Inflate raw deflate stream and verify exact size + CRC32
  echo "[2/3] Inflating and verifying CRC32..."
  python3 - "$DEFLATE_FILE" "$BAG1_FILE" "$EXPECTED_USIZE" "$EXPECTED_CRC" <<'PY'
import sys, zlib

src, dst, exp_size, exp_crc = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4], 16)
dec = zlib.decompressobj(-zlib.MAX_WBITS)
crc = 0
total = 0
with open(src, "rb") as fin, open(dst, "wb") as fout:
    while chunk := fin.read(4 * 1024 * 1024):
        out = dec.decompress(chunk)
        fout.write(out)
        crc = zlib.crc32(out, crc)
        total += len(out)
    tail = dec.flush()
    fout.write(tail)
    crc = zlib.crc32(tail, crc)
    total += len(tail)
crc &= 0xFFFFFFFF
print(f"Decompressed: {total} bytes (expected {exp_size}), CRC32: 0x{crc:08x} (expected 0x{exp_crc:08x})")
if total != exp_size or crc != exp_crc:
    raise SystemExit("Integrity check failed!")
PY
  echo "Verified OK! You can delete $DEFLATE_FILE to free 832 MB."
else
  echo "[1-2/3] $BAG1_FILE already exists, skipping download."
fi

# 3. Convert ROS 1 bag -> ROS 2 bag
if [ ! -d "$BAG2_DIR" ]; then
  echo "[3/3] Converting ROS 1 bag to ROS 2 format..."
  if [ ! -x "$ROSBAGS_CONVERT" ]; then
    ROSBAGS_CONVERT="$(command -v rosbags-convert)"
  fi
  "$ROSBAGS_CONVERT" --src "$BAG1_FILE" --dst "$BAG2_DIR"
else
  echo "[3/3] $BAG2_DIR already exists, skipping conversion."
fi

echo "Done! ROS 2 bag ready at: $BAG2_DIR"
