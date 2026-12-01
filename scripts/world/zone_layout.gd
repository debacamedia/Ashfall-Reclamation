class_name ZoneLayout
extends RefCounted
## Increment 37: the early zone at twice the size. Where everything that was
## in the old (Increment 15–36) layout goes in the new one, for the zone
## builder (the old data mapped over) and for saved games (moved once when
## they load, save version 6).
##
## - Each place moves whole, by its own offset: its buildings, loot, people
##   and whatever you built inside it keep their places in it. Outpost 17
##   stays where it is, on the coast.
## - Out in the open, the land doubles away from Outpost 17 (north and east
##   twice as far); the west, between the outpost and the sea, stays as it
##   was, so the outpost is still on the coast.
## - Round each place the two blend over BLEND metres, so nothing jumps.
## - The mid zone keeps its size and moves east by MID_SHIFT, so the road
##   between the zones still meets at the gap in the storm.
## Heights: the new land has hills (ZoneGround). The old ground was flat at
## 0, so a thing's new height is its old height plus the ground's where it
## now stands.

## The old layout's places: [centre (x, z), radius] (each moves by where
## its centre goes).
const OLD_PLACES := {
	"Outpost17": [Vector2(0, 5), 85.0],
	"HaldensCrossing": [Vector2(450, -275), 115.0],
	"SaintMercyClinic": [Vector2(245, -205), 50.0],
	"AshCreekFarms": [Vector2(307, -106), 80.0],
	"SmugglersGulch": [Vector2(150, -395), 60.0],
	"BlackRidgeMine": [Vector2(262, -552), 55.0],
	"NorthwatchOutpost": [Vector2(400, -680), 45.0],
}
## Each place's footprint in the old layout: the outline round everything
## in its scene (buildings, fields, fences, what's planned there), worked
## out from the site scenes. A point inside one moves with that place.
const OLD_HULLS := {
	"Outpost17": [Vector2(-48.0, -48.0), Vector2(10.0, -110.0), Vector2(125.0, 5.0), Vector2(0.0, 115.0), Vector2(-40.0, 52.0)],
	"HaldensCrossing": [Vector2(350.0, -279.5), Vector2(368.5, -325.0), Vector2(376.5, -341.5), Vector2(379.5, -345.1), Vector2(380.2, -345.5), Vector2(445.5, -377.5), Vector2(454.5, -377.5), Vector2(505.0, -330.0), Vector2(520.5, -315.0), Vector2(550.0, -279.5), Vector2(550.0, -270.5), Vector2(525.5, -202.0), Vector2(454.5, -172.5), Vector2(445.5, -172.5), Vector2(390.0, -220.0), Vector2(350.0, -270.5)],
	"SaintMercyClinic": [Vector2(218.8, -230.0), Vector2(219.0, -243.2), Vector2(270.0, -243.2), Vector2(271.2, -242.0), Vector2(271.2, -182.0), Vector2(268.0, -176.8), Vector2(222.0, -176.8), Vector2(218.8, -179.0)],
	"AshCreekFarms": [Vector2(228.5, -28.3), Vector2(229.2, -124.8), Vector2(237.4, -143.1), Vector2(250.4, -161.3), Vector2(303.3, -185.9), Vector2(379.1, -191.4), Vector2(366.9, -108.8), Vector2(354.1, -48.9), Vector2(318.0, 1.6)],
	"SmugglersGulch": [Vector2(85.3, -391.8), Vector2(85.5, -396.1), Vector2(88.3, -413.9), Vector2(96.1, -436.0), Vector2(112.5, -451.3), Vector2(134.3, -459.1), Vector2(154.3, -461.0), Vector2(173.3, -455.1), Vector2(207.1, -426.0), Vector2(213.8, -407.3), Vector2(213.5, -387.4), Vector2(205.9, -365.1), Vector2(193.0, -348.4), Vector2(154.3, -328.6), Vector2(135.8, -330.1), Vector2(113.9, -339.6), Vector2(97.4, -354.7), Vector2(88.0, -376.3)],
	"BlackRidgeMine": [Vector2(215.0, -588.0), Vector2(332.0, -637.0), Vector2(367.0, -527.0), Vector2(272.0, -457.0), Vector2(215.0, -514.0)],
	"NorthwatchOutpost": [Vector2(295.0, -680.0), Vector2(382.0, -698.3), Vector2(418.0, -698.3), Vector2(505.0, -670.0), Vector2(400.0, -575.0)],
}

