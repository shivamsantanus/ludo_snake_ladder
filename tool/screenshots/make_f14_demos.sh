#!/usr/bin/env sh
# Joins the F14 motion frames (50 fps) into demos per sheet. Run from the
# project root after:
#   flutter test tool/screenshots/mockup_f14_test.dart
# Per sheet: demo_<sheet>.mp4 (real speed, played 3x), demo_<sheet>_slow.mp4
# (half speed, 2x) and demo_<sheet>.gif (25 fps, loops).
set -e
base=screenshots/mockups/f14
for name in dice moves enter home capture real; do
  dir=$base/anim/$name
  out=$base/demo_$name
  ffmpeg -y -loglevel error -stream_loop 2 -framerate 50 -i "$dir/f_%03d.png" \
    -vf "scale='min(1920,iw)':-2" -c:v libx264 -pix_fmt yuv420p -crf 18 "$out.mp4"
  ffmpeg -y -loglevel error -stream_loop 1 -framerate 25 -i "$dir/f_%03d.png" \
    -vf "scale='min(1920,iw)':-2" -r 50 -c:v libx264 -pix_fmt yuv420p -crf 18 "${out}_slow.mp4"
  ffmpeg -y -loglevel error -framerate 50 -i "$dir/f_%03d.png" \
    -vf "fps=25,scale='min(1200,iw)':-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a" \
    -loop 0 "$out.gif"
  echo "$out.mp4 / _slow.mp4 / .gif"
done
