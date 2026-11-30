class_name StoryReader
extends Control
## Increment 35: a piece of the story as you find it. A note (one of Sgt.
## Vance's log pages, the mine's ledger, something a raider carried) opens
## as a page over the game; a survivor's line, or what you see from
## Halden's water tower, is a card at the bottom of the screen. The game
## carries on underneath. E or Esc puts it down; so does walking away.
## Built by the HUD.

const PAPER := Color(0.91, 0.87, 0.76)
const INK := Color(0.2, 0.16, 0.1)
const PEN := Color(0.55, 0.16, 0.1)
const AMBER := Color(0.91, 0.71, 0.29)
## Walk this far and it's put down.
const WALK_AWAY := 3.5
## A card at the bottom fades after this long.
const LINE_TIME := 16.0

var player: PlayerController:
	set(v):
		player = v
		_bind()
## The entry showing (&"" = none)
var showing: StringName = &""

var _paper: PanelContainer
var _p_header: Label
var _p_heading: Label
var _p_text: Label
var _p_sign: Label
var _card: PanelContainer
var _c_who: Label
var _c_text: Label
var _c_more: Label
var _under: Label
var _opened_at := Vector3.ZERO
var _left := 0.0
var _closed_ms := -100000
var _bound: StoryProgress


func _init() -> void:
	name = "StoryReader"
	add_to_group("story_reader")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var hand: Font = load(FieldManualText.HAND_FONT)
	var typed: Font = load(FieldManualText.TYPE_FONT)
	# A page over the game
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_paper = PanelContainer.new()
	_paper.name = "Paper"
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.custom_minimum_size = Vector2(560, 0)
	_paper.rotation_degrees = -0.6
	var ps := StyleBoxFlat.new()
	ps.bg_color = PAPER
	ps.border_color = Color(0.66, 0.6, 0.46)
	ps.set_border_width_all(1)
	ps.set_corner_radius_all(2)
	ps.content_margin_left = 34
	ps.content_margin_right = 34
	ps.content_margin_top = 26
	ps.content_margin_bottom = 24
	ps.shadow_color = Color(0, 0, 0, 0.55)
	ps.shadow_size = 18
	_paper.add_theme_stylebox_override("panel", ps)
	center.add_child(_paper)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	_paper.add_child(pv)
	_p_header = _label(13, Color(INK, 0.7))
	_p_header.uppercase = true
	pv.add_child(_p_header)
	_p_heading = _label(34, INK)
	_p_heading.name = "Heading"
	_p_heading.add_theme_font_override("font", typed)
	pv.add_child(_p_heading)
	_p_text = _label(17, INK)
	_p_text.name = "Text"
	_p_text.add_theme_font_override("font", typed)
	_p_text.add_theme_constant_override("line_spacing", 6)
	_p_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_p_text.custom_minimum_size.x = 490
	pv.add_child(_p_text)
	_p_sign = _label(26, PEN)
	_p_sign.add_theme_font_override("font", hand)
	_p_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pv.add_child(_p_sign)
	# A card at the bottom
	_card = PanelContainer.new()
	_card.name = "Card"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.anchor_top = 1.0
	_card.anchor_bottom = 1.0
	_card.offset_left = -400
	_card.offset_right = 400
	_card.offset_bottom = -150
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.07, 0.066, 0.058, 0.94)
	cs.border_color = AMBER
	cs.border_width_top = 3
	cs.content_margin_left = 22
	cs.content_margin_right = 22
	cs.content_margin_top = 14
	cs.content_margin_bottom = 16
	_card.add_theme_stylebox_override("panel", cs)
	add_child(_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	_card.add_child(cv)
	_c_who = _label(13, AMBER)
	_c_who.uppercase = true
	cv.add_child(_c_who)
	_c_text = _label(20, Color(0.93, 0.9, 0.84))
	_c_text.name = "Line"
	_c_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_c_text.custom_minimum_size.x = 756
	cv.add_child(_c_text)
	_c_more = _label(15, Color(0.62, 0.59, 0.54))
	_c_more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_c_more.custom_minimum_size.x = 756
	cv.add_child(_c_more)
	# How to put it down
	_under = _label(15, Color(0.9, 0.88, 0.82))
	_under.anchor_left = 0.5
	_under.anchor_right = 0.5
	_under.anchor_top = 1.0
	_under.anchor_bottom = 1.0
	_under.offset_left = -300
	_under.offset_right = 300
	_under.offset_top = -120
	_under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_under.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_under.add_theme_constant_override("outline_size", 4)
	add_child(_under)


func _label(size: int, colour: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Was something put down just now (so the same E doesn't pick it up again)?
static func just_closed(tree: SceneTree) -> bool:
	for n in tree.get_nodes_in_group("story_reader"):
		var r := n as StoryReader
		if r != null and (r.visible or Time.get_ticks_msec() - r._closed_ms < 350):
			return true
	return false


## Is a page open (Esc puts it down rather than pausing)?
static func any_open(tree: SceneTree) -> bool:
	for n in tree.get_nodes_in_group("story_reader"):
		if (n as Control).visible:
			return true
	return false


func show_entry(id: StringName) -> void:
	var e := StoryBeats.entry(id)
	if e.is_empty() or e["kind"] == &"radio":
		return
	showing = id
	var who := player.call_name() if player != null else "Survivor"
	var paper: bool = e["kind"] == &"note" or e["kind"] == &"item"
	_paper.visible = paper
	_card.visible = not paper
	if paper:
		_p_header.text = String(e.get("header", ""))
		_p_heading.text = String(e.get("heading", e["title"]))
		_p_text.text = StoryBeats.text_for(e, who)
		_p_sign.text = String(e.get("sign", e.get("after", "")))
		_p_sign.add_theme_font_size_override("font_size", 26 if e.has("sign") else 21)
		_under.text = "E or Esc to put it down  ·  kept in your Journal (N)"
		_left = 0.0
	else:
		_c_who.text = String(e.get("who", e["title"]))
		_c_text.text = StoryBeats.text_for(e, who)
		_c_more.text = String(e.get("more", ""))
		_c_more.visible = _c_more.text != ""
		_under.text = "E to carry on  ·  kept in your Journal (N)"
		_left = LINE_TIME
	_opened_at = player.global_position if player != null else Vector3.ZERO
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	showing = &""
	_closed_ms = Time.get_ticks_msec()


## Listens to the player's story (each time it changes).
func _bind() -> void:
	var s := player.story if player != null and is_instance_valid(player) else null
	if s == _bound:
		return
	if _bound != null and is_instance_valid(_bound) and _bound.show_entry.is_connected(show_entry):
		_bound.show_entry.disconnect(show_entry)
	_bound = s
	if s != null:
		s.show_entry.connect(show_entry)


func _process(delta: float) -> void:
	_bind()
	if not visible:
		return
	if player == null or player.is_dead() or player.global_position.distance_to(_opened_at) > WALK_AWAY:
		close()
		return
	if _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			close()


func _input(event: InputEvent) -> void:
	if not visible or player == null or not player.controlled_locally:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
