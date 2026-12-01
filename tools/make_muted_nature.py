#!/usr/bin/env python3
"""Increment 36: the nature kit's colours, brought toward the real world.

The Stylized Nature MegaKit's textures are flat, bright cartoon colours. This
makes a second set beside them (assets/nature/quaternius/muted/, the
originals are left as they are): leaves become olive and dark greens with
some variation in them, the red twisted-tree leaves turn green, the bark
goes grey-brown, grass turns to greens and straw, flowers fade, and the rocks
go grey with grit. The look test loads these in place of the originals.

    python3 tools/make_muted_nature.py
"""
import os
import numpy as np
from PIL import Image

SRC = os.path.join(os.path.dirname(__file__), "..", "assets", "nature", "quaternius")
OUT = os.path.join(SRC, "muted")

# name: (hue to move toward in degrees or None, how far toward it, saturation x, value x, variation)
GRADES = {
    "Leaves_NormalTree_C.png": (88, 0.7, 0.62, 0.58, 0.16),
    "Leaves_TwistedTree_C.png": (78, 1.0, 0.5, 0.62, 0.16),   # the red leaves, green
    "Leaf_Pine_C.png": (118, 0.6, 0.62, 0.62, 0.14),
    "Leaves.png": (85, 0.45, 0.55, 0.7, 0.12),
    "Grass.png": (70, 0.4, 0.55, 0.72, 0.0),
    "Flowers.png": (None, 0.0, 0.5, 0.78, 0.06),
    "Bark_NormalTree.png": (28, 0.3, 0.38, 0.72, 0.1),
    "Bark_TwistedTree.png": (None, 0.0, 0.7, 0.9, 0.08),
    "Bark_DeadTree.png": (None, 0.0, 0.5, 1.12, 0.08),       # sun-bleached
    "Rocks_Diffuse.png": (40, 0.2, 0.18, 0.92, 0.18),
    "PathRocks_Diffuse.png": (40, 0.2, 0.2, 0.9, 0.18),
}


def noise(h: int, w: int, seed: int) -> np.ndarray:
    """Smooth variation in -1..1, at a few scales."""
    rng = np.random.default_rng(seed)
    total = np.zeros((h, w), np.float32)
    for cells, weight in ((6, 0.5), (24, 0.3), (96, 0.2)):
        small = rng.uniform(-1, 1, (cells, cells)).astype(np.float32)
        img = Image.fromarray(((small + 1) * 127.5).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        total += (np.asarray(img, np.float32) / 127.5 - 1) * weight
    return total


def rgb_to_hsv(rgb: np.ndarray) -> np.ndarray:
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    rc = np.where(m, (mx - r) / np.where(m, d, 1), 0)
    gc = np.where(m, (mx - g) / np.where(m, d, 1), 0)
    bc = np.where(m, (mx - b) / np.where(m, d, 1), 0)
    h = np.where(r == mx, bc - gc, np.where(g == mx, 2 + rc - bc, 4 + gc - rc))
    h = np.where(m, (h / 6) % 1, 0)
    s = np.where(mx > 1e-6, d / np.where(mx > 1e-6, mx, 1), 0)
    return np.stack([h, s, mx], -1)


def hsv_to_rgb(hsv: np.ndarray) -> np.ndarray:
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    i = np.floor(h * 6).astype(int) % 6
    f = h * 6 - np.floor(h * 6)
    p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    sel =[np.stack(c, -1) for c in ((v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q))]
    out = np.zeros(h.shape + (3,), np.float32)
    for k in range(6):
        out[i == k] = sel[k][i == k]
    return out


def hue_toward(h: np.ndarray, target: float, amount: float) -> np.ndarray:
    t = target / 360.0
    d = ((t - h + 0.5) % 1) - 0.5
    return (h + d * amount) % 1


def grade(name: str, spec: tuple, seed: int) -> None:
    hue, amount, sat, val, var = spec
    img = Image.open(os.path.join(SRC, name)).convert("RGBA")
    a = np.asarray(img, np.float32) / 255.0
    hsv = rgb_to_hsv(a[..., :3])
    if hue is not None:
        hsv[..., 0] = hue_toward(hsv[..., 0], hue, amount)
    hsv[..., 1] = np.clip(hsv[..., 1] * sat, 0, 1)
    hsv[..., 2] = np.clip(hsv[..., 2] * val, 0, 1)
    if var > 0:
        n = noise(img.height, img.width, seed)
        hsv[..., 2] = np.clip(hsv[..., 2] * (1 + n * var), 0, 1)
        hsv[..., 0] = (hsv[..., 0] + n * var * 0.05) % 1
    rgb = hsv_to_rgb(hsv)
    out = np.concatenate([rgb, a[..., 3:]], -1)
    Image.fromarray((out * 255).round().astype(np.uint8), "RGBA").save(os.path.join(OUT, name), optimize=True)
    print("graded", name)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for i, (name, spec) in enumerate(GRADES.items()):
        grade(name, spec, 36 + i)
