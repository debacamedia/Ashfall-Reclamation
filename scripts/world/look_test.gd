class_name LookTest
extends Node3D
## Increment 36: the look test. A patch of the bigger, living world round
## Outpost 17, to settle the look before the zone is redone (from the
## approved proofs): dramatic hills (Terrain3D), nature taking back (the
## Stylized Nature MegaKit's trees, grass, flowers and rocks, their colours
## brought toward the real world by tools/make_muted_nature.py), Poly Haven
## ground textures, and Sky3D's day and night (a 24-minute day, moonlit
## nights). Built when it opens; nothing in the game changes.
##
## Fly with WASD and the mouse (Shift faster, Q / E down and up), keys 1 to
## 4 for dawn, noon, dusk and night, T to let time run, F3 for the frame
## rate, Esc back to the menu. Debug builds only (Run from Godot).

const AREA := 1024                  ## metres a side, centred on the outpost
const SPACING := 2.0                ## metres between the terrain's points
const PX := 512                     ## points a side (AREA / SPACING)
const PAD := Rect2(-48, -38, 124, 76)  ## Outpost 17's walls, and a little more
const PAD_BLEND := 46.0
const RIDGE_HEIGHT := 56.0          ## "more dramatic": ridges that hide what's behind them
const SEA_LEVEL := -3.0
const TEXTURES := "res://assets/terrain/polyhaven/"
const NATURE := "res://assets/nature/quaternius/"
const MUTED := "res://assets/nature/quaternius/muted/"

## The ground textures, in the terrain's order: [texture, scale, tint]
const GROUND := [
	["rocky_terrain_02", 0.11, Color(0.92, 0.94, 0.86)],   # 0 grassy ground
	["aerial_rocks_02", 0.06, Color(0.95, 0.95, 0.95)],    # 1 slopes, cliffs and the tops
	["forest_leaves_02", 0.12, Color(0.72, 0.74, 0.6)],    # 2 the creek's banks
	["grass_path_2", 0.12, Color(0.78, 0.77, 0.72)],       # 3 worn paths and roadsides
	["dry_ground_01", 0.1, Color(0.8, 0.78, 0.74)],        # 4 dried out, toward the storm
	["forest_ground_04", 0.12, Color(0.85, 0.85, 0.82)],   # 5 under the trees
	["forest_ground_04", 0.16, Color(0.62, 0.58, 0.54)],   # 6 the road: packed dirt and stones
	["burned_ground_01", 0.1, Color(0.9, 0.9, 0.9)],       # 7 ash near the storm
]
const G_GRASS := 0
const G_ROCK := 1
const G_MOSS := 2
const G_PATH := 3
const G_DRY := 4
const G_FOREST := 5
const G_ROAD := 6
const G_ASH := 7

## Plants and rocks: [model, how far it's drawn, casts a shadow]
const PLANTS := [
	["CommonTree_1", 420.0, true], ["CommonTree_2", 420.0, true], ["CommonTree_3", 420.0, true],
	["CommonTree_4", 420.0, true], ["CommonTree_5", 420.0, true],
	["Pine_1", 420.0, true], ["Pine_2", 420.0, true], ["Pine_3", 420.0, true], ["Pine_4", 420.0, true], ["Pine_5", 420.0, true],
	["TwistedTree_1", 420.0, true], ["TwistedTree_2", 420.0, true], ["TwistedTree_3", 420.0, true],
	["DeadTree_1", 420.0, true], ["DeadTree_2", 420.0, true], ["DeadTree_3", 420.0, true], ["DeadTree_4", 420.0, true], ["DeadTree_5", 420.0, true],
	["Bush_Common", 160.0, true], ["Bush_Common_Flowers", 160.0, true], ["Fern_1", 90.0, false],
	["Plant_1", 90.0, false], ["Plant_7", 90.0, false],
	["Grass_Common_Short", 70.0, false], ["Grass_Common_Tall", 70.0, false], ["Grass_Wispy_Short", 70.0, false], ["Grass_Wispy_Tall", 70.0, false],
	["Flower_3_Group", 60.0, false], ["Clover_1", 50.0, false],
	["Rock_Medium_1", 300.0, true], ["Rock_Medium_2", 300.0, true], ["Rock_Medium_3", 300.0, true],
]

