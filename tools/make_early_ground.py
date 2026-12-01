#!/usr/bin/env python3
"""Increment 37: the early zone's ground, hills and all.

tools/build_early_zone.gd writes the zone's layout (places, roads, the
railway, the edge, the coast, ridges, the creek) to a JSON file and runs
this; it works out, on a grid every STEP metres:

  heights.f32   the ground's height (float32, row by row from the north-west)
  control.u32   Terrain3D's control map: which ground texture where
  color.rgba8   Terrain3D's colour map: tints (red earth, dark ash...)

and the builder hands them to Terrain3D. numpy does in seconds what
GDScript takes minutes over.

The land: each place sits on a level pad at 0 m; roads and the railway
follow a gentle swell of the ground (never steep, so the truck and the
trains could take them) and the land between rolls, with ridges up to
about 55 m behind Black Ridge Mine, round Smuggler's Gulch, west of the
coast road and east toward Northwatch, and a dry creek valley past Ash
Creek. Past the storm the hills climb higher; off the coast, the sea bed.

    python3 tools/make_early_ground.py <layout.json> <out dir>
"""
import json
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

# Ground textures, in the order the builder gives them to Terrain3D
GRASS, ROCK, MOSS, PATH, DRY, FOREST, ROAD, ASH, ASPHALT, SAND = range(10)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


class Grid:
    def __init__(self, x0, z0, w, h, step):
        self.x0, self.z0, self.w, self.h, self.step = x0, z0, w, h, step
        self.X = x0 + np.arange(w, dtype=np.float32) * step
        self.Z = z0 + np.arange(h, dtype=np.float32) * step

    def px(self, p):
        return ((p[0] - self.x0) / self.step, (p[1] - self.z0) / self.step)

    def canvas(self):
        img = Image.new("L", (self.w, self.h), 0)
        return img, ImageDraw.Draw(img)

    def mask_lines(self, lines, widths):
        img, d = self.canvas()
        for pts, w in zip(lines, widths):
            d.line([self.px(p) for p in pts], fill=255, width=max(1, int(round(w / self.step))), joint="curve")
            r = w / self.step / 2.0
            for p in pts:  # round the joints and ends
                x, y = self.px(p)
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        return np.asarray(img) > 0

    def mask_polygon(self, pts):
        img, d = self.canvas()
        d.polygon([self.px(p) for p in pts], fill=255)
        return np.asarray(img) > 0

    def mask_discs(self, discs):
        img, d = self.canvas()
        for (x, z, r) in discs:
            cx, cy = self.px((x, z))
            rr = r / self.step
            d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=255)
        return np.asarray(img) > 0

    def dist(self, mask):
        """Metres from each point to the nearest point of `mask` (0 on it)."""
        if not mask.any():
            return np.full(mask.shape, 1e6, np.float32)
        return (ndimage.distance_transform_edt(~mask) * self.step).astype(np.float32)


def value_noise(grid, wavelength, seed):
    """Smooth noise in about -1..1 with features `wavelength` metres across."""
    rng = np.random.default_rng(seed)
    cell = wavelength / grid.step
    nh = int(grid.h / cell) + 4
    nw = int(grid.w / cell) + 4
    lattice = rng.uniform(-1.0, 1.0, (nh, nw)).astype(np.float32)
    big = ndimage.zoom(lattice, cell, order=3)
    return big[: grid.h, : grid.w] * 1.35


def fractal(grid, wavelength, seed, octaves=3):
    out = np.zeros((grid.h, grid.w), np.float32)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        out += value_noise(grid, wavelength / (2 ** o), seed + o * 101) * amp
        total += amp
        amp *= 0.5
    return out / total


