extends "res://tools/build_early_zone.gd"
## Builds the mid zone (Increment 25): the band of country east of the early
## zone on the Regional Buildout Map (docs/art/regional_buildout_map.png),
## from Red Mesa in the north round to Raider Camp Scorch in the south.
##
## Same builder as the early zone, with its own data; the two zones share
## one map frame (1 px of the map = 1.1 m, Outpost 17 at the origin), so
## the road east out of Halden's Crossing crosses the early zone's edge and
## the mid zone's at the same spot (656.6, -288), where ZoneExits take you
## between them.
##
## Run from the project root (re-running rebuilds everything it makes):
##
##     godot --headless --path . -s res://tools/build_mid_zone.gd
##     … -- zone-only       (just mid_zone.tscn)
##     … -- zone-only bake  (that, and a fresh navmesh)
##
## Then render its map picture (needs a window):
##     godot --path . -s res://tools/render_map.gd -- mid_zone
##
## Writes levels/mid_zone/ (mid_zone.tscn, terrain.scn, roads.scn,
## rocks.scn, navigation.scn, mid_zone_environment.tres, materials/).
##
## The seven places are site scenes from tools/build_mid_sites.gd (Increment
## 26); in 25 they were blockouts. Build the sites first.
##
## Where the map put two of them inside the early zone's edge as built
## (Dry River Pump Station and Broken Spur Truck Stop) they've moved east
## and south into the mid zone, keeping their places relative to the rest.


