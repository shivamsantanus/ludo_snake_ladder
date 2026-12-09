#!/usr/bin/env sh
# Joins the F2 highlight frames into looping MP4 + GIF demos, and the token
# style stills into side-by-side sheets. Run from the project root after:
#   flutter test tool/screenshots/mockup_tokens_test.dart
set -e
base=screenshots/mockups/tokens
for name in highlights themes; do
  dir=$base/anim/$name
  out=$base/demo_$name
  # The 3.2 s render is whole loops, so the GIF loops seamlessly; the MP4
  # plays it three times.
  ffmpeg -y -loglevel error -stream_loop 2 -framerate 25 -i "$dir/f_%03d.png" \
    -vf "scale=540:-2" -c:v libx264 -pix_fmt yuv420p "$out.mp4"
  ffmpeg -y -loglevel error -framerate 25 -i "$dir/f_%03d.png" \
    -vf "fps=25,scale=360:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=sierra2_4a" \
    -loop 0 "$out.gif"
  echo "$out.mp4 / .gif"
done
python tool/screenshots/make_skin_sheets.py "$base/styles"
