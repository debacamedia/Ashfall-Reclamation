class_name ChapterCard
extends Control
## Increment 35: the moment a chapter ends. A title card in the middle of
## the screen for a few seconds ("Chapter 3 · Roots · Done"), with Sgt.
## Vance's note for the next chapter in red pen, then it fades; you can keep
## playing under it. The act gets one too, a little longer. Story only.
## Waits while the radio's talking. Built by the HUD.

signal card_shown(id: StringName)

const SHOW_TIME := 5.5
const ACT_TIME := 9.0
const AMBER := Color(0.91, 0.71, 0.29)
const GREEN := Color(0.56, 0.82, 0.54)
const PEN := Color(0.94, 0.7, 0.6)

var player: PlayerController:
	set(v):
		player = v
		_bind()
## What's been shown (read by tests): chapter ids, and &"act"
var shown: Array[StringName] = []

var _label: Label
var _title: Label
var _done: Label
var _pen: Label
var _next: Label
var _queue: Array[StringName] = []
var _left := 0.0
var _time := SHOW_TIME
var _bound: StoryProgress


func _init() -> void:
	name = "ChapterCard"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_bottom = -120
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	center.add_child(box)
	var typed: Font = load(FieldManualText.TYPE_FONT)
	var hand: Font = load(FieldManualText.HAND_FONT)
	_label = _make(18, AMBER)
	box.add_child(_label)
	_title = _make(76, Color(0.95, 0.92, 0.86))
	_title.name = "Title"
	_title.add_theme_font_override("font", typed)
	box.add_child(_title)
	_done = _make(20, GREEN)
	_done.text = "D O N E"
	box.add_child(_done)
	var rule := ColorRect.new()
	rule.color = Color(AMBER, 0.7)
	rule.custom_minimum_size = Vector2(260, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	_pen = _make(32, PEN)
	_pen.name = "Pen"
	_pen.add_theme_font_override("font", hand)
	box.add_child(_pen)
	_next = _make(17, Color(0.7, 0.67, 0.6))
	_next.name = "Next"
	box.add_child(_next)


func _make(size: int, colour: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _on_chapter_done(id: StringName) -> void:
	_queue.append(id)


func _on_act_done() -> void:
	_queue.append(&"act")


func _bind() -> void:
	var s := player.story if player != null and is_instance_valid(player) else null
	if s == _bound:
		return
	if _bound != null and is_instance_valid(_bound) and _bound.chapter_done.is_connected(_on_chapter_done):
		_bound.chapter_done.disconnect(_on_chapter_done)
		_bound.act_done.disconnect(_on_act_done)
	_bound = s
	if s != null:
		s.chapter_done.connect(_on_chapter_done)
		s.act_done.connect(_on_act_done)


func _process(delta: float) -> void:
	_bind()
	if _left > 0.0:
		_left -= delta
		modulate.a = clampf(minf(_left, _time - _left) * 2.0, 0.0, 1.0)
		if _left <= 0.0:
			visible = false
		return
	# The radio first, then the card
	if _queue.is_empty() or StoryReader.any_open(get_tree()):
		return
	var id: StringName = _queue.pop_front()
	if id == &"act":
		_label.text = "A C T   1"
		_title.text = "THE LAST ORDER"
		_pen.text = "If Unit 17 is still a unit, follow. — A.V."
		_next.text = "Act 2 · Report to Scorch · comes with a later update"
		_time = ACT_TIME
	else:
		var c := Orders.chapter(id)
		if c.is_empty():
			return
		var i := StoryBeats.chapter_index(id)
		_label.text = " ".join(String(c["label"]).to_upper().split(""))
		_title.text = String(c["title"]).to_upper()
		var nxt: Dictionary = Orders.CHAPTERS[i + 1] if i + 1 < Orders.CHAPTERS.size() else {}
		if nxt.is_empty():
			# The last chapter: the act's card says it
			return
		_pen.text = String(nxt.get("note", ""))
		_next.text = "Next · %s · %s" % [nxt["label"], nxt["title"]]
		_time = SHOW_TIME
	shown.append(id)
	card_shown.emit(id)
	_left = _time
	modulate.a = 0.0
	visible = true