var terrain: Terrain3D
var sky: Sky3D
var camera: Camera3D
## Counts of what was placed (read by tests and shown on screen)
var placed := {}

var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _woods := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _plant_ids := {}
var _label: Label
var _yaw := 0.0
var _pitch := -0.15
var _time_runs := false
var _built_ms := 0


func _ready() -> void:
	var started := Time.get_ticks_msec()
	_rng.seed = 36
	_noise.seed = 17
	_noise.frequency = 1.0 / 220.0
	_noise.fractal_octaves = 4
	_detail.seed = 5
	_detail.frequency = 1.0 / 45.0
	_woods.seed = 23
	_woods.frequency = 1.0 / 140.0
	_woods.fractal_octaves = 3
	_build_sky()
	_build_terrain()
	_place_plants()
	_build_camera()
	_built_ms = Time.get_ticks_msec() - started
	print("Look test built in %d ms: %s" % [_built_ms, placed])


# ---------------------------------------------------------------- the land

## Height in metres at (x, z): rolling ground, a high ridge to the north-east,
## a creek valley to the south-east, the coast to the west, flat round the
## outpost.
func height_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := 6.0 + _noise.get_noise_2d(x, z) * 14.0 + _detail.get_noise_2d(x, z) * 1.5
	# The ridge: a long back running north-east, with peaks along it
	var rd := _seg_dist(p, Vector2(40, -150), Vector2(470, -330))
	var crest := 0.7 + 0.3 * sin(x * 0.021) * cos(z * 0.017)
	var ridge := exp(-pow(rd / 72.0, 2.0))
	# Crags along the top: sharp-edged noise, strongest on the crest
	var crag := 1.0 - absf(_detail.get_noise_2d(x * 0.6, z * 0.6))
	h += RIDGE_HEIGHT * crest * ridge + 9.0 * crag * crag * ridge
	# A second, lower ridge to the north-west, closing the valley
	h += 32.0 * exp(-pow(_seg_dist(p, Vector2(-120, -260), Vector2(80, -420)) / 64.0, 2.0))
	# The creek valley, winding south-east
	var vd := _valley_dist(p)
	h -= 10.0 * exp(-pow(vd / 55.0, 2.0))
	h = minf(h, h * 0.4 + 3.0) if vd < 12.0 else h
	# Down to the sea in the west
	var coast := smoothstep(-80.0, -190.0, x)
	h = lerpf(h, SEA_LEVEL - 2.5, coast)
	# The road, cut in
	var road := _road_dist(p)
	if road < 9.0:
		h = lerpf(_road_height(p), h, smoothstep(4.0, 9.0, road))
	# Level round the outpost
	var out := _outside(p, PAD)
	return h * smoothstep(0.0, PAD_BLEND, out) - 0.03


func _outside(p: Vector2, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)
	return Vector2(dx, dz).length()


func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
	return p.distance_to(a + (b - a) * t)


const VALLEY := [Vector2(110, 70), Vector2(220, 150), Vector2(340, 170), Vector2(470, 260)]
const ROAD := [Vector2(0, 24), Vector2(0, 75), Vector2(60, 105), Vector2(170, 118), Vector2(300, 112), Vector2(420, 60), Vector2(500, 20)]


func _valley_dist(p: Vector2) -> float:
	var best := INF
	for i in VALLEY.size() - 1:
		best = minf(best, _seg_dist(p, VALLEY[i], VALLEY[i + 1]))
	return best


func _road_dist(p: Vector2) -> float:
	var best := INF
	for i in ROAD.size() - 1:
		best = minf(best, _seg_dist(p, ROAD[i], ROAD[i + 1]))
	return best


