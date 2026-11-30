#!/bin/bash
set -euo pipefail

SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! -d "${SCRIPT_DIRECTORY}/asset/generated/audio/music" ]] || [[ -z "$(ls -A "${SCRIPT_DIRECTORY}/asset/generated/audio/music" 2>/dev/null)" ]] || \
   [[ ! -d "${SCRIPT_DIRECTORY}/asset/generated/audio/sound" ]] || [[ -z "$(ls -A "${SCRIPT_DIRECTORY}/asset/generated/audio/sound" 2>/dev/null)" ]]; then
	echo "Error: Generated assets are missing. Run ./regenerate_assets.sh --all first." >&2
	exit 1
fi

godot
