extends Node
## Increment 37: the early zone on a real GPU. The cloud's software renderer
## crashes on Terrain3D in Forward+, so this runs in a COPY of the project
## on the Mac (never the repo): add it there as an autoload, set the main
## scene to an empty one, and press Run. It draws the zone's map as
## tools/render_map.gd does, then takes views from the ground, writes them
## (map.webp, the views, log.txt with timings) to _shots/ in the copy, and
## quits. Copy map.webp over levels/early_zone/map.webp in the repo.

const ZONE := "res://levels/early_zone/early_zone.tscn"
const TITLE := "Early Zone"
const RECT := Rect2(-232, -1672, 1624, 2064)
const PX_PER_M := 1.0
const TILE_M := 128.0
const CAMERA_HEIGHT := 240.0

var out := ""
var log_lines: PackedStringArray = []
var vp: SubViewport
var cam: Camera3D


func _ready() -> void:
	out = ProjectSettings.globalize_path("res://").path_join("_shots/")
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	_run.call_deferred()


func note(s: String) -> void:
	print(s)
	log_lines.append(s)
	var f := FileAccess.open(out + "log.txt", FileAccess.WRITE)
	f.store_string("\n".join(log_lines) + "\n")


func _run() -> void:
	note("GPU: %s · %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	await _map()
	await _views()
	note("done")
	get_tree().quit()


func _map() -> void:
	var tile_px := int(TILE_M * PX_PER_M)
	vp = SubViewport.new()
	vp.size = Vector2i(tile_px, tile_px)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)
	var zone := (load(ZONE) as PackedScene).instantiate()
	vp.add_child(zone)
	for i in 6:
		await get_tree().process_frame
	_prepare(zone)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = TILE_M
	cam.near = 1.0
	cam.far = CAMERA_HEIGHT + 60.0
	cam.rotation_degrees = Vector3(-90, 0, 0)
	vp.add_child(cam)
	cam.make_current()
	for t in zone.find_children("*", "Terrain3D", true, false):
		t.call("set_camera", cam)
	for i in 4:
		await get_tree().process_frame
	var w := int(RECT.size.x * PX_PER_M)
	var h := int(RECT.size.y * PX_PER_M)
	var image := Image.create(w, h, false, Image.FORMAT_RGB8)
	var cols := ceili(RECT.size.x / TILE_M)
	var rows := ceili(RECT.size.y / TILE_M)
	var t0 := Time.get_ticks_msec()
	for row in rows:
		for col in cols:
			var corner := RECT.position + Vector2(col, row) * TILE_M
			cam.position = Vector3(corner.x + TILE_M / 2.0, CAMERA_HEIGHT, corner.y + TILE_M / 2.0)
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var tile := vp.get_texture().get_image()
			tile.convert(Image.FORMAT_RGB8)
			var at := Vector2i(col * tile_px, row * tile_px)
			var fit := Vector2i(mini(tile_px, w - at.x), mini(tile_px, h - at.y))
			image.blit_rect(tile, Rect2i(Vector2i.ZERO, fit), at)
		note("  row %d / %d" % [row + 1, rows])
	note("rendered %d tiles in %d ms" % [rows * cols, Time.get_ticks_msec() - t0])
	var boundary := ZoneBoundary.find_in(get_tree())
	_storm_tint(image, boundary.polygon if boundary != null else PackedVector2Array())
	image.save_webp(out + "map.webp", true, 0.9)
	note("wrote map.webp (%d x %d)" % [w, h])
	vp.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## The new zone from where you'd stand: [name, from (x, z, eye height over
## the ground), look at (x, z, height over the ground)]
const VIEWS := [
	["37_out_of_the_outpost", Vector3(30, 1.7, 103), Vector3(240, 2, 140)],
	["37_haldens_from_the_hill", Vector3(760, 3.0, -700), Vector3(900, 4, -550)],
	["37_down_from_the_ridge", Vector3(450, 2.0, -1190), Vector3(520, 0, -700)],
	["37_ash_creek_farms", Vector3(520, 1.7, -120), Vector3(614, 2, -212)],
	["37_road_to_black_ridge", Vector3(700, 1.7, -1030), Vector3(560, 4, -1092)],
	["37_northwatch", Vector3(838, 1.7, -1150), Vector3(802, 5, -1340)],
	["37_east_to_the_storm", Vector3(1100, 1.7, -560), Vector3(1320, 2, -576)],
]


