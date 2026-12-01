extends "res://tests/test_case.gd"
## Increment 36: the look test. A square kilometre round Outpost 17 built
## with Terrain3D (taller, rock-topped ridges, a creek valley, the coast),
## the nature kit's trees, grass and rocks in colours brought toward the real
## world, Poly Haven ground textures blended softly, and Sky3D's 24-minute
## day with moonlit nights. Debug builds only; nothing in the game changes.

const SCENE := "res://levels/look_test/look_test.tscn"

var _lt: LookTest


func _look_test() -> LookTest:
	if _lt == null:
		_lt = (load(SCENE) as PackedScene).instantiate() as LookTest
		add_child(_lt)
		await get_tree().process_frame
	return _lt


func test_it_builds() -> void:
	var lt := await _look_test()
	check(lt.terrain != null and lt.sky != null and lt.camera != null, "the land, the sky and a camera to fly")
	check(lt.terrain.collision_layer == PhysicsLayers.TERRAIN, "the land is terrain you can stand on")
	for i in LookTest.GROUND.size():
		var t := lt.terrain.assets.get_texture_asset(i)
		check(t != null and t.albedo_texture != null and t.normal_texture != null, "ground %d (%s): colour and bumps" % [i, LookTest.GROUND[i][0]])
	var trees := 0
	var grass := 0
	for kind: String in lt.placed:
		if kind.contains("Tree") or kind.begins_with("Pine"):
			trees += int(lt.placed[kind])
		elif kind.begins_with("Grass"):
			grass += int(lt.placed[kind])
	check(trees > 2500, "nature taking back: %d trees" % trees)
	check(grass > 15000, "grass round the outpost: %d clumps" % grass)
	check(not lt.placed.has("Flower_4_Group"), "no big cartoon flowers")
	check(int(lt.placed.get("Flower_3_Group", 0)) < grass / 20, "a few small flowers (%d)" % int(lt.placed.get("Flower_3_Group", 0)))


func test_the_hills() -> void:
	var lt := await _look_test()
	var top := -INF
	for z in range(-500, 500, 6):
		for x in range(-500, 500, 6):
			top = maxf(top, lt.height_at(x, z))
	check(top > 55.0, "more dramatic: the ridge reaches %.0f m" % top)
	# Outpost 17 sits level, the sea is to the west, the road is cut in
	for p: Vector2 in [Vector2(-40, -30), Vector2(0, 0), Vector2(70, 30)]:
		check_near(lt.height_at(p.x, p.y), 0.0, 0.1, "level round the outpost at %s" % p)
	check(lt.height_at(-400, 0) < LookTest.SEA_LEVEL, "the sea, to the west")
	var road_dip := absf(lt.height_at(170, 118) - lt._road_height(Vector2(170, 118)))
	check(road_dip < 0.5, "the road follows its own smoothed level (%.2f m off)" % road_dip)


func test_the_ground() -> void:
	var lt := await _look_test()
	var counts := {}
	var bad := 0
	var missing := 0
	for z in range(-500, 500, 4):
		for x in range(-500, 500, 4):
			var c := lt.terrain.data.get_control(Vector3(x, 0, z))
			var base := (c >> 27) & 0x1F
			var over := (c >> 22) & 0x1F
			var blend := (c >> 14) & 0xFF
			if base >= LookTest.GROUND.size() or over >= LookTest.GROUND.size():
				missing += 1
			# The same texture as base and overlay, blended, draws black
			if base == over and blend > 0:
				bad += 1
			var shown := over if blend > 128 else base
			counts[shown] = int(counts.get(shown, 0)) + 1
	check(missing == 0, "every spot uses one of the eight ground textures (%d don't)" % missing)
	check(bad == 0, "never the same texture blended over itself (%d spots)" % bad)
	for g in [LookTest.G_GRASS, LookTest.G_ROCK, LookTest.G_FOREST, LookTest.G_ROAD, LookTest.G_ASH]:
		check(int(counts.get(g, 0)) > 0, "%s shows somewhere" % LookTest.GROUND[g][0])
	check(int(counts.get(LookTest.G_GRASS, 0)) > int(counts.get(LookTest.G_DRY, 0)) * 4, "mostly green, little cracked mud")
	# The cracked mud only toward the storm, never round the outpost
	var near_mud := 0
	for z in range(-150, 150, 4):
		for x in range(-150, 150, 4):
			var c := lt.terrain.data.get_control(Vector3(x, 0, z))
			if (c >> 27) & 0x1F == LookTest.G_DRY:
				near_mud += 1
	check(near_mud == 0, "no cracked mud near Outpost 17 (%d)" % near_mud)
	# The tops are rock
	var top_rock := 0
	var tops := 0
	for z in range(-500, 0, 6):
		for x in range(0, 500, 6):
			if lt.height_at(x, z) > 45.0:
				tops += 1
				var c := lt.terrain.data.get_control(Vector3(x, 0, z))
				if (c >> 27) & 0x1F == LookTest.G_ROCK or ((c >> 22) & 0x1F == LookTest.G_ROCK and (c >> 14) & 0xFF > 100):
					top_rock += 1
	check(tops > 0 and top_rock > tops / 2, "rock on the tops (%d of %d)" % [top_rock, tops])


