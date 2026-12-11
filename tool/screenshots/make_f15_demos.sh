#!/usr/bin/env sh
# Joins the F15 Candy highlight frames into looping MP4 + GIF demos. Run from
# the project root after:
#   flutter test tool/screenshots/mockup_f15_test.dart
set -e
base=screenshots/mockups/f15
for name in candy candy_zoom; do
  dir=$base/anim/$name
  out=$base/demo_$name
  # 3.2 s is whole loops, so the GIF loops seamlessly; the MP4 plays it 3x.
  ffmpeg -y -loglevel error -stream_loop 2 -framerate 25 -i "$dir/f_%03d.png" \
    -vf "scale=1080:-2" -c:v libx264 -pix_fmt yuv420p "$out.mp4"
  ffmpeg -y -loglevel error -framerate 25 -i "$dir/f_%03d.png" \
    -vf "fps=25,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a" \
    -loop 0 "$out.gif"
  echo "$out.mp4 / .gif"
done