## A place's things move with it this far past its footprint (Ash Creek's
## fields, buildings planned at a place's edge).
const RIGID_MARGIN := 15.0
## Then blend into the open land's doubling over this far.
const BLEND := 70.0
## The old road out of the zone to the east crossed the edge here; the mid
## zone moves by as much as this point does.
const OLD_EXIT := Vector2(656.6, -288.0)
const MID_SHIFT := Vector2(750.0, -288.0)
const EARLY_LEVEL := "res://levels/early_zone/early_zone.tscn"
const MID_LEVEL := "res://levels/mid_zone/mid_zone.tscn"


## The open land's doubling: twice as far north, south and east of Outpost
## 17; the strip between it and the sea (x < 0) only stretched north–south.
static func open_land(p: Vector2) -> Vector2:
	return Vector2(p.x * 2.0 if p.x > 0.0 else p.x, p.y * 2.0)


## Where a place's centre goes.
static func new_centre(place: String) -> Vector2:
	if place == "Outpost17":
		return OLD_PLACES[place][0]
	return open_land(OLD_PLACES[place][0])


## How far a place moves.
static func place_offset(place: String) -> Vector2:
	return new_centre(place) - (OLD_PLACES[place][0] as Vector2)


## How much `p` (old layout) moves with the places rather than the land:
## [offset (the places' offsets, each weighted by how near its edge `p`
## is: the nearest by far the most, softly where two meet), weight (1 in a
## place and its margin, falling to 0 over BLEND past the nearest)].
static func place_pull(p: Vector2) -> Array:
	var nearest := INF
	var ds := {}
	var inside: Array[String] = []
	for k: String in OLD_PLACES:
		var d := footprint_distance(k, p)
		ds[k] = maxf(d, 0.0)
		nearest = minf(nearest, d)
		if d < 0.0:
			inside.append(k)
	if not inside.is_empty():
		# Inside a footprint, it's that place's alone (inside two, as Ash
		# Creek's and Halden's overlap a little, the place whose middle is
		# nearer)
		inside.sort_custom(func(a: String, b: String) -> bool: return p.distance_to(OLD_PLACES[a][0]) < p.distance_to(OLD_PLACES[b][0]))
		return [place_offset(inside[0]), 1.0]
	var least := INF
	for k: String in ds:
		least = minf(least, float(ds[k]))
	var total := 0.0
	var off := Vector2.ZERO
	for k: String in ds:
		var v := exp(-(float(ds[k]) - least) / SOFT)
		total += v
		off += place_offset(k) * v
	return [off / total, 1.0 - smoothstep(RIGID_MARGIN, RIGID_MARGIN + BLEND, nearest)]


## How far `p` is outside place `k`'s footprint (negative inside it).
static func footprint_distance(k: String, p: Vector2) -> float:
	var hull: Array = OLD_HULLS[k]
	var best := INF
	for i in hull.size():
		var a: Vector2 = hull[i]
		var b: Vector2 = hull[(i + 1) % hull.size()]
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return -best if Geometry2D.is_point_in_polygon(p, PackedVector2Array(hull)) else best


## Where two places' pulls meet, they share over about this many metres
## (only where footprints come that close).
const SOFT := 2.0


## Old layout (x, z) -> new layout (x, z), in the early zone.
static func early_point(p: Vector2) -> Vector2:
	var open := open_land(p)
	var pull := place_pull(p)
	var w: float = pull[1]
	if w <= 0.0:
		return open
	return (p + (pull[0] as Vector2)).lerp(open, 1.0 - w)


## Old layout position -> new, in the early zone, standing on the new ground.
static func early_position(v: Vector3) -> Vector3:
	var q := early_point(Vector2(v.x, v.z))
	return Vector3(q.x, v.y + ZoneGround.height(q.x, q.y), q.y)


## Old layout (x, z) -> new, in the mid zone (it moves east, as it is).
static func mid_point(p: Vector2) -> Vector2:
	return p + MID_SHIFT


static func mid_position(v: Vector3) -> Vector3:
	return Vector3(v.x + MID_SHIFT.x, v.y, v.z + MID_SHIFT.y)


## A position in `level`, moved: early zone, mid zone, or as it is.
static func moved(level: String, v: Vector3) -> Vector3:
	if level == EARLY_LEVEL:
		return early_position(v)
	if level == MID_LEVEL:
		return mid_position(v)
	return v


static func moved_point(level: String, p: Vector2) -> Vector2:
	if level == EARLY_LEVEL:
		return early_point(p)
	if level == MID_LEVEL:
		return mid_point(p)
	return p
