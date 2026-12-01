class_name NavRebaker
extends Node
## Rebakes a level's navmesh after structures are placed, destroyed or
## loaded, so raiders path around them.
##
## Requests are batched: a burst (loading a save with twenty walls) gives one
## bake a moment later. Baking runs on a worker thread. The level's navmesh
## resource is duplicated before the first runtime bake, so the saved
## resource (shared by every instance of the level) is never changed.
##
## A level's "Navigation" node is either one NavigationRegion3D, or (in a
## zone, Increment 15) a node holding a NavigationRegion3D per 100 m tile.
## With tiles, only the tiles near the change are rebaked.
##
## Usage: NavRebaker.request(any_node_in_the_level). It finds the level's
## "Navigation" node by walking up from that node.
##
## Bodies in the "nav_passable" group (settlement gates, 27) are left out of
## the bake, so paths run through them.
##
## The early zone's ground is Terrain3D (Increment 37), which Godot's own
## bake can't see: its faces under the tile are added to what's parsed, and
## the tile's baked from that.

signal baked

## Seconds to wait after the last request before baking.
const DELAY := 0.15
## A change this close to a tile's edge rebakes the neighbouring tile too (m).
const TILE_MARGIN := 10.0

var region: NavigationRegion3D
var _pending := false
## A bake over Terrain3D under way (37)
var _baking := false
var _wait := 0.0
var _own_mesh := false


## Asks for a rebake where `node` is. Safe to call often.

## The way on foot from `from` to `to` on `map`, looking through the whole
## navmesh: the early zone's hills (37) are more polygons than a path looks
## through by default, so a long way came back cut short.
static func full_path(map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	var q := NavigationPathQueryParameters3D.new()
	q.map = map
	q.start_position = from
	q.target_position = to
	q.path_search_max_polygons = 0
	var res := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(q, res)
	return res.path

static func request(node: Node) -> void:
	for region in regions_for(node):
		if not region.is_inside_tree():
			continue
		var rebaker := region.get_node_or_null("NavRebaker") as NavRebaker
		if rebaker == null:
			rebaker = NavRebaker.new()
			rebaker.name = "NavRebaker"
			rebaker.region = region
			region.add_child(rebaker)
		rebaker._pending = true
		rebaker._wait = DELAY


## The level's "Navigation" node above `node`: a NavigationRegion3D, or the
## node holding a zone's tiles (null if there's none).
static func find_navigation(node: Node) -> Node:
	var n := node
	while n != null:
		var nav := n.get_node_or_null("Navigation")
		if nav is NavigationRegion3D or (nav != null and _has_tiles(nav)):
			return nav
		n = n.get_parent()
	return null


## The single region of a level that has one (null for tiled zones).
static func find_region(node: Node) -> NavigationRegion3D:
	return find_navigation(node) as NavigationRegion3D


## The regions a change at `node` affects: the level's only region, or the
## tiles within TILE_MARGIN of the node's position.
static func regions_for(node: Node) -> Array[NavigationRegion3D]:
	var out: Array[NavigationRegion3D] = []
	var nav := find_navigation(node)
	if nav == null:
		return out
	if nav is NavigationRegion3D:
		out.append(nav)
		return out
	var n3 := node as Node3D
	if n3 == null or not n3.is_inside_tree():
		return out
	var p := n3.global_position
	for c in nav.get_children():
		var r := c as NavigationRegion3D
		if r == null or r.navigation_mesh == null:
			continue
		var box := r.navigation_mesh.filter_baking_aabb
		if p.x >= box.position.x - TILE_MARGIN and p.x <= box.end.x + TILE_MARGIN \
				and p.z >= box.position.z - TILE_MARGIN and p.z <= box.end.z + TILE_MARGIN:
			out.append(r)
	return out


## Every region under a level's Navigation node.
static func all_regions(nav: Node) -> Array[NavigationRegion3D]:
	var out: Array[NavigationRegion3D] = []
	if nav is NavigationRegion3D:
		out.append(nav)
	elif nav != null:
		for c in nav.get_children():
			if c is NavigationRegion3D:
				out.append(c)
	return out


## True while any region under `nav` is waiting for or running a rebake.
static func any_busy(nav: Node) -> bool:
	for r in all_regions(nav):
		var rb := r.get_node_or_null("NavRebaker") as NavRebaker
		if rb != null and rb.is_busy():
			return true
	return false


static func _has_tiles(nav: Node) -> bool:
	for c in nav.get_children():
		if c is NavigationRegion3D:
			return true
	return false


## True while a rebake is waiting or running.
func is_busy() -> bool:
	return _pending or _baking or (region != null and region.is_baking())


func _ready() -> void:
	if region == null:
		region = get_parent() as NavigationRegion3D
	# The tile takes in its new mesh there and then (22.1): left to its own
	# thread, a mesh that came while it was still taking in the last one was
	# sometimes dropped, and a new guard tower never reached anyone's paths.
	# One 100 m tile is quick; the zone-wide map still updates on its thread.
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	region.bake_finished.connect(_on_bake_finished)


## The baked mesh, handed to the navigation server ourselves (22.1): the
## region didn't always pass a rebaked mesh on (the bake fills in the same
## mesh, from another thread), so a guard tower could be in the mesh but not
## in anyone's paths.
func _on_bake_finished() -> void:
	_baking = false
	if region != null and is_instance_valid(region) and region.navigation_mesh != null:
		NavigationServer3D.region_set_navigation_mesh(region.get_rid(), region.navigation_mesh)
	baked.emit()


func _process(delta: float) -> void:
	if not _pending or region == null or region.is_baking() or _baking:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_pending = false
	if not _own_mesh and region.navigation_mesh != null:
		region.navigation_mesh = region.navigation_mesh.duplicate() as NavigationMesh
		_own_mesh = true
	# Gates (27) are left out: paths run through them, shut or not. The
	# geometry's read here and now (the bake itself runs on a thread), so
	# their bodies are off the structures layer just for that read.
	var lifted := lift_passable(region)
	var terrain := region.get_tree().get_first_node_in_group("zone_terrain") as Node3D
	if terrain != null and terrain.has_method("generate_nav_mesh_source_geometry"):
		var nm := region.navigation_mesh
		var source := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(nm, source, region)
		# A few metres past the tile: the terrain's points aren't on the tile lines
		var faces: PackedVector3Array = terrain.call("generate_nav_mesh_source_geometry", nm.filter_baking_aabb.grow(6.0), false)
		if not faces.is_empty():
			source.add_faces(faces, Transform3D.IDENTITY)
		_baking = true
		NavigationServer3D.bake_from_source_geometry_data_async(nm, source, _on_bake_finished)
	else:
		region.bake_navigation_mesh(true)
	for b: CollisionObject3D in lifted:
		if is_instance_valid(b):
			b.collision_layer = lifted[b]


## Takes the bodies in the "nav_passable" group (a settlement gate's leaves)
## off every layer while the navmesh's geometry is read. Returns
## {body: its layers} to put back.
static func lift_passable(node: Node) -> Dictionary:
	var out := {}
	if node == null or not node.is_inside_tree():
		return out
	for n in node.get_tree().get_nodes_in_group("nav_passable"):
		var b := n as CollisionObject3D
		if b != null and b.collision_layer != 0:
			out[b] = b.collision_layer
			b.collision_layer = 0
	return out
