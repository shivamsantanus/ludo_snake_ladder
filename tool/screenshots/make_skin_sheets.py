"""Joins the board-skin mockups into labelled side-by-side sheets.

Run after `flutter test tool/screenshots/mockup_board_skins_test.dart`:

    python tool/screenshots/make_skin_sheets.py

Writes screenshots/mockups/board_skins/sheet_{ludo,snakes}.png. Pass another
folder of `<letter>_<name>_{ludo,snakes}.png` renders to sheet those instead
(F2's token styles: screenshots/mockups/tokens/styles).
"""
import glob
import os
import sys

from PIL import Image, ImageDraw, ImageFont

DIR = os.path.join('screenshots', 'mockups', 'board_skins')
COLS = 4  # light + dark of two themes per row
SCALE = 0.5  # renders are 720x1600; shown at 360x800
LABEL_H = 44
GAP = 16


def font(size):
    for path in ('C:/Windows/Fonts/arialbd.ttf', 'arialbd.ttf'):
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            pass
    return ImageFont.load_default()


def sheet(game):
    files = sorted(glob.glob(os.path.join(DIR, f'*_{game}.png')))
    files = [f for f in files if not os.path.basename(f).startswith('sheet_')]
    if not files:
        return
    shots = []
    for f in files:
        im = Image.open(f).convert('RGB')
        im = im.resize((int(im.width * SCALE), int(im.height * SCALE)),
                       Image.LANCZOS)
        name = os.path.basename(f)[:-len(f'_{game}.png')]
        letter, _, rest = name.partition('_')
        shots.append((f'{letter}  {rest.replace("_", " ").title()}', im))
    w, h = shots[0][1].size
    rows = (len(shots) + COLS - 1) // COLS
    out = Image.new('RGB', (COLS * w + (COLS + 1) * GAP,
                            rows * (h + LABEL_H) + (rows + 1) * GAP),
                    (236, 232, 224))
    draw = ImageDraw.Draw(out)
    f = font(24)
    for i, (label, im) in enumerate(shots):
        x = GAP + (i % COLS) * (w + GAP)
        y = GAP + (i // COLS) * (h + LABEL_H + GAP)
        draw.text((x + 4, y + 8), label, fill=(40, 34, 28), font=f)
        out.paste(im, (x, y + LABEL_H))
    path = os.path.join(DIR, f'sheet_{game}.png')
    out.save(path)
    print('wrote', path)


if __name__ == '__main__':
    if len(sys.argv) > 1:
        DIR = sys.argv[1]
    sheet('ludo')
    sheet('snakes')
