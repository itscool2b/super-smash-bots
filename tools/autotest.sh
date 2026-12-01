#!/bin/sh
# Runs N headless 5-CPU matches in parallel and prints each result: tools/autotest.sh [N]
G=${GODOT:-/home/box/.local/share/codes.o7.desktop/game/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64}
cd "$(dirname "$0")/.."
N=${1:-4}
for i in $(seq 1 $N); do
  timeout 300 $G --headless --fixed-fps 60 -- --autotest > /tmp/ssb_auto_$i.txt 2>&1 &
done
wait
for i in $(seq 1 $N); do grep -E "AUTOTEST|#|ERROR" /tmp/ssb_auto_$i.txt | grep -v "^$" | head -12; done