def main():
    layout = json.load(open(sys.argv[1]))
    out_dir = sys.argv[2]
    g = Grid(layout["origin"][0], layout["origin"][1], layout["size"][0], layout["size"][1], layout["step"])

    places = layout["places"]                      # [[x, z, radius], ...]
    roads = layout["roads"]                        # [[kind, width, [[x, z]...]], ...] (smoothed)
    rail = layout["rail"]                          # [[x, z]...] (smoothed)
    edge = layout["edge"]                          # the playable area
    sea_edges = set(layout["sea_edges"])
    sea_area = layout["sea_area"]
    ridges = layout["ridges"]                      # [[[x, z]...], height, width]
    creek = layout["creek"]                        # [[x, z]...]
    tints = layout["tints"]                        # [[x, z, radius, r, g, b], ...]

    # ---- distances
    d_place = g.dist(g.mask_discs(places))                         # to a place's edge
    road_mask = g.mask_lines([r[2] for r in roads], [r[1] for r in roads])
    d_road = g.dist(road_mask)                                     # to a road's edge
    d_rail = g.dist(g.mask_lines([rail], [4.2]))
    inside = g.mask_polygon(edge)
    d_in = g.dist(~inside)                                         # inside: to the edge
    d_out = g.dist(inside)                                         # outside: to the edge
    storm_lines = []
    for i in range(len(edge)):
        if i not in sea_edges:
            storm_lines.append([edge[i], edge[(i + 1) % len(edge)]])
    d_storm = g.dist(g.mask_lines(storm_lines, [2.0] * len(storm_lines)))
    sea = g.mask_polygon(sea_area)
    d_coast = np.where(sea, g.dist(~sea), g.dist(sea))             # either side of the shore
    d_creek = g.dist(g.mask_lines([creek], [2.0]))

    # ---- the land
    swell = fractal(g, 700.0, 11, 2) * 3.0                          # roads and rail ride this
    pad = 1.0 - smoothstep(12.0, 75.0, d_place)                    # 1 on a place's pad
    roll = fractal(g, 180.0, 23, 3) * 7.5 + fractal(g, 55.0, 37, 2) * 1.6
    hills = np.maximum(roll, -3.0)
    for spine, height, width in ridges:
        d = g.dist(g.mask_lines([spine], [2.0]))
        crest = 0.75 + 0.25 * fractal(g, 160.0, int(height * 7), 2)
        crag = 1.0 - np.abs(value_noise(g, 70.0, int(width * 3)))
        hills += height * crest * np.exp(-((d / width) ** 2)) + 8.0 * crag * crag * np.exp(-((d / (width * 0.6)) ** 2))
    hills -= 7.0 * np.exp(-((d_creek / 32.0) ** 2))                # the dry creek's valley
    open_ = smoothstep(7.0, 45.0, d_road) * smoothstep(5.0, 32.0, d_rail) * smoothstep(12.0, 75.0, d_place)
    h = swell * (1.0 - pad) + hills * open_

    # Past the storm: higher hills (as Increment 15's, beyond the backstop)
    r = np.maximum(d_out - 36.0, 0.0)
    n = fractal(g, 220.0, 5, 3)
    ridge = 1.0 - np.abs(fractal(g, 90.0, 6, 2))
    beyond = smoothstep(0.0, 170.0, r) * (16.0 + 14.0 * n + 12.0 * ridge) + np.maximum(r - 170.0, 0.0) * 0.05 * (1.2 + n)
    h = h + np.where(inside, 0.0, beyond)
    # The coast: land meets the sea at sea level, then the sea bed
    land_f = smoothstep(0.0, 50.0, np.where(sea, 0.0, d_coast))
    h = np.where(sea, -np.minimum(smoothstep(0.0, 70.0, d_coast) * 7.0 + d_coast * 0.004, 9.0), h * land_f + 0.35 * (1.0 - land_f))
    h = np.where(inside & (pad > 0.999), 0.0, h).astype(np.float32)

    # ---- the ground's textures
    gz, gx = np.gradient(h, g.step)
    slope = np.sqrt(gx * gx + gz * gz)
    grain = value_noise(g, 9.0, 77) * 0.5 + 0.5
    woods = fractal(g, 160.0, 91, 2)
    base = np.full(h.shape, GRASS, np.int32)
    over = np.full(h.shape, GRASS, np.int32)
    blend = np.zeros(h.shape, np.float32)

    def put(where, o, b):
        nonlocal over, blend
        take = where & (b > blend)
        over = np.where(take, o, over)
        blend = np.where(take, b, blend)

    put(woods > 0.08, FOREST, smoothstep(0.08, 0.35, woods) * (0.5 + 0.4 * grain))
    put(d_creek < 45.0, MOSS, (1.0 - smoothstep(8.0, 45.0, d_creek)) * (0.5 + 0.4 * grain))
    put(np.ones_like(inside), ROCK, np.clip(smoothstep(16.0, 40.0, h) * (0.5 + 0.65 * grain), 0.0, 1.0))
    # Toward the storm: dried out, then ash (the land turning grey and bare)
    storm = 1.0 - smoothstep(30.0, 170.0, np.where(inside, d_storm, 0.0))
    dry = storm > 0.2
    base = np.where(dry, DRY, base)
    over = np.where(dry, ASH, over)
    blend = np.where(dry, smoothstep(0.3, 0.85, storm) * (0.7 + 0.3 * grain), blend)
    # Rock on the steep
    steep = slope > 0.5
    over = np.where(steep, ROCK, over)
    blend = np.where(steep, np.maximum(blend, np.clip((slope - 0.5) / 0.3, 0.0, 1.0)), blend)
    bare = slope > 0.85
    base = np.where(bare, ROCK, base)
    blend = np.where(bare, 0.0, blend)
    # The places' yards: trodden dirt round the middle, wearing out raggedly
    # into the grass (not a disc: patches of grass in it, tongues of dirt out)
    XX, ZZ = np.meshgrid(g.X, g.Z)
    centre = np.full(h.shape, 99.0, np.float32)                   # 1 at a place's edge
    for x, z, rad in places:
        centre = np.minimum(centre, np.sqrt((XX - x) ** 2 + (ZZ - z) ** 2) / rad)
    wobble = fractal(g, 70.0, 55, 3)
    wear = 1.0 - smoothstep(0.35, 1.15, centre + 0.45 * wobble + 0.15 * (grain - 0.5))
    worn = wear > 0.72
    base = np.where(worn, PATH, base)
    blend = np.where(worn, 0.0, blend)
    edge_wear = (wear > 0.08) & ~worn
    over = np.where(edge_wear, PATH, over)
    blend = np.where(edge_wear, np.maximum(blend, wear / 0.72 * (0.55 + 0.45 * grain)), blend)
    # The beach
    beach = (~sea) & (d_coast < 45.0) & inside | ((~sea) & (d_coast < 45.0) & (h < 3.0))
    base = np.where(beach & (d_place > 8.0), SAND, base)
    over = np.where(beach, PATH, over)
    blend = np.where(beach, smoothstep(25.0, 45.0, d_coast) * 0.8, blend)
    # The railway's bed: gravel each side of the ballast
    bed = d_rail < 2.5
    over = np.where(bed, PATH, over)
    blend = np.where(bed, np.maximum(blend, 1.0 - smoothstep(0.0, 2.5, d_rail)), blend)
    # The roads, last: asphalt or packed dirt, worn edges
    for kind, width, pts in roads:
        core = g.mask_lines([pts], [width])
        verge = g.mask_lines([pts], [width + 3.0]) & ~core
        base = np.where(core, ASPHALT if kind == "main" else ROAD, base)
        blend = np.where(core, 0.0, blend)
        over = np.where(verge, PATH, over)
        blend = np.where(verge, np.maximum(blend, 0.75), blend)
    # The same texture blended over itself draws black
    blend = np.where(over == base, 0.0, blend)
    b8 = np.clip(blend * 255.0, 0, 255).astype(np.uint32)
    control = (base.astype(np.uint32) & 0x1F) << 27 | (over.astype(np.uint32) & 0x1F) << 22 | b8 << 14

    # ---- tints (Terrain3D's colour map: RGB times the texture, A roughness 0.5 = as it is)
    col = np.ones((g.h, g.w, 3), np.float32)
    for x, z, rad, tr, tg, tb in tints:
        f = 1.0 - smoothstep(rad * 0.45, rad, np.sqrt((XX - x) ** 2 + (ZZ - z) ** 2))
        for c, t in enumerate((tr, tg, tb)):
            col[..., c] *= 1.0 + (t - 1.0) * f
    rgba = np.zeros((g.h, g.w, 4), np.uint8)
    rgba[..., :3] = np.clip(col * 255.0, 0, 255).astype(np.uint8)
    rgba[..., 3] = 127

    h.astype("<f4").tofile(out_dir + "/heights.f32")
    control.astype("<u4").tofile(out_dir + "/control.u32")
    rgba.tofile(out_dir + "/color.rgba8")
    inside_h = h[inside]
    print("ground: %d x %d points, heights %.1f to %.1f m inside the edge" % (g.w, g.h, inside_h.min(), inside_h.max()))


if __name__ == "__main__":
    main()
