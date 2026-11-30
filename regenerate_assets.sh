#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS_DIR="${SCRIPT_DIR}/tools"

uv --project "${TOOLS_DIR}" run python "${TOOLS_DIR}/build_assets.py" "$@"
if command -v godot >/dev/null 2>&1; then
    GODOT_BIN="$(command -v godot)"
    CLEAN_PATH="$(printf '%s' "${PATH}" | tr ':' '\n' | grep -vi 'android\|platform-tools' | paste -sd ':' -)"
    ANDROID_HOME="" ANDROID_SDK_ROOT="" PATH="${CLEAN_PATH:-/usr/local/bin:/usr/bin:/bin}" "${GODOT_BIN}" --headless --import --path "${SCRIPT_DIR}"
fi
python3 "${TOOLS_DIR}/validate_repo.py"
