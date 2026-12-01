#!/usr/bin/env python3
"""Increment 37: Resource Pack 3's cracked asphalt and desert sand, packed the
way Terrain3D wants its ground textures (2K WebP: colour with a height in
alpha, normal with roughness in alpha), beside the Poly Haven ones, for the
early zone's main road and beach. The pack has no height maps, so a height
is made from the colour's brightness, softened.

    python3 tools/make_zone_ground_textures.py
"""
import os
import numpy as np
from PIL import Image, ImageFilter

SRC = "assets/ashfall_pack_v3/textures/"
OUT = "assets/terrain/ashfall/"

for name in ["asphalt_cracked", "desert_sand"]:
    albedo = Image.open(SRC + name + "/albedo.png").convert("RGB")
    lum = albedo.convert("L").filter(ImageFilter.GaussianBlur(2))
    a = np.asarray(lum, np.float32)
    a = (a - a.min()) / max(1.0, a.max() - a.min()) * 255.0
    ah = albedo.copy()
    ah.putalpha(Image.fromarray(a.astype(np.uint8)))
    normal = Image.open(SRC + name + "/normal.png").convert("RGB")
    rough = Image.open(SRC + name + "/roughness.png").convert("L")
    nr = normal.copy()
    nr.putalpha(rough)
    os.makedirs(OUT, exist_ok=True)
    ah.save(OUT + name + "_albedo_height.webp", lossless=False, quality=90)
    nr.save(OUT + name + "_normal_rough.webp", lossless=False, quality=92)
    print("packed", name)
