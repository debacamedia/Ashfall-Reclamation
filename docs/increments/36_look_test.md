# Increment 36: the look test

**Status:** done, 30 Nov 2026. Built from the approved Bigger World proofs. Run on the Mac's GPU twice, with the realism pass in between; the views below are from the second run.

Before Outpost 17's zone is redone at twice the size (37), this settles how the bigger, living world looks. It's a separate scene: a square kilometre round Outpost 17 with hills, nature taking back, real ground textures, and a sky that runs through day and night. **Nothing in the game changes.**

## Opening it

Run the game from Godot (debug builds only) and press **Look test** on the main menu.

| Key | |
|---|---|
| **WASD** + mouse | Fly (click to capture the mouse) |
| **Shift** | Faster |
| **Q / E** | Down / up |
| **1 2 3 4** | Dawn, noon, dusk, night |
| **T** | Let time run (a 24-minute day) |
| **Esc** | Back to the menu |

The line at the top shows the time and the frame rate.

## What's in it

| | |
|---|---|
| ![Out of the gate](../screenshots/36_road_out_of_the_gate.jpg) | ![Up at the ridge](../screenshots/36_up_at_the_ridge.jpg) |
| ![Over Outpost 17](../screenshots/36_over_outpost_17.jpg) | ![Down the valley](../screenshots/36_down_the_valley.jpg) |

- **The land (Terrain3D):** 1,024 m a side at 2 m between points. A long ridge to the north-east about 70 m at its highest, with crags along the top, and a lower ridge closing the valley to the north-west. A creek valley winds south-east, and the coast drops to the sea in the west. Outpost 17 sits level, and the road is cut in from the gate.
- **The ground (Poly Haven, 7 textures):**
  - Grass everywhere by default.
  - **Rock** coming through it higher up and on the steep, bare rock on the steepest faces.
  - **Forest floor** in the woods.
  - **Creek banks** down the valley.
  - Worn **paths** at the road's edges and the outpost's.
  - A **packed dirt road**.
  - Dried mud, then **ash**, toward the storm in the east.

  They fade into each other instead of sitting in patches.
- **Nature taking back (Quaternius's Stylized Nature MegaKit):**
  - About **4,000 trees**: common trees, pines on the high ground, twisted trees by the creek, dead trees among the living (all of them, toward the storm).
  - About **1,900** bushes, ferns, plants and rocks.
  - About **20,000** clumps of grass and clover, with a few small flowers, within 260 m of the outpost.

  Nothing grows on the road, in the outpost or in the sea.
- **The sky (Sky3D):** the sun and moon cross on a **24-minute day**, the same as the settlement clock, with moving clouds, stars, **moonlit nights**, and haze toward the far hills.

| | |
|---|---|
| ![Dawn at the gate](../screenshots/36_dawn_at_the_gate.jpg) | ![Dusk from the ridge](../screenshots/36_dusk_from_the_ridge.jpg) |
| ![Night](../screenshots/36_night_moonlit.jpg) | ![Toward the storm](../screenshots/36_toward_the_storm.jpg) |

## Toward realism

The first run on the GPU looked like a cartoon: flat, bright plants on photographic ground. You asked for it to fit the game and to start moving toward realism, so:

- **Plant colours:** `tools/make_muted_nature.py` makes a second set of the kit's textures in `assets/nature/quaternius/muted/` (the originals are untouched):
  - leaves darker and olive, with some variation in them;
  - the twisted trees' red leaves green;
  - grey-brown bark, and sun-bleached dead wood;
  - grass in greens and straw;
  - faded flowers;
  - grey rock.

  The look test loads these in place of the originals, makes everything rough rather than shiny, and lets light through leaves and grass from behind.
- **Fewer cartoon shapes:**
  - the big yellow flower is gone;
  - the few small flowers left are half-size;
  - the grass is mostly the fine, wispy kind, a little smaller.
- **Light:** the AgX tone mapper (closer to how a camera sees), a touch less colour overall, and a little more haze.

![Grass close up](../screenshots/36_grass_close_up.jpg)

**The limit:** up close, the grass blades and leaf clumps still have the kit's chunky shapes. Colour only takes them so far. For truly realistic plants the kit's models will need swapping for realistic ones, CC0 like the rest (Poly Haven has a few). That can come later; nothing else waits on it.

## Speed

On the Mac (Apple M6), 1600 × 900 with vsync off, timed over 120 frames per view:

| View | ms a frame | fps |
|---|---|---|
| Out of the gate | 14.1 | 71 |
| Up at the ridge | 17.5 | 57 |
| Down the valley | 13.7 | 73 |
| From the ridge | 11.0 | 91 |
| Over Outpost 17 | 16.0 | 63 |
| Dusk from the ridge | 12.6 | 79 |
| Dawn at the gate | 30.2 | 33 |
| Night | 11.0 | 91 |
| Toward the storm | 11.2 | 89 |
| Grass close up | 18.6 | 54 |

Dawn is the slow one: the low sun throws long shadows from every tree. The graphics setting in 39 will bring in shadow distance, grass distance and plant density, so slower computers can turn them down.

## Fixed on the way

- **Black squares on the steepest rock:** the same texture as both base and overlay, blended, draws black. That's never written now, and a test checks every spot.
- **Pale "beach" patches inland,** wherever the ground dipped below sea level: beach ground is now only on the west coast.
- **The nature kit's files were in Git LFS,** which can't be uploaded to from the cloud. They're in plain git now, like the other Quaternius packs (`.gitattributes`).

## Taking GPU screenshots

The cloud's software renderer can't draw this. `tools/gpu_look_shots.gd` takes the views on a real GPU:

1. Make a **copy** of the project, never the repo itself.
2. In the copy, add the tool as an autoload and set the main scene to `res://levels/look_test/look_test.tscn`.
3. Press Run. The pictures and a `log.txt` with the timings go to `_shots/` in the copy.

The copy used for this increment is **Ashfall Look Test** on the Mac's Desktop.

## Licences

Terrain3D and Sky3D are MIT. The nature kit and the Poly Haven textures are CC0. Sky3D's Milky Way picture is CC BY 4.0 (ESO/S. Brunier), so it's credited. All four are in `docs/ASSET_LICENSES.md` and on the About page.

## Tests

`tests/test_look_test.gd` (7):
- it builds, with enough trees and grass and no big flowers;
- the ridge is over 55 m, the outpost level, the sea west, the road on its own level;
- the ground: every spot uses one of the eight textures and none is blended over itself, mostly green, no cracked mud near the outpost, rock on the tops;
- nothing on the road, in the outpost or in the sea;
- every plant uses the muted colours, and the twisted trees' leaves are green;
- the sky: a 24-minute day, keys 1 to 4, AgX, shade where things meet the ground;
- the Look test button only shows when run from Godot, and About credits the new assets.

## Next

**Increment 37:**
- the early zone at twice the size, with these hills, Outpost 17 still on the coast;
- the mid zone moved east at its own size;
- small spots to find between places;
- saves keep working.

Then **38**, living trees that give wood and grow back, and **39**, the sky on the settlement clock with a graphics setting.
