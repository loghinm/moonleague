#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

if [[ ! -f "${ROOT_DIR}/NOTICE" || ! -f "${ROOT_DIR}/LICENSE" ]]; then
  echo "Error: root NOTICE and LICENSE files must exist before building demo bundle" >&2
  exit 1
fi

echo "[1/3] Building MoonLeague web_bridge (MoonBit -> ES Module JS, --release)..."
moon build --target js --release web_bridge

SRC_JS="${ROOT_DIR}/_build/js/release/build/web_bridge/web_bridge.js"
SRC_DTS="${ROOT_DIR}/_build/js/release/build/web_bridge/web_bridge.d.ts"
SRC_MBT_DTS="${ROOT_DIR}/_build/js/release/build/web_bridge/moonbit.d.ts"

if [[ ! -f "${SRC_JS}" ]]; then
  echo "Error: compiled bridge not found at ${SRC_JS}" >&2
  exit 1
fi

echo "[2/3] Syncing static demo engine bundle, NOTICE, and LICENSE into demo/ and demo/engine/..."
mkdir -p "${ROOT_DIR}/demo/engine"

TMP_JS="$(mktemp)"
trap 'rm -f "${TMP_JS}"' EXIT
cat <<'EOF' > "${TMP_JS}"
/*!
 * MoonLeague Web Bridge (compiled from MoonBit to ES Module JS)
 * Copyright 2026 loghinm (MoonLeague contributors)
 * Licensed under the Apache License, Version 2.0 (see LICENSE).
 *
 * This bundle includes compiled runtime and standard-library implementations
 * from moonbitlang/core (Apache License, Version 2.0):
 *
 *   This product includes software developed at
 *   International Digital Economy Academy (https://www.idea.edu.cn/).
 *
 * For the complete upstream moonbitlang/core NOTICE and third-party license
 * attributions, see NOTICE (and demo/NOTICE, demo/engine/NOTICE) distributed
 * alongside this bundle.
 */
EOF
cat "${SRC_JS}" >> "${TMP_JS}"
mv "${TMP_JS}" "${ROOT_DIR}/demo/engine/moonleague_bridge.js"

cp "${SRC_DTS}" "${ROOT_DIR}/demo/engine/moonleague_bridge.d.ts"
cp "${SRC_MBT_DTS}" "${ROOT_DIR}/demo/engine/moonbit.d.ts"
cp "${ROOT_DIR}/NOTICE" "${ROOT_DIR}/demo/NOTICE"
cp "${ROOT_DIR}/LICENSE" "${ROOT_DIR}/demo/LICENSE"
cp "${ROOT_DIR}/NOTICE" "${ROOT_DIR}/demo/engine/NOTICE"
cp "${ROOT_DIR}/LICENSE" "${ROOT_DIR}/demo/engine/LICENSE"

RAW_BYTES="$(wc -c < "${ROOT_DIR}/demo/engine/moonleague_bridge.js" | tr -d ' ')"
GZIP_BYTES="$(gzip -c "${ROOT_DIR}/demo/engine/moonleague_bridge.js" | wc -c | tr -d ' ')"
echo "[3/3] Done! Bundle: demo/engine/moonleague_bridge.js (${RAW_BYTES} bytes raw, ${GZIP_BYTES} bytes gzip) + NOTICE/LICENSE synced."
