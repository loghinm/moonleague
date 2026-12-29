#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

echo "[1/3] Building MoonLeague web_bridge (MoonBit -> ES Module JS, --release)..."
moon build --target js --release web_bridge

SRC_JS="${ROOT_DIR}/_build/js/release/build/web_bridge/web_bridge.js"
SRC_DTS="${ROOT_DIR}/_build/js/release/build/web_bridge/web_bridge.d.ts"
SRC_MBT_DTS="${ROOT_DIR}/_build/js/release/build/web_bridge/moonbit.d.ts"

if [[ ! -f "${SRC_JS}" ]]; then
  echo "Error: compiled bridge not found at ${SRC_JS}" >&2
  exit 1
fi

echo "[2/3] Syncing static demo engine bundle into demo/engine/..."
mkdir -p "${ROOT_DIR}/demo/engine"
cp "${SRC_JS}" "${ROOT_DIR}/demo/engine/moonleague_bridge.js"
cp "${SRC_DTS}" "${ROOT_DIR}/demo/engine/moonleague_bridge.d.ts"
cp "${SRC_MBT_DTS}" "${ROOT_DIR}/demo/engine/moonbit.d.ts"

RAW_BYTES="$(wc -c < "${ROOT_DIR}/demo/engine/moonleague_bridge.js" | tr -d ' ')"
GZIP_BYTES="$(gzip -c "${ROOT_DIR}/demo/engine/moonleague_bridge.js" | wc -c | tr -d ' ')"
echo "[3/3] Done! Bundle: demo/engine/moonleague_bridge.js (${RAW_BYTES} bytes raw, ${GZIP_BYTES} bytes gzip)"
