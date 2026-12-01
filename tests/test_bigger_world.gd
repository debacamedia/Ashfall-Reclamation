extends "res://tests/test_case.gd"
## Increment 37: the early zone at twice the size, with hills. The places
## moved out from Outpost 17 (which stays on the coast), each on its own
## level pad; the land between rolls, with ridges up to about 55 m; roads
## and the railway follow a gentle swell; the ground is Terrain3D; the mid
## zone moved east, keeping its size; and games from before are moved once
## when they load (save version 6).

const EARLY := "res://levels/early_zone/early_zone.tscn"
const MID := "res://levels/mid_zone/mid_zone.tscn"
const ZONE_TOOL := "res://tools/build_early_zone.gd"


# ---------------------------------------------------------------- the layout

func test_places_move_out_from_outpost_17() -> void:
	check(ZoneLayout.new_centre("Outpost17") == Vector2(0, 5), "Outpost 17 stays where it is, on the coast")
	for k: String in ZoneLayout.OLD_PLACES:
		if k == "Outpost17":
			continue
		var old: Vector2 = ZoneLayout.OLD_PLACES[k][0]
		var now := ZoneLayout.new_centre(k)
		check_near(now.length() / old.length(), 2.0, 0.01, "%s twice as far from Outpost 17 (%.0f m, was %.0f)" % [k, now.length(), old.length()])
		# Everything in a place moves with it, as it is
		for off in [Vector2(20, 0), Vector2(0, -30), Vector2(-15, 25)]:
			check(ZoneLayout.early_point(old + off).is_equal_approx(now + off), "%s: what's %s from its middle stays there" % [k, off])
	var consts: Dictionary = (load(ZONE_TOOL) as GDScript).get_script_constant_map()
	for k: String in consts["EARLY_PLACES"]:
		check((consts["EARLY_PLACES"][k][1] as Vector2).is_equal_approx(ZoneLayout.new_centre(k)), "the zone builder puts %s there too" % k)


func test_the_open_land_doubles_smoothly() -> void:
	# Out in the open, twice as far; west of the outpost (the coast) only north–south
	check(ZoneLayout.early_point(Vector2(60, -200)).is_equal_approx(Vector2(120, -400)), "the open land doubles")
	check(ZoneLayout.early_point(Vector2(-140, -300)).is_equal_approx(Vector2(-140, -600)), "the coast stays as far west")
	# Nothing tears: a step of a metre anywhere moves at most so far (the
	# land between two places that were close stretches most)
	var worst := 0.0
	for x in range(-150, 660, 7):
		for z in range(-790, 150, 7):
			var a := Vector2(x, z)
			worst = maxf(worst, ZoneLayout.early_point(a + Vector2(1, 0)).distance_to(ZoneLayout.early_point(a)))
			worst = maxf(worst, ZoneLayout.early_point(a + Vector2(0, 1)).distance_to(ZoneLayout.early_point(a)))
	# (Ash Creek's and Halden's footprints nearly touch: the metre between
	# them stretches over the ~200 m between them now)
	check(worst < 60.0, "no tears in the land (the most a metre stretches is %.1f m)" % worst)
	# The mid zone keeps its size, moved east; the way through still lines up
	check(ZoneLayout.mid_point(Vector2(700, -735)) - ZoneLayout.mid_point(Vector2(890, -545)) == Vector2(700, -735) - Vector2(890, -545), "the mid zone keeps its size")
	var e := (load(EARLY) as PackedScene).instantiate()
	var m := (load(MID) as PackedScene).instantiate()
	var out_e := e.get_node("Boundary/ToMidZone") as Node3D
	var out_m := m.get_node("Boundary/ToEarlyZone") as Node3D
	check(Vector2(out_e.position.x, out_e.position.z).distance_to(Vector2(out_m.position.x, out_m.position.z)) < 0.5, "the road through the storm meets at the same spot")
	var ee := e.get_node("Boundary") as ZoneBoundary
	var me := m.get_node("Boundary") as ZoneBoundary
	var overlap := 0.0
	for piece in Geometry2D.intersect_polygons(ee.polygon, me.polygon):
		var a := 0.0
		for i in piece.size():
			a += piece[i].cross(piece[(i + 1) % piece.size()])
		overlap += absf(a) * 0.5
	check(overlap < 1.0, "the zones meet without overlapping (%.1f m²)" % overlap)
	e.free()
	m.free()


# ---------------------------------------------------------------- the hills

