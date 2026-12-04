"""Convert original environment/object art and the cultivar catalog into Godot textures."""
import argparse
import hashlib
import json
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageColor, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/art"
TILE = 96
COLUMNS = 16


def sources(scene_path, item_path):
    scenes = Image.open(scene_path).convert("RGB")
    for i, name in enumerate(("cucumber-garden", "tomato-garden", "workshop", "market-square")):
        col, row = i % 2, i // 2
        width, height = scenes.width // 2, scenes.height // 2
        scene = scenes.crop((col * width + 4, row * height + 4,
                             (col + 1) * width - 4, (row + 1) * height - 4))
        scene.save(OUTPUT / f"{name}.webp", quality=89, method=6)

    items = Image.open(item_path).convert("RGB")
    names = ("cucumber", "tomato", "jar", "barrel", "seed", "fertilizer",
             "bottle", "herbs", "spade", "chest", "letter", "pot")
    for i, name in enumerate(names):
        col, row = i % 4, i // 4
        cell = items.crop((round(col * items.width / 4), round(row * items.height / 3),
                           round((col + 1) * items.width / 4), round((row + 1) * items.height / 3)))
        rgb = np.asarray(cell, dtype=np.int16)
        r, g, b = np.moveaxis(rgb, 2, 0)
        # Remove the production chroma key with a narrow edge transition.
        spill = np.minimum(r, b) - g
        key = (b > 140) & (r > 115) & (b >= r - 22) & (g < b * .70)
        alpha = np.where(key, np.clip((108 - spill) * 6, 0, 255), 255)
        alpha = np.where((r > 205) & (b > 200) & (g < 90), 0, alpha)
        rgb[:, :, 0] = np.where(key, np.minimum(r, (g + 64)), r)
        rgb[:, :, 2] = np.where(key, np.minimum(b, (g + 48)), b)
        rgba = Image.fromarray(np.dstack((rgb, alpha)).astype(np.uint8), "RGBA")
        rgba = rgba.crop(rgba.getbbox())
        rgba.thumbnail((246, 246), Image.Resampling.LANCZOS)
        rgba.save(OUTPUT / f"{name}.png", optimize=True)


def cultivar(base, key, data):
    rng = random.Random(int.from_bytes(hashlib.sha256(key.encode()).digest()[:8], "big"))
    tomato = data.get("family") == "tomato"
    color = np.array(ImageColor.getrgb("#" + data["color"].removeprefix("#")), dtype=float)
    img = base.copy()
    if not tomato:
        img = img.rotate(-37, Image.Resampling.BICUBIC, expand=True)
        img = img.crop(img.getbbox())
    width, height = ((int(rng.uniform(100, 144)), int(rng.uniform(96, 150))) if tomato
                     else (int(rng.uniform(108, 152)), int(rng.uniform(45, 82))))
    if key in ("purple", "glass_tomato"):
        width = 132
    img = img.resize((width, height), Image.Resampling.LANCZOS)
    a = np.array(img, dtype=float)
    light = (a[:, :, 0] * .299 + a[:, :, 1] * .587 + a[:, :, 2] * .114)
    neutral = light[:, :, None]
    mix = (.25 + rng.random() * .35) if key not in ("purple", "glass_tomato") else .91
    if tomato:
        mix = np.broadcast_to(mix, (height, width)).copy()
        mix[:height // 4, :][(a[:height // 4, :, 1] > a[:height // 4, :, 0])] *= .25
        mix = mix[:, :, None]
    tone = color[None, None, :] * (.45 + neutral / 185) + (neutral / 255) ** 5 * 38
    a[:, :, :3] = a[:, :, :3] * (1 - mix) + tone * mix
    result = Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")
    layer = Image.new("RGBA", result.size)
    brush = ImageDraw.Draw(layer)
    rarity = data.get("rarity", "Common")
    pattern = data.get("pattern", rng.randrange(9))
    for index in range(7 if rarity in ("Secret", "Divine", "Mythic") else 4):
        x = rng.randint(width // 5, width * 4 // 5)
        y = rng.randint(height // 3, height * 2 // 3)
        if result.getpixel((x, y))[3] < 210:
            continue
        tint = (244, 226, 171, 104)
        if rarity == "Secret":
            tint = (242, 199, 249, 213)
        if pattern in (0, 4, 8) or rarity == "Secret":
            brush.line((x - 3, y, x + 3, y), fill=tint, width=2)
            brush.line((x, y - 3, x, y + 3), fill=tint, width=2)
        elif pattern in (1, 5, 7):
            brush.arc((x - 6, y - 2, x + 6, y + 4), 180, 360, fill=tint, width=2)
        else:
            brush.ellipse((x - 2, y - 1, x + 2, y + 1), fill=tint)
    result = Image.alpha_composite(result, layer)
    result = result.rotate(rng.uniform(-40, -12) if not tomato else rng.uniform(-13, 13),
                           Image.Resampling.BICUBIC, expand=True)
    result = result.crop(result.getbbox())
    result.thumbnail((TILE - 12, TILE - 12), Image.Resampling.LANCZOS)
    return result


def plant_atlas():
    base = json.loads((ROOT / "data/catalog.json").read_text())["crops"]
    base.update(json.loads((ROOT / "data/beyond.json").read_text())["crops"])
    atlas = Image.new("RGBA", (TILE * COLUMNS, TILE * ((len(base) + COLUMNS - 1) // COLUMNS)))
    source = {kind: Image.open(OUTPUT / f"{kind}.png").convert("RGBA") for kind in ("tomato", "cucumber")}
    coords = {}
    for i, (key, data) in enumerate(base.items()):
        kind = "tomato" if data.get("family") == "tomato" else "cucumber"
        tex = cultivar(source[kind], key, data)
        x, y = (i % COLUMNS) * TILE, (i // COLUMNS) * TILE
        atlas.alpha_composite(tex, (x + (TILE - tex.width) // 2, y + (TILE - tex.height) // 2))
        coords[key] = [x, y, TILE, TILE]
    atlas.save(OUTPUT / "cultivars.webp", lossless=True, method=5)
    (OUTPUT / "cultivars.json").write_text(json.dumps(coords, separators=(",", ":")) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--scenes", type=Path)
    parser.add_argument("--items", type=Path)
    args = parser.parse_args()
    OUTPUT.mkdir(parents=True, exist_ok=True)
    if args.scenes and args.items:
        sources(args.scenes, args.items)
    plant_atlas()
