#!/bin/sh
# Offline trailer footage with Godot Movie Maker (locked 60 fps, independent of machine speed).
#   tools/render_demo.sh <out.avi> <stage> <lead-fighter> <seed> [--menus|--menus-only]
# Renders an all-CPU (Hard, showcase-tuned) 2-stock match at 1920x1080 into an MJPEG+PCM AVI.
# Needs an X display that fits 1920x1080 (e.g. `Xvfb :77 -screen 0 1920x1080x24 &; DISPLAY=:77`).
# Movie Maker settings (window size, MJPEG quality) come from a temporary override.cfg that is
# removed afterwards, so project.godot and the web export are untouched.
# Pick seeds with headless dry runs first:  godot --headless --fixed-fps 60 -- --autotest --demoai \
#   --cpu=2 --stocks=2 --stage=<stage> --fighter=<lead> --seed=<n> --nopuppets
G=${GODOT:-/home/box/.local/share/codes.o7.desktop/game/godot/4.7.2/Godot_v4.7.2-stable_linux.x86_64}
cd "$(dirname "$0")/.."
OUT=$(realpath -m "$1"); STAGE=$2; LEAD=$3; SEED=$4; EXTRA=$5
CFG=override.cfg
[ -e "$CFG" ] && { echo "override.cfg already exists; refusing to clobber it" >&2; exit 1; }
printf '[display]\n\nwindow/size/window_width_override=1920\nwindow/size/window_height_override=1080\n\n[editor]\n\nmovie_writer/mjpeg_quality=0.95\nmovie_writer/mix_rate=48000\n' > "$CFG"
trap 'rm -f "$CFG"' EXIT
"$G" --path . --write-movie "$OUT" --fixed-fps 60 --resolution 1920x1080 --position 0,0 -- \
  --demo $EXTRA --cpu=2 --stocks=2 --stage="$STAGE" --fighter="$LEAD" --seed="$SEED"