func test_hills_and_level_places() -> void:
	var consts: Dictionary = (load(ZONE_TOOL) as GDScript).get_script_constant_map()
	var places: Dictionary = consts["EARLY_PLACES"]
	for k: String in places:
		var c: Vector2 = places[k][1]
		var r: float = places[k][2]
		var worst := 0.0
		for i in 16:
			var a := TAU * i / 16.0
			for f in [0.0, 0.5, 1.0]:
				var p: Vector2 = c + Vector2(cos(a), sin(a)) * r * f
				worst = maxf(worst, absf(ZoneGround.height(p.x, p.y)))
		check(worst < 0.05, "%s sits on a level pad (%.2f m)" % [k, worst])
	var top := -INF
	for x in range(-150, 1320, 8):
		for z in range(-1600, 320, 8):
			top = maxf(top, ZoneGround.height(x, z))
	check(top > 40.0, "real hills: up to %.0f m" % top)
	check(ZoneGround.height(450, -1200) > 30.0, "a ridge behind Black Ridge Mine (%.0f m)" % ZoneGround.height(450, -1200))


func _grade(pts: PackedVector2Array) -> float:
	var worst := 0.0
	for i in range(1, pts.size()):
		var run := pts[i].distance_to(pts[i - 1])
		if run < 0.01:
			continue
		var rise := absf(ZoneGround.height(pts[i].x, pts[i].y) - ZoneGround.height(pts[i - 1].x, pts[i - 1].y))
		worst = maxf(worst, rise / run)
	return worst


func _along(points: Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var n := maxi(int(a.distance_to(b) / step), 1)
		for k in n:
			out.append(a.lerp(b, float(k) / n))
	out.append(points[points.size() - 1])
	return out


func test_roads_and_railway_stay_gentle() -> void:
	var consts: Dictionary = (load(ZONE_TOOL) as GDScript).get_script_constant_map()
	var bound := ZoneBoundary.new()
	bound.polygon = PackedVector2Array(consts["EARLY_EDGE"])
	for r: Array in consts["EARLY_ROADS"]:
		var inside := Array(_along(r[3], 8.0)).filter(func(p: Vector2) -> bool: return bound.signed_distance(Vector3(p.x, 0, p.y)) < -20.0)
		var g := _grade(PackedVector2Array(inside))
		check(g < 0.12, "%s: never steeper than %.0f%%" % [r[0], g * 100.0])
	var rail := Array(_along(consts["EARLY_RAIL"], 10.0)).filter(func(p: Vector2) -> bool: return bound.signed_distance(Vector3(p.x, 0, p.y)) < -20.0)
	var rg := _grade(PackedVector2Array(rail))
	check(rg < 0.05, "the railway's gentler still (%.1f%%)" % (rg * 100.0))
	bound.free()


func test_the_ground_in_the_zone() -> void:
	var zone := await load_zone()
	var t := zone.get_node("Terrain/Terrain3D") as Terrain3D
	check(t != null and t.data.get_region_count() >= 4, "Terrain3D ground, loaded from its regions (%d)" % (t.data.get_region_count() if t != null else 0))
	check(t.collision_mode == Terrain3DCollision.FULL_GAME and t.collision_layer == PhysicsLayers.TERRAIN, "solid everywhere, as terrain (people walk at places you're far from)")
	check(t.is_in_group("zone_terrain"), "found by the navmesh rebaker")
	# The terrain you stand on and ZoneGround agree
	var space := zone.get_world_3d().direct_space_state
	for p in [Vector2(450, -1200), Vector2(1100, -900), Vector2(300, 60), Vector2(200, -700), Vector2(812.3, -431.7)]:
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 200, p.y), Vector3(p.x, -50, p.y), PhysicsLayers.TERRAIN))
		check(not down.is_empty(), "solid at %s" % p)
		if not down.is_empty():
			check_near((down["position"] as Vector3).y, ZoneGround.height(p.x, p.y), 0.15, "the ground at %s" % p)
	# Straight down onto round numbers too (Godot's heightmap misses rays down
	# the lines between its points, so the points aren't on round numbers)
	var missed := []
	for x in range(-200, 1400, 50):
		for z in range(-1650, 380, 50):
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 200, z), Vector3(x, -50, z), PhysicsLayers.TERRAIN)
			if space.intersect_ray(q).is_empty():
				missed.append(Vector2(x, z))
	check(missed.is_empty(), "solid under every round-number spot (missed %s)" % [missed.slice(0, 8)])
	# You stand on the hills
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(450, 200, -1200), Vector3(450, -50, -1200), PhysicsLayers.TERRAIN))
	check(not hit.is_empty() and absf((hit["position"] as Vector3).y - ZoneGround.height(450, -1200)) < 0.2, "solid on the ridge")
	# The main road is painted in (asphalt, texture 8), not a strip floating over it
	var c := t.data.get_control(Vector3(350, 0, 128))
	check((c >> 27) & 0x1F == 8, "the main road's asphalt is in the ground")
	check(zone.get_node_or_null("Roads/MainRoad") == null, "no road strip to float over the hills")
	# Things out in the open stand on the ground
	for n in zone.get_node("Timber").get_children().slice(0, 12):
		var at := (n as Node3D).global_position
		check(absf(at.y - ZoneGround.height(at.x, at.z)) < 0.2, "%s on the ground" % n.name)
	for s in zone.get_node("Roads/Signposts").get_children():
		var at := (s as Node3D).global_position
		check(absf(at.y - ZoneGround.height(at.x, at.z)) < 0.2, "the signpost at %s on the ground" % Vector2(at.x, at.z).snappedf(1.0))
	await _free_zone(zone)


