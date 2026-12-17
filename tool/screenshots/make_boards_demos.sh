#!/usr/bin/env sh
# Joins the themed-board frames (30 fps) into demos. Run from the project root
# after:
#   flutter test tool/screenshots/board_looks_test.dart
# Makes, per theme, <theme>.mp4 (real speed twice, then half speed once),
# <theme>.gif (loops) and <theme>.png (a still just after the kill), plus
# all_themes.mp4 with every theme in turn.
set -e
base=screenshots/mockups/boards
list=$base/anim/list.txt
: > "$list"
for t in classic classic_night wood neon candy ocean; do
  dir=$base/anim/$t
  ffmpeg -y -loglevel error -framerate 30 -i "$dir/f_%03d.png" \
    -filter_complex "[0:v]scale='trunc(iw/2)*2':'trunc(ih/2)*2',split=3[a][b][c];[c]setpts=2*PTS[s];[a][b][s]concat=n=3:v=1[v]" \
    -map "[v]" -r 30 -c:v libx264 -pix_fmt yuv420p -crf 19 "$base/$t.mp4"
  ffmpeg -y -loglevel error -framerate 30 -i "$dir/f_%03d.png" \
    -vf "fps=20,scale=900:-1:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" \
    -loop 0 "$base/$t.gif"
  # Ludo at the kill, then S&L as the snake lets go and as a token climbs.
  ffmpeg -y -loglevel error -i "$dir/f_034.png" -i "$dir/f_061.png" -i "$dir/f_083.png" \
    -filter_complex "[0]crop=iw/2:ih:0:0[l];[1]crop=iw/2:ih:iw/2:0[r];[2]crop=iw/2:ih:iw/2:0[q];[l][r][q]hstack=inputs=3,null" \
    -frames:v 1 "$base/$t.png"
  echo "file '../$t.mp4'" >> "$list"
done
ffmpeg -y -loglevel error -f concat -safe 0 -i "$list" -c copy "$base/all_themes.mp4"
ls -la "$base"
