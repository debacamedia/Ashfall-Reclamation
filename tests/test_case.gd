extends Node
## Base class for test suites. Each method named test_* runs in a fresh
## instance of the suite, which is freed afterwards (so nodes a test adds as
## children are cleaned up). Tests may `await` physics frames.

var failures: PackedStringArray = []

## The early zone (Increment 15): Outpost 17 at the origin, Halden's
## Crossing at HALDENS_AT, five more places, the ash-storm edge.
const ZONE_PATH := "res://levels/early_zone/early_zone.tscn"
var HALDENS_AT := ZoneLayout.early_position(Vector3(450, 0, -275))  # where it stood before the zone grew (37)


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_near(value: float, expected: float, tolerance: float, message: String) -> void:
	if absf(value - expected) > tolerance:
		failures.append("%s (got %.3f, expected %.3f ± %.3f)" % [message, value, expected, tolerance])


func check_between(value: float, low: float, high: float, message: String) -> void:
	if value < low or value > high:
		failures.append("%s (got %.3f, expected %.3f..%.3f)" % [message, value, low, high])


func wait_physics(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


## Builds a flat test floor with optional obstacles. Returns the floor node.
func make_static_box(size: Vector3, position: Vector3, layer := PhysicsLayers.STRUCTURES) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.position = position
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	return body


## Builds a flat navigable floor (with optional box obstacles: [size, position])
## inside a NavigationRegion3D, bakes it, and waits until paths work.
## Waits until a zone freed by the last test has left the navigation map:
## with the early zone's hills (37) the map takes a few seconds to sync, and
## paths meanwhile still run over the zone's navmesh (Outpost 17's tiles sit
## round the origin, where these floors go).
func wait_for_zone_gone(map: RID) -> void:
	var far := Vector3(600, 0, -600)
	for i in 900:
		if NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_closest_point(map, far).distance_to(far) > 100.0:
			return
		await get_tree().physics_frame


func make_nav_floor(size := Vector3(60, 1, 60), obstacles: Array = []) -> NavigationRegion3D:
	var region := NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.25
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	region.navigation_mesh = nm
	add_child(region)
	await wait_for_zone_gone(region.get_world_3d().navigation_map)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = PhysicsLayers.TERRAIN
	floor_body.position = Vector3(0, -size.y / 2.0, 0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	floor_body.add_child(shape)
	region.add_child(floor_body)
	for o in obstacles:
		var body := StaticBody3D.new()
		body.collision_layer = PhysicsLayers.STRUCTURES
		body.position = o[1]
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = o[0]
		cs.shape = b
		body.add_child(cs)
		region.add_child(body)
	region.bake_navigation_mesh(false)
	await wait_for_navigation(region.get_world_3d().navigation_map)
	return region


## Waits (up to ~5 s) until the navigation map answers path queries.
## The way on foot from `from` to `to` on `map`, searching the whole navmesh
## (the early zone's hills, 37, are far more polygons than a path looks
## through by default).
static func full_path(map: RID, from: Vector3, to: Vector3, optimize := true) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = from
	q.target_position = to
	q.path_search_max_polygons = 0
	q.path_postprocessing = NavigationPathQueryParameters3D.PATH_POSTPROCESSING_CORRIDORFUNNEL if optimize else NavigationPathQueryParameters3D.PATH_POSTPROCESSING_EDGECENTERED
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	return res.path


func wait_for_navigation(map: RID) -> void:
	for i in 300:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_regions(map).size() > 0:
			var probe := NavigationServer3D.map_get_closest_point(map, Vector3.ZERO)
			if NavigationServer3D.map_get_path(map, probe, probe + Vector3(1, 0, 0), true).size() > 0:
				return


## The Increment 10 starting kit (service rifle + pistol, 120 rifle rounds,
## 36 pistol rounds, one medkit). Older suites were written against it; call
## on a freshly instantiated player BEFORE adding it to the tree. The real
## start (Increment 11) is a machete plus scrap for a pipe pistol.
func classic_kit(p: PlayerController) -> PlayerController:
	var guns: Array[WeaponDefinition] = [
		load("res://resources/items/weapons/service_rifle.tres"),
		load("res://resources/items/weapons/pistol.tres"),
	]
	p.get_node("WeaponSlots").set("starting_weapons", guns)
	var kit: Dictionary[ItemDefinition, int] = {
		ItemDatabase.get_item(&"rifle_ammo"): 120,
		ItemDatabase.get_item(&"pistol_ammo"): 36,
		ItemDatabase.get_item(&"medkit"): 1,
	}
	p.get_node("Inventory").set("starting_items", kit)
	return p


## A fresh early zone (not yet added to the tree), with its player driven
## by tests and every raider spawner off except those in the named sites
## ("Outpost17", "HaldensCrossing").
func instance_zone(raiders_at: Array = []) -> Node3D:
	var zone := (load(ZONE_PATH) as PackedScene).instantiate() as Node3D
	for n in zone.find_children("*", "Node3D", true, false):
		if n is EnemySpawner:
			var site := str(zone.get_path_to(n)).get_slice("/", 0)
			(n as EnemySpawner).enabled = raiders_at.has(site)
	var p := zone.get_node("Player") as PlayerController
	p.controlled_locally = false
	p.head_bob_enabled = false
	return zone


## instance_zone(), added and settled, with navigation answering.
func load_zone(raiders_at: Array = []) -> Node3D:
	var zone := instance_zone(raiders_at)
	add_child(zone)
	await wait_physics(30)
	await wait_for_navigation(zone.get_world_3d().navigation_map)
	return zone