func _views() -> void:
	var zone := (load(ZONE) as PackedScene).instantiate() as Node3D
	for n in zone.find_children("*", "", true, false):
		if n is EnemySpawner:
			(n as EnemySpawner).enabled = false
	get_tree().root.add_child(zone)
	var hud := zone.get_node_or_null("HUD") as CanvasLayer
	var player := zone.get_node_or_null("Player") as Node3D
	for i in 60:
		await get_tree().process_frame
	if hud != null:
		hud.visible = false
	if player != null:
		player.process_mode = Node.PROCESS_MODE_DISABLED
	var eye := Camera3D.new()
	eye.fov = 75.0
	eye.far = 4000.0
	zone.add_child(eye)
	eye.make_current()
	for t in zone.find_children("*", "Terrain3D", true, false):
		t.call("set_camera", eye)
	var space := zone.get_world_3d().direct_space_state
	var ground := func(x: float, z: float) -> float:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x + 0.013, 300, z + 0.017), Vector3(x + 0.013, -60, z + 0.017), 1))
		return (hit["position"] as Vector3).y if not hit.is_empty() else 0.0
	for v: Array in VIEWS:
		var from: Vector3 = v[1]
		var to: Vector3 = v[2]
		eye.global_position = Vector3(from.x, ground.call(from.x, from.z) + from.y, from.z)
		eye.look_at(Vector3(to.x, ground.call(to.x, to.z) + to.y, to.z))
		for i in 40:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		for i in 60:
			await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / 60.0
		get_viewport().get_texture().get_image().save_jpg(out + str(v[0]) + ".jpg", 0.92)
		note("%s  %.1f ms/frame (%.0f fps)  at %s" % [v[0], ms, 1000.0 / ms, eye.global_position.snappedf(0.1)])


## Only what you'd see from above in daylight: no player, HUD, raiders,
## haze or draw distances (so tiles join up), and a high, clear sun.
func _prepare(zone: Node) -> void:
	var hud := zone.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
		hud.process_mode = Node.PROCESS_MODE_DISABLED
	var player := zone.get_node_or_null("Player") as Node3D
	if player != null:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.visible = false
	for n in zone.find_children("*", "", true, false):
		if n is EnemySpawner:
			(n as EnemySpawner).enabled = false
		elif n is GPUParticles3D or n is CPUParticles3D or n is FogVolume:
			(n as Node3D).visible = false
		elif n is CanvasLayer:
			(n as CanvasLayer).visible = false
		if n is GeometryInstance3D:
			var g := n as GeometryInstance3D
			g.visibility_range_begin = 0.0
			g.visibility_range_end = 0.0
			g.lod_bias = 100.0
		if n is DirectionalLight3D:
			# The ground's this far below the camera: in the shadows' reach
			# (past it, the cascades streak across the map)
			(n as DirectionalLight3D).directional_shadow_max_distance = CAMERA_HEIGHT + 120.0
		if n.has_method("set_process"):
			n.set_process(false)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.queue_free()
	# Vehicles move: they don't belong in the picture (the map marks them)
	for v in get_tree().get_nodes_in_group("vehicles"):
		(v as Node3D).visible = false
	var we := zone.get_node("Lighting/WorldEnvironment") as WorldEnvironment
	var env := we.environment.duplicate() as Environment
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = false
	env.ssao_enabled = true
	env.ambient_light_energy = 0.9
	we.environment = env
	var sun := zone.get_node("Lighting/Sun") as DirectionalLight3D
	sun.rotation_degrees = Vector3(-62, 35, 0)  # from the south-east, high
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = CAMERA_HEIGHT + 120.0
	sun.shadow_opacity = 0.75


## Past the playable edge: darker and greyer, like the storm. Inside, a
## little less saturated.
func _storm_tint(image: Image, edge: PackedVector2Array) -> void:
	if edge.size() < 3:
		return
	var storm := Color(0.3, 0.27, 0.25)
	for y in image.get_height():
		var z := RECT.position.y + (y + 0.5) / PX_PER_M
		# Where the edge crosses this row: inside between pairs of crossings
		var xs: Array[float] = []
		for i in edge.size():
			var a := edge[i]
			var b := edge[(i + 1) % edge.size()]
			if (a.y <= z) != (b.y <= z):
				xs.append(a.x + (z - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for x in image.get_width():
			var wx := RECT.position.x + (x + 0.5) / PX_PER_M
			var crossings := 0
			for c in xs:
				if c < wx:
					crossings += 1
			var c := image.get_pixel(x, y)
			var grey := c.get_luminance()
			if crossings % 2 == 1:
				# Inside: a little less saturated, so the markers stand out
				image.set_pixel(x, y, Color(grey, grey, grey).lerp(c, 0.78))
				continue
			image.set_pixel(x, y, Color(grey, grey, grey).lerp(c, 0.35).lerp(storm, 0.45) * 0.8)