## The road's own level: the ground's, smoothed along it.
func _road_height(p: Vector2) -> float:
	var h := 6.0 + _noise.get_noise_2d(p.x, p.y) * 14.0
	h -= 10.0 * exp(-pow(_valley_dist(p) / 55.0, 2.0)) * 0.7
	return h * smoothstep(0.0, PAD_BLEND, _outside(p, PAD))


func _build_terrain() -> void:
	terrain = Terrain3D.new()
	terrain.name = "Terrain3D"
	terrain.free_editor_textures = false
	terrain.region_size = Terrain3D.SIZE_512
	terrain.vertex_spacing = SPACING
	terrain.collision_layer = PhysicsLayers.TERRAIN
	terrain.collision_mask = 0
	add_child(terrain)
	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.auto_shader_enabled = false
	for i in GROUND.size():
		terrain.assets.set_texture_asset(i, _ground_texture(i))
	var half := AREA / 2.0
	var h := PackedFloat32Array()
	h.resize(PX * PX)
	for z in PX:
		for x in PX:
			h[z * PX + x] = height_at(x * SPACING - half, z * SPACING - half)
	var heights := Image.create_from_data(PX, PX, false, Image.FORMAT_RF, h.to_byte_array())
	var c := PackedFloat32Array()
	c.resize(PX * PX)
	for z in PX:
		for x in PX:
			c[z * PX + x] = Terrain3DUtil.as_float(_ground_at(h, x, z))
	var control := Image.create_from_data(PX, PX, false, Image.FORMAT_RF, c.to_byte_array())
	terrain.data.import_images([heights, control, null], Vector3(-half, 0, -half), 0.0, 1.0)
	# The sea, to the west
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1600, 2400)
	sea.mesh = plane
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.13, 0.24, 0.27, 0.92)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.metallic = 0.2
	sea.material_override = m
	sea.position = Vector3(-1000, SEA_LEVEL, 0)
	add_child(sea)


func _ground_texture(i: int) -> Terrain3DTextureAsset:
	var t := Terrain3DTextureAsset.new()
	t.name = GROUND[i][0]
	t.albedo_texture = load(TEXTURES + GROUND[i][0] + "_albedo_height.webp")
	t.normal_texture = load(TEXTURES + GROUND[i][0] + "_normal_rough.webp")
	t.uv_scale = GROUND[i][1]
	t.albedo_color = GROUND[i][2]
	t.detiling_rotation = 0.2
	t.detiling_shift = 0.2
	return t


## Which ground where: grass by default, moss down the creek, forest floor in
## the woods, dry tops, rock on the steep, gravel on the road, ash far east.
func _ground_at(heights: PackedFloat32Array, x: int, z: int) -> int:
	var half := AREA / 2.0
	var p := Vector2(x * SPACING - half, z * SPACING - half)
	var h := heights[z * PX + x]
	var slope := _slope(heights, x, z)
	# Grass, with what's over it blended in (soft edges, never patches)
	var base := G_GRASS
	var over := G_GRASS
	var blend := 0.0
	var woods := _woods.get_noise_2d(p.x, p.y)
	var grain := _detail.get_noise_2d(p.x * 3.0, p.y * 3.0) * 0.5 + 0.5
	var vd := _valley_dist(p)
	if vd < 40.0:
		over = G_MOSS
		blend = (1.0 - smoothstep(10.0, 40.0, vd)) * (0.45 + 0.4 * grain)
	elif woods > 0.05:
		over = G_FOREST
		blend = smoothstep(0.05, 0.3, woods) * (0.6 + 0.4 * grain)
	# The tops: rock coming through the grass, more of it higher up
	var high := smoothstep(20.0, 42.0, h) * (0.55 + 0.6 * grain)
	if high > blend:
		over = G_ROCK
		blend = clampf(high, 0.0, 1.0)
	# Toward the storm: dried out, then ash
	var ash := smoothstep(330.0, 450.0, p.x - p.y * 0.3)
	if ash > 0.25:
		base = G_DRY
		over = G_ASH
		blend = smoothstep(0.35, 0.8, ash) * (0.7 + 0.3 * grain)
	# Where the sea meets the land (the west coast only: low ground inland stays green)
	if h < SEA_LEVEL + 1.5 and p.x < -60.0:
		base = G_PATH
		blend = 0.0
	# Rock on the steep
	if slope > 0.5:
		over = G_ROCK
		blend = maxf(blend, clampf((slope - 0.5) / 0.3, 0.0, 1.0))
		if slope > 0.85:
			# Bare rock (never the same texture as base and overlay: that draws black)
			base = G_ROCK
			over = G_GRASS
			blend = 0.0
	var road := _road_dist(p)
	if road < 3.2:
		base = G_ROAD
		blend = 0.0
	elif road < 6.5:
		over = G_PATH
		blend = 1.0 - (road - 3.2) / 3.3
	if _outside(p, PAD) < 2.0 and base != G_ROAD:
		base = G_PATH
	# The same texture blended over itself draws black
	if over == base:
		blend = 0.0
	return Terrain3DUtil.enc_base(base) | Terrain3DUtil.enc_overlay(over) | Terrain3DUtil.enc_blend(int(blend * 255.0))