func test_walking_over_a_hill() -> void:
	var zone := await load_zone()
	var p := zone.get_node("Player") as PlayerController
	# On a slope between places, walking uphill
	var from := Vector3(360, 0, -930)
	from.y = ZoneGround.height(from.x, from.z) + 0.3
	p.global_position = from
	p.rotation.y = atan2(-(400.0 - 360.0), -(-1000.0 + 930.0))
	await wait_physics(10)
	var f := InputFrame.new()
	f.move = Vector2(0, -1)
	for i in 240:
		await get_tree().physics_frame
		p.simulate(f, 1.0 / 60.0)
	var at := p.global_position
	check(at.distance_to(from) > 8.0, "walked %.0f m" % at.distance_to(from))
	check(absf(at.y - ZoneGround.height(at.x, at.z)) < 1.2 and p.is_on_floor(), "on the ground, not through it (%.1f m above)" % (at.y - ZoneGround.height(at.x, at.z)))
	await _free_zone(zone)


func test_navmesh_over_the_hills() -> void:
	var zone := await load_zone()
	var map := zone.get_world_3d().navigation_map
	for pair in [[Vector2(0, 60), Vector2(1000, -553)], [Vector2(650, -150), Vector2(560, -1092)], [Vector2(900, -650), Vector2(800, -1330)]]:
		var a := NavigationServer3D.map_get_closest_point(map, Vector3(pair[0].x, ZoneGround.height(pair[0].x, pair[0].y) + 0.5, pair[0].y))
		var b := NavigationServer3D.map_get_closest_point(map, Vector3(pair[1].x, ZoneGround.height(pair[1].x, pair[1].y) + 0.5, pair[1].y))
		var q := NavigationPathQueryParameters3D.new()
		q.map = map
		q.start_position = a
		q.target_position = b
		q.path_search_max_polygons = 0
		var res := NavigationPathQueryResult3D.new()
		NavigationServer3D.query_path(q, res)
		var path := res.path
		check(path.size() > 1 and path[path.size() - 1].distance_to(b) < 2.0, "on foot from %s to %s" % [pair[0], pair[1]])
	# Building on a hillside rebakes its tile over the terrain
	var nav := zone.get_node("Navigation")
	var at := Vector3(400, 0, -930)
	at.y = ZoneGround.height(at.x, at.z)
	var wall := (load("res://scenes/structures/wooden_wall.tscn") as PackedScene).instantiate() as Node3D
	zone.get_node("Structures").add_child(wall)
	wall.global_position = at
	NavRebaker.request(wall)
	for i in 600:
		await get_tree().physics_frame
		if not NavRebaker.any_busy(nav):
			break
	check(not NavRebaker.any_busy(nav), "the tile rebaked")
	var near := NavigationServer3D.map_get_closest_point(map, at + Vector3(6, 1, 0))
	check(absf(near.y - ZoneGround.height(near.x, near.z)) < 1.0, "the rebaked tile still lies on the hillside (%.1f m off)" % (near.y - ZoneGround.height(near.x, near.z)))
	await _free_zone(zone)


func _free_zone(zone: Node) -> void:
	remove_child(zone)
	zone.free()
	await wait_physics(2)


# ---------------------------------------------------------------- saved games

