#!/usr/bin/env bash
# Saves a game screenshot as the next numbered timelapse frame.
# Usage: tools/shot.sh [game args...]   e.g. tools/shot.sh --demo --run=20 --cam=0,3,10,0,-10
set -e
cd "$(dirname "$0")/.."
G="${GODOT:-/c/Users/Steve/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
n=$(ls timelapse/*.png 2>/dev/null | wc -l)
out="$(pwd -W 2>/dev/null || pwd)/timelapse/$(printf %03d $((n + 1)))_$(date +%Y%m%d-%H%M%S).png"
"$G" --path . -- --shot="$out" "$@" 2>&1 | grep -iE "error|saved" || true
