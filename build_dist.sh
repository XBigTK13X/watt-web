#!/bin/bash
set -euo pipefail

SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! -d "${SCRIPT_DIRECTORY}/asset/generated/audio/music" ]] || [[ -z "$(ls -A "${SCRIPT_DIRECTORY}/asset/generated/audio/music" 2>/dev/null)" ]] || \
   [[ ! -d "${SCRIPT_DIRECTORY}/asset/generated/audio/sound" ]] || [[ -z "$(ls -A "${SCRIPT_DIRECTORY}/asset/generated/audio/sound" 2>/dev/null)" ]]; then
	echo "Error: Generated assets are missing. Run ./regenerate_assets.sh --all first." >&2
	exit 1
fi

OUTPUT_DIRECTORY="${SCRIPT_DIRECTORY}/dist"
PRESETS_FILE="${SCRIPT_DIRECTORY}/export_presets.cfg"
TEMPLATE_FILE="${SCRIPT_DIRECTORY}/export_presets.cfg.template"

BUILD_MODE="debug"
if [[ "${1:-}" == "--release" ]]; then
	BUILD_MODE="release"
elif [[ -n "${1:-}" ]]; then
	echo "Usage: $0 [--release]" >&2
	exit 1
fi

GODOT_BINARY="${GODOT_BINARY:-}"
if [[ -z "${GODOT_BINARY}" ]]; then
	if command -v godot >/dev/null 2>&1; then
		GODOT_BINARY="$(command -v godot)"
	elif command -v godot4 >/dev/null 2>&1; then
		GODOT_BINARY="$(command -v godot4)"
	else
		echo "Error: godot or godot4 not found in PATH. Set GODOT_BINARY to the Godot executable." >&2
		exit 1
	fi
fi

if [[ ! -f "${PRESETS_FILE}" ]]; then
	cp "${TEMPLATE_FILE}" "${PRESETS_FILE}"
fi

mkdir -p "${OUTPUT_DIRECTORY}"

LINUX_OUTPUT="${OUTPUT_DIRECTORY}/watt-web.x86_64"
ANDROID_OUTPUT="${OUTPUT_DIRECTORY}/watt-web.apk"

if [[ "${BUILD_MODE}" == "release" ]]; then
	"${GODOT_BINARY}" --headless --path "${SCRIPT_DIRECTORY}" --export-release "Linux" "${LINUX_OUTPUT}"
	"${GODOT_BINARY}" --headless --path "${SCRIPT_DIRECTORY}" --export-release "Android" "${ANDROID_OUTPUT}"
else
	"${GODOT_BINARY}" --headless --path "${SCRIPT_DIRECTORY}" --export-release "Linux" "${LINUX_OUTPUT}"
	"${GODOT_BINARY}" --headless --path "${SCRIPT_DIRECTORY}" --export-debug "Android" "${ANDROID_OUTPUT}"
fi

chmod +x "${LINUX_OUTPUT}"

echo "Created:"
echo "  ${LINUX_OUTPUT}"
echo "  ${ANDROID_OUTPUT}"