## Rise over run at a pixel.
func _slope(heights: PackedFloat32Array, x: int, z: int) -> float:
	var x0 := clampi(x - 1, 0, PX - 1)
	var x1 := clampi(x + 1, 0, PX - 1)
	var z0 := clampi(z - 1, 0, PX - 1)
	var z1 := clampi(z + 1, 0, PX - 1)
	var dx := (heights[z * PX + x1] - heights[z * PX + x0]) / (float(x1 - x0) * SPACING)
	var dz := (heights[z1 * PX + x] - heights[z0 * PX + x]) / (float(z1 - z0) * SPACING)
	return Vector2(dx, dz).length()


# ---------------------------------------------------------------- plants

func _place_plants() -> void:
	for i in PLANTS.size():
		var a := Terrain3DMeshAsset.new()
		a.name = PLANTS[i][0]
		a.scene_file = _muted_scene(PLANTS[i][0])
		a.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_ON if PLANTS[i][2] else RenderingServer.SHADOW_CASTING_SETTING_OFF
		a.lod0_range = PLANTS[i][1]
		a.fade_margin = 8.0
		terrain.assets.set_mesh_asset(i, a)
		_plant_ids[PLANTS[i][0]] = i
	var xforms := {}
	var half := AREA / 2.0
	# Trees, on a jittered 7 m grid
	for gz in range(int(-half) + 4, int(half) - 4, 7):
		for gx in range(int(-half) + 4, int(half) - 4, 7):
			var p := Vector2(gx + _rng.randf_range(-3, 3), gz + _rng.randf_range(-3, 3))
			var kind := _tree_for(p)
			if kind != "":
				_add(xforms, kind, p, _rng.randf_range(0.75, 1.35))
	# Bushes, rocks and small plants everywhere, thinner away from the woods
	for gz in range(int(-half) + 2, int(half) - 2, 5):
		for gx in range(int(-half) + 2, int(half) - 2, 5):
			var p := Vector2(gx + _rng.randf_range(-2.4, 2.4), gz + _rng.randf_range(-2.4, 2.4))
			var kind := _small_for(p)
			if kind != "":
				_add(xforms, kind, p, _rng.randf_range(0.7, 1.3))
	# Grass and flowers, close in (within 260 m of the outpost), on a 1.6 m grid
	for gz in range(-260, 260, 2):
		for gx in range(-260, 260, 2):
			if gx * gx + gz * gz > 260 * 260:
				continue
			var p := Vector2(gx + _rng.randf_range(-0.9, 0.9), gz + _rng.randf_range(-0.9, 0.9))
			var kind := _grass_for(p)
			if kind != "":
				_add(xforms, kind, p, _rng.randf_range(0.55, 1.05) if kind != "Flower_3_Group" else _rng.randf_range(0.4, 0.6))
	for kind: String in xforms:
		var list: Array[Transform3D] = []
		list.assign(xforms[kind])
		terrain.instancer.add_transforms(_plant_ids[kind], list)
		placed[kind] = list.size()


