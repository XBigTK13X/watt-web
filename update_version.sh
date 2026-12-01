#!/bin/bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
	echo "Usage: $0 <version|--major|--minor|--patch>" >&2
	exit 1
fi

SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_FILE="${SCRIPT_DIRECTORY}/project.godot"
TEMPLATE_PRESETS_FILE="${SCRIPT_DIRECTORY}/export_presets.cfg.template"
LOCAL_PRESETS_FILE="${SCRIPT_DIRECTORY}/export_presets.cfg"

if [[ ! -f "${PROJECT_FILE}" ]]; then
	echo "Error: Missing ${PROJECT_FILE}" >&2
	exit 1
fi

CURRENT_VERSION="$(sed -n 's/^config\/version="\([^"]*\)"$/\1/p' "${PROJECT_FILE}" | head -n 1)"
if [[ -z "${CURRENT_VERSION}" ]]; then
	echo "Error: config/version not found in ${PROJECT_FILE}" >&2
	exit 1
fi

ARGUMENT="$1"
NEW_VERSION=""

if [[ "${ARGUMENT}" == "--major" ]] || [[ "${ARGUMENT}" == "--minor" ]] || [[ "${ARGUMENT}" == "--patch" ]]; then
	if [[ ! "${CURRENT_VERSION}" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
		echo "Error: Current version '${CURRENT_VERSION}' is not in X.Y.Z format" >&2
		exit 1
	fi
	MAJOR_NUMBER="${BASH_REMATCH[1]}"
	MINOR_NUMBER="${BASH_REMATCH[2]}"
	PATCH_NUMBER="${BASH_REMATCH[3]}"
	if [[ "${ARGUMENT}" == "--major" ]]; then
		MAJOR_NUMBER="$((MAJOR_NUMBER + 1))"
		MINOR_NUMBER="0"
		PATCH_NUMBER="0"
	elif [[ "${ARGUMENT}" == "--minor" ]]; then
		MINOR_NUMBER="$((MINOR_NUMBER + 1))"
		PATCH_NUMBER="0"
	else
		PATCH_NUMBER="$((PATCH_NUMBER + 1))"
	fi
	NEW_VERSION="${MAJOR_NUMBER}.${MINOR_NUMBER}.${PATCH_NUMBER}"
else
	if [[ ! "${ARGUMENT}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
		echo "Error: Version '${ARGUMENT}' must be in X.Y.Z format" >&2
		exit 1
	fi
	NEW_VERSION="${ARGUMENT}"
fi

sed -i "s/^config\/version=\"[^\"]*\"$/config\/version=\"${NEW_VERSION}\"/" "${PROJECT_FILE}"

update_presets_file() {
	local presets_path="$1"
	if [[ ! -f "${presets_path}" ]]; then
		return
	fi
	local current_code
	current_code="$(sed -n 's/^version\/code=\([0-9][0-9]*\)$/\1/p' "${presets_path}" | head -n 1)"
	if [[ -z "${current_code}" ]]; then
		echo "Error: version/code not found in ${presets_path}" >&2
		exit 1
	fi
	local next_code="$((current_code + 1))"
	sed -i "s/^version\/code=[0-9][0-9]*$/version\/code=${next_code}/" "${presets_path}"
	sed -i "s/^version\/name=\"[^\"]*\"$/version\/name=\"${NEW_VERSION}\"/" "${presets_path}"
	echo "Updated ${presets_path}: version/name=${NEW_VERSION}, version/code=${next_code}"
}

update_presets_file "${TEMPLATE_PRESETS_FILE}"
update_presets_file "${LOCAL_PRESETS_FILE}"

echo "Updated version: ${CURRENT_VERSION} -> ${NEW_VERSION}"
