#!/bin/sh
# Re-import the project headlessly and print script errors/warnings.
G=${GODOT:-/home/box/.local/share/codes.o7.desktop/game/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64}
cd "$(dirname "$0")/.." && timeout 120 $G --headless --import 2>&1 | grep -A2 -E "SCRIPT ERROR|ERROR|WARNING" | head -60
