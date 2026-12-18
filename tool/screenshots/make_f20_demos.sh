#!/usr/bin/env sh
# Joins the F20 pause-snake frames (30 fps) into demos. Run from the project
# root after:
#   flutter test tool/screenshots/mockup_f20_snake_test.dart
# Makes screenshots/mockups/f20/demo_<set>.mp4 (real speed, played 2x) and
# .gif (15 fps, loops).
set -e
base=screenshots/mockups/f20
for set in snakes_light ludo_dark; do
  in="$base/anim/$set/f_%03d.png"
  out="$base/demo_$set"
  ffmpeg -y -loglevel error -stream_loop 1 -framerate 30 -i "$in" \
    -vf "scale=trunc(iw/2)*2:trunc(ih/2)*2" -c:v libx264 -pix_fmt yuv420p -crf 18 "$out.mp4"
  ffmpeg -y -loglevel error -framerate 30 -i "$in" \
    -vf "fps=15,scale=1000:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a" \
    -loop 0 "$out.gif"
  echo "$out.mp4 / .gif"
done