## A plant with its colours brought toward the real world: the muted
## textures in place of the cartoon ones, leaves rough and lit from behind.
func _muted_scene(kind: String) -> PackedScene:
	var root := (load(NATURE + kind + ".gltf") as PackedScene).instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := mi.mesh.duplicate() as Mesh
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s) as StandardMaterial3D
			if m == null:
				continue
			m = m.duplicate() as StandardMaterial3D
			var tex := m.albedo_texture
			var file := tex.resource_path.get_file().get_basename() if tex != null else ""
			if ResourceLoader.exists(MUTED + file + ".png"):
				m.albedo_texture = load(MUTED + file + ".png")
			m.roughness = 0.92
			m.metallic_specular = 0.3
			if file.begins_with("Lea") or file in ["Grass", "Flowers"]:
				# Leaves and grass: light comes through them
				m.backlight_enabled = true
				m.backlight = Color(0.16, 0.2, 0.08)
			mesh.surface_set_material(s, m)
		mi.mesh = mesh
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


func _add(xforms: Dictionary, kind: String, p: Vector2, scale: float) -> void:
	var y := terrain.data.get_height(Vector3(p.x, 0, p.y))
	if is_nan(y):
		return
	var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * scale)
	if not xforms.has(kind):
		xforms[kind] = []
	xforms[kind].append(Transform3D(b, Vector3(p.x, y - 0.05, p.y)))


## Clear of the outpost, the road, the sea and the steep.
func _clear(p: Vector2, margin: float) -> bool:
	if _outside(p, PAD) < margin or _road_dist(p) < 4.0 + margin * 0.3:
		return false
	var h := terrain.data.get_height(Vector3(p.x, 0, p.y))
	if is_nan(h) or h < SEA_LEVEL + 1.0:
		return false
	var n := terrain.data.get_normal(Vector3(p.x, 0, p.y))
	return n.y > 0.8


func _tree_for(p: Vector2) -> String:
	if not _clear(p, 14.0):
		return ""
	var woods := _woods.get_noise_2d(p.x, p.y)
	var ash := smoothstep(330.0, 450.0, p.x - p.y * 0.3)
	var h := terrain.data.get_height(Vector3(p.x, 0, p.y))
	var chance := clampf((woods + 0.05) * 2.2, 0.0, 0.9)
	if _valley_dist(p) < 45.0:
		chance = maxf(chance, 0.35)
	chance = lerpf(chance, 0.25, ash)
	if _rng.randf() > chance:
		return ""
	if ash > 0.5 or _rng.randf() < 0.18:
		return "DeadTree_%d" % _rng.randi_range(1, 5)
	if h > 20.0:
		return "Pine_%d" % _rng.randi_range(1, 5)
	if _valley_dist(p) < 45.0 and _rng.randf() < 0.5:
		return "TwistedTree_%d" % _rng.randi_range(1, 3)
	return "CommonTree_%d" % _rng.randi_range(1, 5)


func _small_for(p: Vector2) -> String:
	if not _clear(p, 6.0):
		return ""
	var ash := smoothstep(330.0, 450.0, p.x - p.y * 0.3)
	if ash > 0.6:
		return "Rock_Medium_%d" % _rng.randi_range(1, 3) if _rng.randf() < 0.04 else ""
	var woods := _woods.get_noise_2d(p.x, p.y)
	var r := _rng.randf()
	if r < 0.025:
		return "Rock_Medium_%d" % _rng.randi_range(1, 3)
	if r < 0.025 + clampf(woods + 0.3, 0.0, 0.6) * 0.18:
		return ["Bush_Common", "Bush_Common_Flowers", "Fern_1", "Plant_1", "Plant_7"][_rng.randi_range(0, 4)]
	return ""