func _v5_save() -> Dictionary:
	return {
		"format": "ashfall_save", "version": 5, "level": EARLY,
		"nodes": [
			{"path": "Player", "scene": "res://scenes/player/player.tscn", "parent": ".", "data": {
				"position": [200.0, 0.05, -400.0], "yaw": 0.0,
				"maps": {"early_zone": {"places": ["Outpost 17"], "pins": [[1, 262.0, -552.0], [2, 300.0, -300.0]],
					"cells": {"x": 30, "z": -40, "w": 2, "h": 1, "bits": Marshalls.raw_to_base64(PackedByteArray([3]))}}},
				"story": {"dropped": {"dog_tag": [450.0, 0.1, -280.0]}}}},
			{"path": "Structures/Wall_1", "scene": "res://scenes/structures/wooden_wall.tscn", "parent": "Structures",
				"data": {"structure": "wooden_wall", "health": 300.0, "basis": [1, 0, 0, 0, 1, 0, 0, 0, 1], "origin": [320.0, 0.0, -120.0]}},
			{"path": "Structures/Wall_2", "scene": "res://scenes/structures/wooden_wall.tscn", "parent": "Structures",
				"data": {"structure": "wooden_wall", "health": 300.0, "basis": [1, 0, 0, 0, 1, 0, 0, 0, 1], "origin": [60.0, 0.0, -560.0]}},
			{"path": "AshCreekFarms/Settlement", "scene": "", "parent": "AshCreekFarms", "data": {"raid_from": [330.0, 0.0, -40.0]}},
		],
		"regions": {MID: {"nodes": [{"path": "Vehicles/CargoTruck", "scene": "", "parent": "Vehicles", "data": {"position": [700.0, 0.6, -330.0]}}]}},
	}


func test_games_from_before_move_with_the_land() -> void:
	var data := SaveManager._migrate(_v5_save())
	check(int(data["version"]) == SaveManager.SAVE_VERSION and SaveManager.SAVE_VERSION == 6, "moved once, to save version 6")
	var nodes: Array = data["nodes"]
	var player: Dictionary = nodes[0]["data"]
	var pp: Array = player["position"]
	var want := ZoneLayout.early_position(Vector3(200, 0.05, -400))
	check(Vector3(pp[0], pp[1], pp[2]).distance_to(want) < 0.01, "you, out in the open, where the land put you (%s)" % want)
	check(absf(float(pp[1]) - 0.05 - ZoneGround.height(float(pp[0]), float(pp[2]))) < 0.01, "standing on the new ground")
	# A wall you built at Ash Creek's edge moves with the farm; one in the open with the land
	var w1: Array = nodes[1]["data"]["origin"]
	check(Vector2(w1[0], w1[2]).is_equal_approx(Vector2(320, -120) + ZoneLayout.place_offset("AshCreekFarms")), "a wall by the farm stays by the farm")
	var w2: Array = nodes[2]["data"]["origin"]
	check(Vector2(w2[0], w2[2]).distance_to(Vector2(120, -1120)) < 1.0, "a wall out in the open moves with the land (%s)" % Vector2(w2[0], w2[2]))
	check(absf(float(w2[1]) - ZoneGround.height(float(w2[0]), float(w2[2]))) < 0.01, "and stands on the ground there")
	var rf: Array = nodes[3]["data"]["raid_from"]
	check(Vector2(rf[0], rf[2]).is_equal_approx(Vector2(330, -40) + ZoneLayout.place_offset("AshCreekFarms")), "the farm's raid point moves with it")
	# The map: pins move, and what you'd uncovered stays uncovered (more cells now)
	var m: Dictionary = player["maps"]["early_zone"]
	check((m["pins"][0] as Array) == [1, 524.0, -1104.0], "a pin on Black Ridge is still on Black Ridge (%s)" % [m["pins"][0]])
	var k := MapKnowledge.new()
	k.from_data(m)
	check(k.cells.size() > 2 and k.has_visited("Outpost 17"), "two cells uncovered become %d; places visited kept" % k.cells.size())
	var dt: Array = player["story"]["dropped"]["dog_tag"]
	check(Vector2(dt[0], dt[2]).is_equal_approx(Vector2(450, -280) + ZoneLayout.place_offset("HaldensCrossing")), "the dog tag lying in Halden's is still in Halden's")
	# The mid zone, remembered while you were in the early one: moved east as it is
	var truck: Array = data["regions"][MID]["nodes"][0]["data"]["position"]
	check(Vector3(truck[0], truck[1], truck[2]).is_equal_approx(Vector3(700 + ZoneLayout.MID_SHIFT.x, 0.6, -330 + ZoneLayout.MID_SHIFT.y)), "your truck parked in the mid zone moved with it")
	# Moved once only
	var again := SaveManager._migrate(data.duplicate(true))
	check(again["nodes"][0]["data"]["position"] == data["nodes"][0]["data"]["position"], "a version 6 save isn't moved again")
