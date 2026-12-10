"""Optional export: split the original PNG atlases into individual transparent PNG files.
Run from repository root with Python 3 and Pillow. Godot uses the atlases directly.
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
PORTRAITS = ROOT / "assets/ui/portraits"
for sex in ("male", "female"):
    with Image.open(PORTRAITS / "atlases" / f"{sex}.png") as source:
        image = source.convert("RGBA")
        w, h = image.size
        if w % 4 or h % 6:
            raise ValueError(f"{sex}: non-uniform atlas {image.size}")
        output = PORTRAITS / sex
        output.mkdir(parents=True, exist_ok=True)
        for i in range(24):
            x, y = i % 4, i // 4
            group = ("young", "adult", "mature", "senior")[i // 6]
            portrait = image.crop((x*w//4, y*h//6, (x+1)*w//4, (y+1)*h//6))
            portrait.save(output / f"{group}_{i%6+1:02}.png")
print("48 portraits exported; source atlases unchanged.")