func _grass_for(p: Vector2) -> String:
	if not _clear(p, 3.0):
		return ""
	var ash := smoothstep(330.0, 450.0, p.x - p.y * 0.3)
	if _rng.randf() < ash:
		return ""
	var r := _rng.randf()
	var valley := _valley_dist(p) < 40.0
	if r < 0.008:
		return "Flower_3_Group"
	if r < 0.025:
		return "Clover_1"
	if r < (0.75 if valley else 0.55):
		# Mostly fine, wispy grass; the broad-bladed kind now and then
		return ["Grass_Wispy_Short", "Grass_Wispy_Short", "Grass_Wispy_Tall", "Grass_Common_Short", "Grass_Common_Tall"][_rng.randi_range(0, 4)]
	return ""


# ---------------------------------------------------------------- sky

func _build_sky() -> void:
	sky = Sky3D.new()
	sky.name = "Sky3D"
	add_child(sky)
	# The settlement clock's day: 24 minutes
	sky.minutes_per_day = 24.0
	sky.game_time_enabled = false
	sky.current_time = 11.0
	var env := sky.environment
	if env != null:
		env.ssao_enabled = true
		env.ssao_intensity = 1.4
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = 1.1
		env.glow_enabled = true
		env.glow_intensity = 0.25
		env.adjustment_enabled = true
		env.adjustment_saturation = 0.92
	# A little more air between here and the far hills
	if sky.sky != null:
		sky.sky.fog_density = 0.0011


## Hours on the 24-hour clock (dawn 6.2, noon 12, dusk 18.6, night 23).
func set_time(hours: float) -> void:
	sky.current_time = hours


# ---------------------------------------------------------------- flying round

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 75.0
	camera.far = 2400.0
	add_child(camera)
	camera.position = Vector3(10, 4.5, 60)
	_yaw = deg_to_rad(20.0)
	camera.rotation = Vector3(_pitch, _yaw, 0)
	terrain.collision_target = camera
	terrain.clipmap_target = camera
	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	layer.add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * 0.0025
		_pitch = clampf(_pitch - event.relative.y * 0.0025, -1.45, 1.45)
		camera.rotation = Vector3(_pitch, _yaw, 0)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: set_time(6.2)
			KEY_2: set_time(12.0)
			KEY_3: set_time(18.6)
			KEY_4: set_time(23.0)
			KEY_T:
				_time_runs = not _time_runs
				sky.game_time_enabled = _time_runs
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _process(delta: float) -> void:
	if camera == null:
		return
	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir -= camera.global_basis.z
	if Input.is_key_pressed(KEY_S): dir += camera.global_basis.z
	if Input.is_key_pressed(KEY_A): dir -= camera.global_basis.x
	if Input.is_key_pressed(KEY_D): dir += camera.global_basis.x
	if Input.is_key_pressed(KEY_E): dir += Vector3.UP
	if Input.is_key_pressed(KEY_Q): dir -= Vector3.UP
	var speed := 60.0 if Input.is_key_pressed(KEY_SHIFT) else 14.0
	camera.position += dir.normalized() * speed * delta if dir != Vector3.ZERO else Vector3.ZERO
	var ground := terrain.data.get_height(camera.position)
	if not is_nan(ground):
		camera.position.y = maxf(camera.position.y, ground + 1.6)
	_label.text = "LOOK TEST  ·  %s  ·  %d fps  ·  WASD + mouse, Shift fast, Q/E down/up  ·  1 dawn  2 noon  3 dusk  4 night  ·  T time %s  ·  Esc menu" % [
		_clock(), Engine.get_frames_per_second(), "running" if _time_runs else "held"]


func _clock() -> String:
	var t := sky.current_time
	return "%02d:%02d" % [int(t), int(fmod(t, 1.0) * 60.0)]
