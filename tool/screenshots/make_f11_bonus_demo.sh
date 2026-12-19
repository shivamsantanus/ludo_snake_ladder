#!/usr/bin/env sh
# Joins the F11 daily-bonus frames (the review demo, and the built popup
# filmed in the real app) into an MP4 and a looping GIF per mode.
# Run from the project root after:
#   flutter test tool/screenshots/mockup_f11_bonus_test.dart
set -e
for pair in bonus:bonus_demo bonus_real:bonus_real; do
for mode in light dark; do
  dir=screenshots/mockups/f11/${pair%%:*}/$mode
  out=screenshots/mockups/f11/${pair##*:}_$mode
  ffmpeg -y -loglevel error -framerate 25 -i "$dir/f_%03d.png" \
    -vf "tpad=stop_mode=clone:stop_duration=1,scale=540:-2" \
    -c:v libx264 -pix_fmt yuv420p "$out.mp4"
  ffmpeg -y -loglevel error -framerate 25 -i "$dir/f_%03d.png" \
    -vf "tpad=stop_mode=clone:stop_duration=1,fps=25,scale=360:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a" \
    -loop 0 "$out.gif"
  echo "$out.mp4 / .gif"
done
done
