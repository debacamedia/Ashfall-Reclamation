# Increment 37: the early zone at twice the size, with hills

**Status:** done, 30 Nov 2026. Built from the approved Bigger World proofs and the look test (36).

The early zone is **twice as wide and twice as long**, about **four times the ground**, and it isn't flat any more: **Terrain3D hills** with ridges and crags, a dry creek valley, and the coast. The seven places are the same places, **moved apart whole** onto level ground. The mid zone keeps its size and **moves east** to meet the new edge. Games in progress are **moved once** when you load them.

| | |
|---|---|
| ![Down from the ridge to Black Ridge Mine](../screenshots/37_down_from_the_ridge.jpg) | ![Halden's from the hill](../screenshots/37_haldens_from_the_hill.jpg) |
| ![Ash Creek Farms](../screenshots/37_ash_creek_farms.jpg) | ![East to the storm](../screenshots/37_east_to_the_storm.jpg) |

These views and the map were drawn by the cloud's software renderer, because your Mac was locked. It draws flatter light than your GPU: no soft shadows or haze, and the colours are brighter. The GPU versions come once the Mac is free (see **The map** below).

## The new layout

Outpost 17 stays where it was, on the west coast. Everything else moved out:

| Place | From Outpost 17, before | Now |
|---|---|---|
| Saint Mercy Clinic | 323 m | 642 m |
| Ash Creek Farms | 326 m | 651 m |
| Smuggler's Gulch | 427 m | 850 m |
| Halden's Crossing | 530 m | 1,057 m |
| Black Ridge Mine | 616 m | 1,227 m |
| Northwatch Outpost | 793 m | 1,582 m |

- **The playable area:** 0.56 km² before, **2.11 km²** now, inside the same kind of ash-storm edge and the coast.
- **Each place moved whole.** Its buildings, loot, survivors, settlers' spots and everything else inside it keep their places relative to each other. Ash Creek keeps its 39.5° turn to the tracks.
- **Roads and railway, laid out again:** 3.5 km of road (the main road up from Outpost 17 to Halden's, then north toward Northwatch, with branches to Saint Mercy, the Gulch, Black Ridge, the farm lane and the road east), and 1.6 km of railway with its two level crossings. Signposts, dead trees and logs (64), and rocks (204) were placed again for the bigger land.
- **Maya, Tomas and Old Jeb** are at Saint Mercy, Halden's and Black Ridge, as before.

## The hills

- **Terrain3D** ground, about 2 m between points, in nine regions.
- **Six ridges**, the highest about 53 m, with crags along their tops: behind Black Ridge Mine, round Smuggler's Gulch, above the coast north of Outpost 17, east toward Northwatch, between the Gulch trail and the north road, and in the south by the storm.
- **A dry creek** winds south-east past Ash Creek in its own valley.
- **Past the storm** the land rises into higher hills. To the west, the shore drops into the sea.
- **Every place sits on a level pad**, blending into the hills over about 60 m. The roads and the railway ride gentle swells (no climbs), and the hills rise away from them.
- **Nothing floats:** the roads are painted into the ground instead of laid on top. The railway, its sleepers, signposts, rocks, trees, logs, the zone's exits and every place sit on the ground under them.

## The ground

The look test's ground, in the game:

- **Grass** everywhere by default.
- **Rock** coming through higher up and on the steep, bare rock on the steepest faces.
- **Forest floor** in patches, **moss** down the creek.
- **Dried mud, then ash,** toward the storm.
- **Trodden dirt** round each place, worn ragged into the grass, and on the roads' verges.
- **Cracked asphalt** for the main road, **packed dirt** for the others.
- **Sand** on the beach.

The asphalt and sand are Resource Pack 3's, repacked for Terrain3D (`tools/make_zone_ground_textures.py`); the rest are Poly Haven's from 36.

**Not yet:** the trees, grass and bushes of the look test (38), and its sky and light (39).

## The mid zone

Same size, same layout, **moved 750 m east and 288 m north**, so its west edge meets the early zone's new east edge. The way through is where it was: on the road east out of Halden's, through the storm. Its map was drawn again.

## Your game

Saves are **version 6**. An older game is moved once, when it loads:

- **You, what you've built, your dropped gear, the truck, your settlers' spots and raids** move with the place they're in or next to.
- **Things out in the open** move with the land (twice as far from Outpost 17), and are set down on the ground there.
- **Your map:** what you'd explored is redrawn on the bigger map, and your pins move with the land.
- Saves from before 15 still work: they go through every step up to 6.

**Something to know:** walls, barricades and other things you built **out in the open** (not in a place) are set down at the ground's height where they now stand. On a slope, a long wall may now sit a little into the hill at one end and a little above it at the other.

## Under the hood

- **`ZoneLayout`** (`scripts/world/zone_layout.gd`) maps any old position to the new one. Inside a place's footprint it moves with that place, exactly; past the footprint it blends into the land's doubling over about 70 m.
- **`ZoneGround`** (`scripts/world/zone_ground.gd`) gives the ground's height anywhere in the zone without loading it, for moving saved games.
- **`tools/make_early_ground.py`** works out the heights, textures and tints (numpy), called by `tools/build_early_zone.gd`.
- **The navmesh** is baked over the hills, tile by tile (266 tiles of 100 m). Building on a hillside rebakes its tile over the terrain.

## Fixed on the way

- **Ground you couldn't hit straight down:** Godot's heightmap collision misses a ray that comes straight down exactly on the line between two of its points, and with 2 m between points every round-number spot was on one. The points are now 2.0273 m apart, so round numbers miss them; a test checks every spot 50 m apart.
- **Paths that stopped at tile edges:** each navmesh tile now takes the ground a few metres past its edge, so the tiles join.
- **Long paths cut short:** the zone has about 62,000 navmesh polygons, more than a path looks through by default. Settlers, raiders and the settlement's raid paths now look through all of them.
- **Raids starting underground:** the points raiders come from, past a place's level pad, were at the pad's height, under the hills. A raid now starts on the ground above them.
- **Footsteps on the hills** sounded like concrete; they sound like ground now.

## Small spots to find

The roadmap had **small spots to find between places** in this increment. They're **moved to 38**, where the nature pass fills the land between places anyway.

## The map

| Early zone | Mid zone |
|---|---|
| ![The early zone's map](../screenshots/37_early_zone_map.jpg) | ![The mid zone's map](../screenshots/37_mid_zone_map.jpg) |

- **The early zone's map** is 1,624 × 2,064 px at a pixel a metre, the size it was before.
- **The mid zone's** is redrawn where it now stands, still at 2 px a metre.

The cloud's GPU-less renderer crashes on Terrain3D in its usual mode (Forward+), so the early zone's map was drawn in the Compatibility mode instead. It's flat-lit, and the hills hardly show from above. `tools/gpu_zone_shots.gd` draws it again on the Mac's GPU, with the views, in one run, in a copy of the project (the **Ashfall Look Test** copy on the Desktop), as for 36.

## Tests

`tests/test_bigger_world.gd` (8):
- the layout: places moved whole, Outpost 17 in place, the mid zone moved;
- the ground is smooth (no steps), with hills and level pads;
- the roads and railway are gentle;
- the terrain in the zone: solid everywhere (round numbers too), matching `ZoneGround`, things standing on it;
- walking up a hill;
- paths across the zone over the hills, and a rebake on a hillside;
- an old (version 5) save moved to version 6.

Many older suites now use the new positions (`ZoneLayout.early_position`) and look through the whole navmesh for paths.

**The full run:** 634 of 635 pass. The one failure is the dry-fire click, a timing test that has failed in full runs before (33, 33.1); it passes alone.

## Next

**Increment 38:** nature across the zone (trees, grass, bushes and rocks by rules, greyer toward the storm), living trees you can cut for wood that grow back, and the small spots to find. Then **39**, day and night on the settlement clock with a graphics setting.
