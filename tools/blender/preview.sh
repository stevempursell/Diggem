#!/bin/sh
# Rebuild models and render previews: tools/blender/preview.sh PREFIX name [name ...]
B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"
ROOT="$(cd "$(dirname "$0")/../.." && pwd -W 2>/dev/null || pwd)"
PREFIX=$1; shift
"$B" --background --factory-startup --python "$ROOT/tools/blender/make_models.py" -- "$@" 2>&1 | grep -E "exported|Error|Traceback|line [0-9]+" 
FILES=""
for m in "$@"; do FILES="$FILES $ROOT/assets/models/$m.glb"; done
"$B" --background --factory-startup --python "$ROOT/tools/blender/render_preview.py" -- "$ROOT/timelapse/assets" "$PREFIX" $FILES 2>&1 | grep -E "rendered|Error|Traceback"