func test_nothing_on_the_road_or_in_the_outpost() -> void:
	var lt := await _look_test()
	check(not lt._clear(Vector2(0, 50), 3.0), "nothing grows on the road out of the gate")
	check(not lt._clear(Vector2(170, 118), 3.0), "nor further along it")
	check(not lt._clear(Vector2(10, 0), 3.0), "nor inside Outpost 17")
	check(not lt._clear(Vector2(-400, 0), 3.0), "nor in the sea")
	check(lt._tree_for(Vector2(0, 0)) == "", "no tree in the yard")


func test_colours_toward_the_real_world() -> void:
	var lt := await _look_test()
	for kind in ["CommonTree_1", "TwistedTree_1", "Pine_1", "Grass_Wispy_Tall", "Rock_Medium_1"]:
		var a := lt.terrain.assets.get_mesh_asset(lt._plant_ids[kind])
		var root := a.scene_file.instantiate()
		var muted := 0
		var cartoon := 0
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if m == null or m.albedo_texture == null:
					continue
				if m.albedo_texture.resource_path.begins_with(LookTest.MUTED):
					muted += 1
				else:
					cartoon += 1
				check(m.roughness > 0.85, "%s: rough, not shiny" % kind)
		root.free()
		check(muted > 0 and cartoon == 0, "%s: muted colours (%d), none of the cartoon ones (%d)" % [kind, muted, cartoon])
	# The red twisted-tree leaves are green now
	var leaves := (load(LookTest.MUTED + "Leaves_TwistedTree_C.png") as Texture2D).get_image()
	leaves.decompress()
	var r := 0.0
	var g := 0.0
	var n := 0
	for y in range(0, leaves.get_height(), 8):
		for x in range(0, leaves.get_width(), 8):
			var c := leaves.get_pixel(x, y)
			if c.a > 0.5:
				r += c.r
				g += c.g
				n += 1
	check(n > 0 and g > r, "the twisted trees' leaves are green, not red (r %.2f, g %.2f)" % [r / maxi(n, 1), g / maxi(n, 1)])


func test_the_sky() -> void:
	var lt := await _look_test()
	check_near(lt.sky.minutes_per_day, 24.0, 0.001, "a 24-minute day, like the settlement clock")
	for t in [6.2, 12.0, 18.6, 23.0]:
		lt.set_time(t)
		check_near(lt.sky.current_time, t, 0.01, "keys 1 to 4 set the time (%.1f)" % t)
	var env := lt.sky.environment
	check(env != null and env.tonemap_mode == Environment.TONE_MAPPER_AGX, "light that looks like a camera's (AgX)")
	check(env.ssao_enabled, "shade where things meet the ground")


func test_only_in_debug_builds() -> void:
	var m := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	add_child(m)
	await get_tree().process_frame
	check(m.buttons.has("LookTest") == OS.is_debug_build(), "the Look test button only when run from Godot")
	var about := MainMenu.about_text()
	check(about.contains("Cory Petkovsek") and about.contains("ESO/S. Brunier") and about.contains("Poly Haven"), "About credits Terrain3D, Sky3D (and its Milky Way), the nature kit and Poly Haven")
	m.queue_free()
