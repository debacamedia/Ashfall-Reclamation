class_name ZoneGround
extends RefCounted
## Increment 37: the early zone's ground height anywhere, without the zone
## loaded (moving saved games, placing things when the zone is built). The
## zone builder works the heights out and saves them as an image,
## HEIGHTS (one height every STEP metres from ORIGIN); this reads it back,
## blending between points. The terrain in the level (Terrain3D) is made
## from the same heights.

const HEIGHTS := "res://levels/early_zone/ground_heights.res"

static var _image: Image
static var _origin := Vector2.ZERO
static var _step := 4.0
static var _tried := false


## The ground's height at (x, z) in the early zone (0 where none is known).
static func height(x: float, z: float) -> float:
	if not _load():
		return 0.0
	var fx := (x - _origin.x) / _step
	var fz := (z - _origin.y) / _step
	var w := _image.get_width()
	var h := _image.get_height()
	if fx < 0.0 or fz < 0.0 or fx > w - 1 or fz > h - 1:
		return 0.0
	var x0 := mini(int(fx), w - 2)
	var z0 := mini(int(fz), h - 2)
	var tx := fx - x0
	var tz := fz - z0
	var a := lerpf(_image.get_pixel(x0, z0).r, _image.get_pixel(x0 + 1, z0).r, tx)
	var b := lerpf(_image.get_pixel(x0, z0 + 1).r, _image.get_pixel(x0 + 1, z0 + 1).r, tx)
	return lerpf(a, b, tz)


## Uses `image` (heights, one every `step` m from `origin`) from now on
## (the zone builder, before it has saved them).
static func use(image: Image, origin: Vector2, step: float) -> void:
	_image = image
	_origin = origin
	_step = step
	_tried = true


static func _load() -> bool:
	if _image != null:
		return true
	if _tried:
		return false
	_tried = true
	if not ResourceLoader.exists(HEIGHTS):
		return false
	var img := load(HEIGHTS) as Image
	if img == null:
		return false
	_image = img
	_origin = Vector2(float(img.get_meta("origin_x", 0.0)), float(img.get_meta("origin_z", 0.0)))
	_step = float(img.get_meta("step", 4.0))
	return true