func _init() -> void:
	OUT = "res://levels/mid_zone/"
	ZONE_NODE = "MidZone"
	REGION_NAME = "Mid Zone"
	SCENE_FILE = "mid_zone.tscn"
	ENV_FILE = "mid_zone_environment.tres"
	SPAWN = Vector3(1340, 0.05, -578)  # where the road from the early zone comes in
	RAIL_BUFFER_STOP = false
	# Increment 37: the early zone has Terrain3D hills; this zone keeps its
	# flat ground for now, out east of it
	USE_TERRAIN3D = false
	T_MIN = Vector2(500, -1900)
	T_MAX = Vector2(2500, 700)

	## Places: node name -> [display name, centre (x, z), radius, compass name]
	PLACES = {
		"RedMesa": ["Red Mesa", Vector2(1450, -1023), 85.0, "Red Mesa"],
		"DryRiverPumpStation": ["Dry River Pump Station", Vector2(1502, -743), 70.0, "Dry River"],
		"CinderQuarry": ["Cinder Quarry", Vector2(1640, -833), 85.0, "Cinder Quarry"],
		"IronVeinRailYard": ["Iron Vein Rail Yard", Vector2(1580, -588), 90.0, "Iron Vein"],
		"Dusthaven": ["Dusthaven", Vector2(1520, -393), 100.0, "Dusthaven"],
		"BrokenSpurTruckStop": ["Broken Spur Truck Stop", Vector2(1350, -193), 60.0, "Broken Spur"],
		"RaiderCampScorch": ["Raider Camp Scorch", Vector2(1490, -128), 70.0, "Scorch"],
	}

	## The playable area. Its west side is the early zone's east edge, point
	## for point, so the two zones meet without a gap or an overlap
	## (Increment 37: the zone moved east by ZoneLayout.MID_SHIFT, keeping its
	## size, and its west side follows the bigger early zone's edge).
	EDGE = [
		Vector2(1320, -460), Vector2(1220, -140), Vector2(1154.3, -79.3), Vector2(1270, -38),
		Vector2(1430, -13), Vector2(1590, -48), Vector2(1640, -168), Vector2(1660, -308),
		Vector2(1685, -438), Vector2(1710, -578), Vector2(1750, -708), Vector2(1800, -848),
		Vector2(1810, -1008), Vector2(1740, -1148), Vector2(1570, -1203), Vector2(1370, -1208),
		Vector2(1213.6, -1175.1), Vector2(1220, -1160), Vector2(1300, -800),
	]
	SEA_EDGES = []

	ROADS = [
		# From the early zone (it starts in the storm, past the edge) to the
		# junction west of the rail yard, then along the yard's north side and
		# on east toward the late zone
		["EastRoad", "main", 7.0, [Vector2(1250, -571), Vector2(1313.2, -576), Vector2(1376, -578), Vector2(1440, -585),
			Vector2(1462, -593), Vector2(1495, -618), Vector2(1540, -634), Vector2(1600, -638),
			Vector2(1660, -630), Vector2(1740, -620)]],
		# North: past Dry River Pump Station to the foot of Red Mesa
		["RoadNorth", "gravel", 5.5, [Vector2(1462, -593), Vector2(1455, -648), Vector2(1444, -708),
			Vector2(1444, -768), Vector2(1452, -816), Vector2(1460, -888), Vector2(1462, -940)]],
		["RoadToQuarry", "gravel", 5.0, [Vector2(1452, -816), Vector2(1510, -819), Vector2(1556, -829)]],
		# South: down Dusthaven's main street to Broken Spur
		["RoadSouth", "gravel", 6.0, [Vector2(1462, -593), Vector2(1472, -538), Vector2(1492, -486),
			Vector2(1512, -448), Vector2(1520, -393), Vector2(1516, -330), Vector2(1472, -286),
			Vector2(1412, -258), Vector2(1376, -240)]],
		["TrailToScorch", "trail", 4.0, [Vector2(1518, -318), Vector2(1522, -268), Vector2(1506, -216),
			Vector2(1496, -194)]],
	]
	## The railway from the early zone, through the rail yard and on east
	RAIL = [Vector2(1290, -492), Vector2(1350, -501), Vector2(1370, -516), Vector2(1450, -546), Vector2(1510, -567),
		Vector2(1570, -585), Vector2(1630, -601), Vector2(1710, -621), Vector2(1790, -640)]

	VEHICLES = []
	SURVIVORS = []
	TIMBER = [
		[Vector2(1390, -448), 26.0, 6, 2], [Vector2(1600, -728), 28.0, 6, 2], [Vector2(1390, -928), 26.0, 5, 2],
		[Vector2(1610, -248), 26.0, 5, 2], [Vector2(1220, -113), 28.0, 6, 2], [Vector2(1650, -488), 24.0, 4, 2],
	]
	SIGNPOSTS = [
		[Vector2(1452, -606), ["IronVeinRailYard", "DryRiverPumpStation", "Dusthaven"]],
		[Vector2(1440, -823), ["RedMesa", "CinderQuarry", "DryRiverPumpStation"]],
		[Vector2(1530, -320), ["RaiderCampScorch", "BrokenSpurTruckStop", "Dusthaven"]],
	]
	TINTS = [
		[Vector2(1460, -1108), 260.0, Color(1.1, 0.78, 0.64)],   # Red Mesa: red earth
		[Vector2(1490, -98), 190.0, Color(1.08, 0.8, 0.66)],    # Scorch: red earth
		[Vector2(1180, -88), 120.0, Color(1.05, 0.84, 0.72)],
		[Vector2(1650, -833), 160.0, Color(0.72, 0.71, 0.72)],  # Cinder Quarry: grey dust
		[Vector2(1520, -393), 150.0, Color(0.84, 0.8, 0.74)],   # Dusthaven: trodden
		[Vector2(1580, -588), 120.0, Color(0.8, 0.76, 0.7)],    # the rail yard: cinders
		[Vector2(1502, -743), 90.0, Color(0.9, 0.9, 0.82)],     # Dry River: damp
	]
	## [style, material, centre, radius, count, width min, width max, height / width]
	ROCK_CLUSTERS = [
		["mesa", "rock_red", Vector2(1470, -1138), 95.0, 9, 30.0, 62.0, Vector2(0.34, 0.5)],  # the mesa itself
		["mesa", "rock_red", Vector2(1340, -1108), 70.0, 5, 16.0, 30.0, Vector2(0.4, 0.7)],
		["mesa", "rock_red", Vector2(1580, -1088), 70.0, 5, 14.0, 28.0, Vector2(0.45, 0.75)],
		["mesa", "rock_red", Vector2(1520, -63), 70.0, 7, 14.0, 30.0, Vector2(0.45, 0.8)],   # round Scorch
		["mesa", "rock_red", Vector2(1390, -73), 50.0, 4, 10.0, 22.0, Vector2(0.45, 0.8)],
		["mesa", "rock_red", Vector2(1170, -103), 55.0, 5, 10.0, 22.0, Vector2(0.45, 0.8)],
		["hill", "rock_dark", Vector2(1735, -938), 80.0, 5, 22.0, 40.0, Vector2(0.3, 0.5)],  # behind the quarry
		["boulder", "rock_dark", Vector2(1650, -833), 140.0, 14, 3.0, 9.0, Vector2(0.5, 0.8)],
		["mesa", "rock_red", Vector2(1630, -348), 45.0, 4, 10.0, 20.0, Vector2(0.45, 0.8)],
		["boulder", "rock_red", Vector2(1370, -748), 50.0, 5, 5.0, 12.0, Vector2(0.5, 0.8)],
		["boulder", "rock_tan", Vector2(1510, -618), 520.0, 70, 2.0, 6.0, Vector2(0.45, 0.8)],
	]

	EXITS = [
		["ToEarlyZone", Vector2(1313.2, -576), 14.0, "res://levels/early_zone/early_zone.tscn", &"FromMidZone", "the Early Zone",
			Vector2(1340, -564), 90.0],
	]
	ARRIVALS = [
		["FromEarlyZone", Vector2(1341, -578), 90.0],
	]


# ================================================================ the places

## Each place is a site scene built by tools/build_mid_sites.gd (Increment
## 26; they were blockouts in 25), placed at its spot in PLACES.
const SITE_FOLDERS := {
	"RedMesa": "red_mesa", "DryRiverPumpStation": "dry_river_pump_station", "CinderQuarry": "cinder_quarry",
	"IronVeinRailYard": "iron_vein_rail_yard", "Dusthaven": "dusthaven",
	"BrokenSpurTruckStop": "broken_spur_truck_stop", "RaiderCampScorch": "raider_camp_scorch",
}


func _add_places(zone: Node3D) -> void:
	for key: String in PLACES:
		var folder: String = SITE_FOLDERS[key]
		var site := (load("res://levels/%s/%s.tscn" % [folder, folder]) as PackedScene).instantiate() as Node3D
		site.name = key
		var c: Vector2 = PLACES[key][1]
		site.position = Vector3(c.x, 0, c.y)
		zone.add_child(site)
