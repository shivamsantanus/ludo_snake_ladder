#!/usr/bin/env sh
# Joins the home-animation frames into a looping GIF and an MP4 per theme.
# Run from the project root after:
#   flutter test tool/screenshots/mockup_home_anim_test.dart
set -e
for mode in light dark; do
  dir=screenshots/mockups/home/anim/$mode
  out=screenshots/mockups/home/home_demo_$mode
  # Hold the finished screen for 1.5 s so the end state is readable.
  ffmpeg -y -loglevel error -framerate 25 -i "$dir/f_%03d.png" \
    -vf "tpad=stop_mode=clone:stop_duration=1.5,scale=540:-2" \
    -c:v libx264 -pix_fmt yuv420p "$out.mp4"
  ffmpeg -y -loglevel error -framerate 25 -i "$dir/f_%03d.png" \
    -vf "tpad=stop_mode=clone:stop_duration=1.5,fps=25,scale=360:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a" \
    -loop 0 "$out.gif"
  echo "$out.mp4 / .gif"
done
