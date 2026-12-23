#!/usr/bin/env bash
# Run a scene headlessly under xvfb (software GL) and save a screenshot.
# usage: godot/tools/shot.sh <scene.tscn> <out.png> [seconds] [extra user args after --]
# GODOT env var points at the Godot 4.3 binary.
set -e
GODOT="${GODOT:-godot}"
SCENE="${1:-res://scenes/main.tscn}"; OUT="${2:-/tmp/shot.png}"; WAIT="${3:-3}"; shift 3 2>/dev/null || true
cd "$(dirname "$0")/.."
[ -d .godot ] || timeout 180 "$GODOT" --headless --path . --import >/dev/null 2>&1 || true   # first run: import assets and register class_names
SHOT_OUT="$OUT" SHOT_WAIT="$WAIT" timeout 240 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 --resolution 1280x720 "$SCENE" -- --shot "$@" 2>&1 | grep -v -E "audio|AudioServer|^\s*at:|^$" | tail -20
