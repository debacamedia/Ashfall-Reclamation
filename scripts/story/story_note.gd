class_name StoryNote
extends Interactable
## A piece of the story you can pick up and read (Increment 35): one of
## Sgt. Vance's log pages on a desk, or something a raider carried (a dog
## tag, written orders) where it fell. E reads it; it goes into your
## Journal. A page on a desk stays there to read again; something a raider
## dropped is taken.

## Its entry in StoryBeats
@export var entry_id: StringName = &""
## Taken when read (dropped by a raider), or left where it is (a desk)
@export var taken := false


func _ready() -> void:
	action_name = "Read"
	max_distance = 2.6
	var e := StoryBeats.entry(entry_id)
	object_name = String(e.get("title", "the note"))
	if get_child_count() == 0:
		_build()


func get_prompt(interactor: Node3D) -> String:
	var p := interactor as PlayerController
	var e := StoryBeats.entry(entry_id)
	var name_ := String(e.get("title", "the note"))
	if taken:
		return "Pick up %s" % name_
	if p != null and p.story != null and p.story.has_entry(entry_id):
		return "Read %s again" % name_
	return "Read %s" % name_


func get_block_reason(interactor: Node3D) -> String:
	return "" if interactor is PlayerController and (interactor as PlayerController).story != null else "Can't do that"


func _perform(interactor: Node3D) -> void:
	var p := interactor as PlayerController
	if p == null or p.story == null or StoryReader.just_closed(get_tree()):
		return
	p.story.find(entry_id, true)
	if taken:
		p.story.picked_up(entry_id)
		queue_free()


## A page (or a dog tag) and something to aim at, when it's made in code.
func _build() -> void:
	var e := StoryBeats.entry(entry_id)
	var tag: bool = e.get("id", &"") == &"dog_tag"
	var mesh := MeshInstance3D.new()
	mesh.name = "Paper"
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.004, 0.03) if tag else Vector3(0.21, 0.004, 0.297)
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	if tag:
		mat.albedo_color = Color(0.72, 0.72, 0.7)
		mat.metallic = 0.8
		mat.roughness = 0.35
	else:
		mat.albedo_color = Color(0.9, 0.86, 0.74)
		mat.roughness = 0.9
	# A little light of its own, so it's seen lying in the dirt
	mat.emission_enabled = true
	mat.emission = mat.albedo_color * 0.25
	mesh.material_override = mat
	mesh.position.y = 0.002
	mesh.rotation.y = randf() * TAU if taken else 0.0
	add_child(mesh)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.4, 0.2, 0.4)
	cs.shape = shape
	cs.position.y = 0.08
	add_child(cs)
