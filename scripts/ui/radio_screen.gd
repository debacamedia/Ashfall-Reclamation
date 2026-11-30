class_name RadioScreen
extends Control
## Increment 35: Command answers on Northwatch's radio. Its message comes
## through line by line, typed out with static between, on a dark green
## screen; then the line goes dead. E or Esc steps back (so does walking
## away). Built by the HUD.

signal finished

const GREEN := Color(0.66, 0.85, 0.56)
const DIM := Color(0.34, 0.41, 0.29)
const WHITE := Color(0.93, 0.9, 0.84)
## Characters a second, and the pause between lines.
const TYPE_SPEED := 38.0
const LINE_GAP := 0.9
const WALK_AWAY := 4.0

var player: PlayerController:
	set(v):
		player = v
		_bind()

var _lines: Array[String] = []
var _labels: Array[Label] = []
var _box: VBoxContainer
var _under: Label
var _line := 0
var _chars := 0.0
var _wait := 0.0
var _opened_at := Vector3.ZERO
var _bound: StoryProgress


func _init() -> void:
	name = "RadioScreen"
	add_to_group("story_reader")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 260)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.063, 0.047, 0.97)
	st.border_color = Color(0.24, 0.29, 0.21)
	st.set_border_width_all(2)
	st.set_content_margin_all(24)
	st.shadow_color = Color(0.45, 0.8, 0.4, 0.08)
	st.shadow_size = 24
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	panel.add_child(_box)
	var head := HBoxContainer.new()
	var a := _label("NORTHWATCH · COMMAND POST", 13, DIM)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(a)
	head.add_child(_label("CH. 17 · RECEIVING", 13, DIM))
	_box.add_child(head)
	_under = _label("E to step back", 15, WHITE)
	_under.anchor_left = 0.5
	_under.anchor_right = 0.5
	_under.anchor_top = 1.0
	_under.anchor_bottom = 1.0
	_under.offset_left = -300
	_under.offset_right = 300
	_under.offset_top = -120
	_under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_under)


func _label(text: String, size: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Every line shown in full yet?
func done_typing() -> bool:
	return _line >= _lines.size()


func show_radio(text: String) -> void:
	for l in _labels:
		l.queue_free()
	_labels.clear()
	_lines.clear()
	for t in text.split("\n"):
		_lines.append(t)
		var mono := SystemFont.new()
		mono.font_names = PackedStringArray(["DejaVu Sans Mono", "Menlo", "Consolas", "monospace"])
		var static_line := t.begins_with("[")
		var l := _label("", 19, DIM if static_line else GREEN)
		l.name = "Line%d" % _labels.size()
		l.add_theme_font_override("font", mono)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 668
		_box.add_child(l)
		_labels.append(l)
	_line = 0
	_chars = 0.0
	_wait = 0.6
	_under.text = "E to step back"
	_opened_at = player.global_position if player != null else Vector3.ZERO
	visible = true


func close() -> void:
	if not visible:
		return
	# Whatever was still coming through comes through
	for i in _lines.size():
		_labels[i].text = _lines[i]
	_line = _lines.size()
	visible = false
	finished.emit()


func _bind() -> void:
	var s := player.story if player != null and is_instance_valid(player) else null
	if s == _bound:
		return
	if _bound != null and is_instance_valid(_bound) and _bound.radio_answered.is_connected(show_radio):
		_bound.radio_answered.disconnect(show_radio)
	_bound = s
	if s != null:
		s.radio_answered.connect(show_radio)


func _process(delta: float) -> void:
	_bind()
	if not visible:
		return
	if player == null or player.is_dead() or player.global_position.distance_to(_opened_at) > WALK_AWAY:
		close()
		return
	if _line >= _lines.size():
		return
	if _wait > 0.0:
		_wait -= delta
		return
	_chars += delta * TYPE_SPEED
	var t := _lines[_line]
	_labels[_line].text = t.substr(0, int(_chars))
	if _chars >= t.length():
		_line += 1
		_chars = 0.0
		_wait = LINE_GAP
		if _line >= _lines.size():
			_under.text = "The line goes dead  ·  E to step back"


func _input(event: InputEvent) -> void:
	if not visible or player == null or not player.controlled_locally:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
