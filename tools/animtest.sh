#!/bin/sh
# Animation coverage: clip/frame-data checks plus per-frame invariants during a seeded match,
# then proves animation never changes combat (same seed with and without puppets -> same result).
G=${GODOT:-/home/box/.local/share/codes.o7.desktop/game/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64}
cd "$(dirname "$0")/.."
SEED=${1:-7}
timeout 300 $G --headless --fixed-fps 60 -- --animtest --seed=$SEED 2>&1 | grep -E "ANIMTEST|ERROR"
timeout 300 $G --headless --fixed-fps 60 -- --autotest --seed=$SEED 2>/dev/null | grep -E "AUTOTEST|#|KO f=" > /tmp/ssb_anim_a.txt &
timeout 300 $G --headless --fixed-fps 60 -- --autotest --seed=$SEED --nopuppets 2>/dev/null | grep -E "AUTOTEST|#|KO f=" > /tmp/ssb_anim_b.txt &
wait
if diff -q /tmp/ssb_anim_a.txt /tmp/ssb_anim_b.txt > /dev/null && [ -s /tmp/ssb_anim_a.txt ]; then
  echo "DETERMINISM PASS: seed $SEED gives identical combat with and without puppets ($(wc -l < /tmp/ssb_anim_a.txt) lines)"
else
  echo "DETERMINISM FAIL"; diff /tmp/ssb_anim_a.txt /tmp/ssb_anim_b.txt | head
fi
