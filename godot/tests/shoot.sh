#!/usr/bin/env bash
# usage: godot/tests/shoot.sh <out.png> <seconds> <WxH> [game args, e.g. --autoplay --phase=found --mobile]
# Runs scenes/main.tscn under xvfb with software GL and saves a PNG. GODOT env var = Godot 4.3 binary.
GODOT="${GODOT:-godot}"; OUT="$1"; WAIT="${2:-4}"; RES="${3:-1280x720}"; shift 3
cd "$(dirname "$0")/.."
W="${RES%x*}"; H="${RES#*x}"
SHOT_OUT="$OUT" SHOT_WAIT="$WAIT" timeout 300 xvfb-run -a -s "-screen 0 1400x1000x24" "$GODOT" --path . --rendering-driver opengl3 --resolution "${W}x${H}" res://scenes/main.tscn -- --shot "$@" 2>&1 | grep -v -E "audio|AudioServer|^\s*at:|^$" | tail -25
