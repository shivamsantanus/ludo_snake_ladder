"""Play wants 24-bit PNGs without alpha: flatten store/graphics/*.png in place."""
from pathlib import Path

from PIL import Image

for path in sorted(Path("store/graphics").glob("*.png")):
    image = Image.open(path)
    image.load()
    if image.mode == "RGBA" and image.getchannel("A").getextrema()[0] < 255:
        raise SystemExit(f"{path} has transparent pixels")
    image.convert("RGB").save(path, optimize=True)
    print(path.name, image.size, f"{path.stat().st_size // 1024} KB")
