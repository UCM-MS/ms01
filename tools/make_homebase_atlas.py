#!/usr/bin/env python3
"""Atlas základne: atlas stanice, v ktorom sú podlaha, strop a steny nahradené
textúrami z Industrial Cyberpunk 3D Tilepack (Slippers, CC0). Svietiace dlaždice
(svetlá, pásy, obrazovky) ostávajú zo stanice, aby sedela mapa žiarenia.

Spustenie z koreňa projektu:  python tools/make_homebase_atlas.py [cesta k zipu]
Potrebuje:                    pip install pillow
"""
import io
import json
import os
import struct
import sys
import zipfile

from PIL import Image, ImageStat

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "assets", "textures")
ZIP = r"C:\Users\tobil\Desktop\multimedialneassets\GLB_industrial_cyberpunk_tilepack_v1.01.zip"
TILE = 64

# dlaždica atlasu (poradie ako v level_builder.gd) -> (dielik z balíka, výrez 0..1)
TILES = {
    0: ("marked_metal_walkway", (0.12, 0.0, 0.88, 0.76)),  # podlaha bez žltých pásov
    1: ("grated_power_floor", (0, 0, 1, 1)),
    2: ("marked_metal_walkway", (0, 0, 1, 1)),             # výstražná podlaha pri dverách
    3: ("concrete_ceiling_tiles", (0, 0, 1, 1)),
    5: ("reinforced_metal_wall", (0, 0, 1, 1)),
    10: ("cable_panel", (0, 0, 1, 1)),
    14: ("riveted_electricity_panel", (0, 0, 1, 1)),
}


def base_color(archive, name):
    """Prečíta základnú farbu (baseColorTexture) prvého materiálu z GLB v zipe."""
    path = next(p for p in archive.namelist() if p.endswith("/" + name + ".glb") or p.endswith(name + ".glb"))
    data = archive.read(path)
    length = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20:20 + length])
    binary = 20 + length + 8
    texture = gltf["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    view = gltf["bufferViews"][gltf["images"][gltf["textures"][texture]["source"]]["bufferView"]]
    start = binary + view.get("byteOffset", 0)
    return Image.open(io.BytesIO(data[start:start + view["byteLength"]])).convert("RGB")


def main():
    zip_path = sys.argv[1] if len(sys.argv) > 1 else ZIP
    atlas = Image.open(os.path.join(TEX, "station_albedo.png")).convert("RGB")
    with zipfile.ZipFile(zip_path) as archive:
        for tile, (name, crop) in TILES.items():
            image = base_color(archive, name)
            w, h = image.size
            image = image.crop((int(crop[0] * w), int(crop[1] * h), int(crop[2] * w), int(crop[3] * h)))
            image = image.resize((TILE, TILE), Image.LANCZOS)
            x, y = tile % 4 * TILE, tile // 4 * TILE
            # Jas ako pôvodná dlaždica: farbu a svetlo dodajú farby vrcholov miestnosti.
            old = sum(ImageStat.Stat(atlas.crop((x, y, x + TILE, y + TILE))).mean) / 3
            new = sum(ImageStat.Stat(image).mean) / 3
            image = image.point(lambda v: min(255, int(v * old * 1.25 / max(new, 1))))
            atlas.paste(image, (x, y))
    atlas.save(os.path.join(TEX, "homebase_albedo.png"))


if __name__ == "__main__":
    main()
