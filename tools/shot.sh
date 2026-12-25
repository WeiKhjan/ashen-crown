#!/usr/bin/env bash
# Run a scene with software Vulkan on a virtual screen: tools/shot.sh <scene> [-- args]
set -euo pipefail
cd "$(dirname "$0")/.."
scene=$1; shift
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json}
XDG_DATA_HOME="${XDG_DATA_HOME:-$(mktemp -d)}" xvfb-run -a -s "-screen 0 ${SCREEN:-1280x720}x24" \
  "${GODOT:-godot}" --path . --resolution "${SCREEN:-1280x720}" --audio-driver Dummy "$scene" "$@"
