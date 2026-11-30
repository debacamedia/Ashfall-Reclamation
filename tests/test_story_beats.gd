extends "res://tests/test_case.gd"
## Increment 35: Act 1's story along the way. Thirteen pieces (Sgt.
## Vance's log pages, the mine's ledger, a dog tag and written orders that
## raiders carry, what Tomas, Maya and Old Jeb know, the view from Halden's
## water tower, Command on the radio) go into the Journal as you find them;
## pages open over the game, lines in a card at the bottom; a card as each
## chapter ends; the radio's own screen; games from before catch up.

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const HUD_SCENE := preload("res://scenes/ui/hud.tscn")


func _player() -> PlayerController:
	make_static_box(Vector3(60, 1, 60), Vector3(0, -0.5, 0), PhysicsLayers.TERRAIN)
	var p := PLAYER_SCENE.instantiate() as PlayerController
	p.controlled_locally = false
	p.head_bob_enabled = false
	p.position = Vector3(0, 0.05, 0)
	add_child(p)
	await wait_physics(3)
	return p


func _hud(p: PlayerController) -> HUD:
	var hud := HUD_SCENE.instantiate() as HUD
	hud.player = p
	add_child(hud)
	await wait_physics(2)
	await get_tree().process_frame
	return hud


func _tick() -> void:
	await get_tree().create_timer(StoryProgress.CHECK_EVERY + 0.15).timeout
	await get_tree().process_frame


## Puts down whatever page or card is up, and lets the E go.
func _put_down() -> void:
	for n in get_tree().get_nodes_in_group("story_reader"):
		n.call("close")
	await get_tree().create_timer(0.4).timeout


func _shot(p: PlayerController) -> DamageInfo:
	var info := DamageInfo.create(50.0, DamageInfo.Type.BALLISTIC)
	info.source = p
	return info


# ---------------------------------------------------------------- the script

func test_the_thirteen() -> void:
	check(StoryBeats.count() == 13, "thirteen pieces (%d)" % StoryBeats.count())
	var kinds := {}
	for e: Dictionary in StoryBeats.ENTRIES:
		kinds[e["kind"]] = int(kinds.get(e["kind"], 0)) + 1
		check(StoryBeats.chapter_index(e["chapter"]) >= 0, "%s: in a chapter" % e["title"])
		check(String(e["text"]).length() > 20, "%s: has its words" % e["title"])
	check(kinds == {&"note": 6, &"item": 2, &"moment": 1, &"line": 3, &"radio": 1}, "pages, things carried, lines, a view, the radio: %s" % [kinds])
	var radio := StoryBeats.text_for(StoryBeats.entry(&"radio"), "Gabe")
	check(radio.contains("Gabe, is that you?") and radio.contains("She is at Scorch") and radio.contains("Report to Scorch"), "Command says your name, and where Vance is")
	check(StoryBeats.entry(&"day212")["text"].contains("Keep it dry"), "Day 212 ends as the manual begins")
	for id: StringName in StoryBeats.ON_DESKS:
		check(StoryBeats.entry(id)["kind"] == &"note", "%s on a desk" % id)


# ---------------------------------------------------------------- finding

func test_a_page_opens_and_goes_in_the_journal() -> void:
	var p := await _player()
	var hud := await _hud(p)
	var added := []
	p.story.journal_added.connect(func(id: StringName) -> void: added.append(id))
	p.story.find(&"day1", true)
	await get_tree().process_frame
	await get_tree().process_frame
	var r := hud.story_reader
	check(r.visible and r.showing == &"day1", "the page opens over the game")
	check((r.find_child("Heading", true, false) as Label).text == "Day 1", "Day 1")
	check((r.find_child("Text", true, false) as Label).text.begins_with("0540. Sky went brown"), "Vance's words")
	check(p.story.journal == [&"day1"] and added == [&"day1"], "into the Journal")
	await get_tree().process_frame
	check(hud.achievement_toast.shown_journal == [&"day1"], "a Journal toast, top right")
	check(not p.player_input.ui_open, "the game carries on underneath")
	p.story.find(&"day1", true)
	check(p.story.journal.size() == 1 and added.size() == 1, "found once")
	# Walking away puts it down
	p.global_position += Vector3(StoryReader.WALK_AWAY + 0.5, 0, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not r.visible, "walk away and it's put down")
	check(StoryReader.just_closed(get_tree()), "(so the same E doesn't pick it up again)")
	# A line is a card at the bottom
	p.story.find(&"maya", true)
	await get_tree().process_frame
	check(r.visible and (r.find_child("Card", true, false) as Control).visible and not (r.find_child("Paper", true, false) as Control).visible, "a line is a card at the bottom")
	r.close()


func test_raiders_carry_pieces() -> void:
	var p := await _player()
	var r := Node3D.new()
	add_child(r)
	r.global_position = Vector3(4, 0, 4)
	StoryProgress.on_raider_killed(r, _shot(p))
	check(p.story.dropped.has(&"dog_tag"), "the first raider you kill drops Okafor's dog tag")
	var tag: StoryNote = null
	for n in find_children("Dropped_*", "StoryNote", true, false):
		tag = n
	check(tag != null and tag.global_position.distance_to(Vector3(4, 0, 4)) < 0.6, "where they fell")
	check(tag != null and tag.get_prompt(p) == "Pick up Okafor's dog tag", tag.get_prompt(p) if tag != null else "?")
	var r2 := Node3D.new()
	add_child(r2)
	StoryProgress.on_raider_killed(r2, _shot(p))
	check(find_children("Dropped_*", "StoryNote", true, false).size() == 1, "only one")
	tag._perform(p)
	await get_tree().process_frame
	check(p.story.has_entry(&"dog_tag") and p.story.dropped.is_empty() and not is_instance_valid(tag), "picked up, into the Journal")
	# The written orders: on a raid leader, whoever kills them
	var leader := (load(Settlement.RAIDER_SCENE) as PackedScene).instantiate() as Raider
	add_child(leader)
	await wait_physics(2)
	leader.set_meta("story_drop", "orders")
	StoryProgress._armband(leader)
	check(leader.find_child("Armband", true, false) != null, "the leader's white armband")
	StoryProgress.on_raider_killed(leader, DamageInfo.create(10.0, DamageInfo.Type.BALLISTIC))
	check(p.story.dropped.has(&"orders"), "killed by anyone: the orders fall where they did")


func test_raids_carry_the_orders() -> void:
	var zone := await load_zone()
	var p := zone.get_node("Player") as PlayerController
	var farm := zone.get_node("AshCreekFarms/Settlement") as Settlement
	var said := []
	p.story.message.connect(func(t: String) -> void: said.append(t))
	var raider := (load(Settlement.RAIDER_SCENE) as PackedScene).instantiate() as Raider
	zone.add_child(raider)
	await wait_physics(2)
	StoryProgress.on_raid_started(farm, [raider])
	check(raider.get_meta("story_drop", "") == "orders" and raider.find_child("Armband", true, false) != null, "Ash Creek's raid has a leader carrying them, in a white armband")
	# The leader got away: the guards found them
	p.story.raid_over(&"ash_creek", {"killed": 2, "wounded": [], "stolen": {}})
	check(p.story.has_entry(&"orders") and said.any(func(t: String) -> bool: return t.contains("written orders")), "the guards bring them in")
	# Other places' raids don't
	var mine := zone.get_node("BlackRidgeMine/Settlement") as Settlement
	var r2 := (load(Settlement.RAIDER_SCENE) as PackedScene).instantiate() as Raider
	zone.add_child(r2)
	await wait_physics(1)
	StoryProgress.on_raid_started(mine, [r2])
	check(not r2.has_meta("story_drop"), "only Ash Creek's")
	raider.queue_free()
	r2.queue_free()


func test_in_the_zone() -> void:
	var zone := await load_zone()
	var p := zone.get_node("Player") as PlayerController
	p.story.begin(StoryProgress.Mode.STORY)
	await _tick()
	# Pages on desks
	var day1 := zone.get_node_or_null("Outpost17/StoryNote_day1") as StoryNote
	var day40 := zone.get_node_or_null("Outpost17/StoryNote_day40") as StoryNote
	var day230 := zone.get_node_or_null("NorthwatchOutpost/StoryNote_day230") as StoryNote
	check(day1 != null and day40 != null and day230 != null, "Vance's pages on their desks")
	if day1 != null:
		# (the desk's own mesh is merged into the post's at load)
		var desk := (zone.get_node("Outpost17") as Node3D).to_global(Vector3(-15.4, 0.39, -18.35))
		check(day1.global_position.distance_to(desk) < 1.0 and day1.global_position.y > 0.7, "Day 1 on her desk")
		check(day1.get_prompt(p) == "Read Vance's log: Day 1", day1.get_prompt(p))
		day1._perform(p)
		check(p.story.has_entry(&"day1") and day1.is_inside_tree(), "read; it stays on the desk")
		check(day1.get_prompt(p) == "Read Vance's log: Day 1 again", "to read again")
	# The footlocker, with the manual
	var locker := zone.get_node("Outpost17/SalvageContainers/VanceFootlocker") as SalvageContainer
	p.container_opened.emit(locker)
	check(p.story.has_entry(&"day212"), "Day 212 in the footlocker")
	# Tomas: his piece first, then he's as before
	var tomas: Settler = null
	var maya: Settler = null
	for n in get_tree().get_nodes_in_group("settlers"):
		if (n as Settler).settler_name == "Tomas":
			tomas = n
		if (n as Settler).settler_name == "Maya":
			maya = n
	check(tomas.sex == 0 and maya.sex == 1, "Tomas is a man, Maya a woman (their bodies follow)")
	await _put_down()
	p.talk_to(tomas)
	check(p.story.has_entry(&"tomas") and p.story.has_entry(&"day215"), "Tomas says what he knows, and hands over Day 215")
	check(tomas.settlement == null, "and doesn't come along yet")
	check(p.story.is_done(&"tomas") or p.story.stats.get("met_tomas", false), "met him")
	# Maya waits until the story's past Halden's
	await _put_down()
	p.talk_to(maya)
	check(not p.story.has_entry(&"maya"), "Maya says nothing of Vance yet (the Prologue)")
	for o in Orders.chapter(&"prologue")["orders"] + Orders.chapter(&"first_light")["orders"] + Orders.chapter(&"crossing_over")["orders"]:
		p.story.done[o["id"]] = true
	await _put_down()
	p.talk_to(maya)
	check(p.story.has_entry(&"maya"), "after Chapter 2 she does")
	# The mine's safe
	var safe := zone.get_node("BlackRidgeMine/SalvageContainers/MineSafe") as SalvageContainer
	p.container_opened.emit(safe)
	check(p.story.has_entry(&"ledger"), "the ledger in the mine's safe")
	# Up Halden's water tower
	var tower := zone.get_node("HaldensCrossing/WaterTower") as Node3D
	p.global_position = tower.global_position + Vector3(0, 9.2, 0)
	await _tick()
	check(p.story.has_entry(&"tower"), "the view from the tower")


func test_the_radio_screen() -> void:
	var p := await _player()
	var hud := await _hud(p)
	p.set_player_name("Gabe")
	var done := [false]
	hud.radio_screen.finished.connect(func() -> void: done[0] = true)
	p.story.answered_radio()
	await get_tree().process_frame
	check(hud.radio_screen.visible and not hud.radio_screen.done_typing(), "its own screen, typing")
	check(p.story.has_entry(&"radio"), "into the Journal")
	await get_tree().create_timer(9.0).timeout
	check(hud.radio_screen.done_typing(), "line by line")
	var text := ""
	for l in hud.radio_screen.find_children("Line*", "Label", true, false):
		text += (l as Label).text + "\n"
	check(text.contains("Gabe, is that you?") and text.contains("She is at Scorch"), "Command, and Vance: %s" % text)
	hud.radio_screen.close()
	check(done[0] and not hud.radio_screen.visible, "E steps back")


func test_chapter_cards() -> void:
	var p := await _player()
	var hud := await _hud(p)
	var card := hud.chapter_card
	# The radio's talking: the card waits
	hud.radio_screen.show_radio("[ static ]\nTesting")
	p.story.chapter_done.emit(&"prologue")
	await get_tree().process_frame
	check(card.shown.is_empty(), "the card waits while the radio talks")
	hud.radio_screen.close()
	await get_tree().process_frame
	await get_tree().process_frame
	check(card.shown == [&"prologue"] and card.visible, "then it shows")
	check((card.find_child("Title", true, false) as Label).text == "HOLD AND WAIT", "the chapter")
	check((card.find_child("Pen", true, false) as Label).text == Orders.chapter(&"first_light")["note"], "Vance's note for the next one")
	check((card.find_child("Next", true, false) as Label).text == "Next · Chapter 1 · First Light", "and what's next")
	check(hud.order_tracker.modulate.a == 0.0, "the tracker steps aside")
	await get_tree().create_timer(ChapterCard.SHOW_TIME + 0.3).timeout
	for i in 30:
		if not card.visible:
			break
		await get_tree().process_frame
	check(not card.visible, "five seconds, then it fades")
	# The last chapter's card is the act's
	p.story.chapter_done.emit(&"northwatch")
	p.story.act_done.emit()
	for i in 10:
		await get_tree().process_frame
	check(card.shown == [&"prologue", &"act"] and (card.find_child("Title", true, false) as Label).text == "THE LAST ORDER", "Act 1: The Last Order (%s)" % [card.shown])


# ---------------------------------------------------------------- the Journal page

func test_the_journal_page() -> void:
	var p := await _player()
	p.story.find(&"day1", false)
	p.story.find(&"tomas", false)
	var t := FieldManualScreen.journal_text(p.story, &"", "Gabe")
	check(t.contains("[url=journal:day1]Vance's log: Day 1[/url]") and t.contains("[url=journal:tomas]Tomas[/url]"), "what you've found, to read again")
	check(t.count("? ? ?") == 11, "the rest as ? ? ? (%d)" % t.count("? ? ?"))
	check(t.contains("PROLOGUE · HOLD AND WAIT") and t.contains("CHAPTER 5 · NORTHWATCH STANDS"), "by chapter")
	var one := FieldManualScreen.journal_text(p.story, &"day1", "Gabe")
	check(one.contains("0540. Sky went brown") and one.contains("On Sgt. Vance's desk") and one.contains("All entries"), "one entry")
	var hud := await _hud(p)
	hud.field_manual_screen.open(FieldManualScreen.JOURNAL)
	await get_tree().process_frame
	check(hud.field_manual_screen.chapter_id == FieldManualScreen.JOURNAL, "N opens it")
	hud.field_manual_screen._on_link("journal:day1")
	check(hud.field_manual_screen.journal_entry == &"day1", "click to read")
	hud.field_manual_screen.close()


# ---------------------------------------------------------------- saves

func test_saved_and_loaded() -> void:
	var p := await _player()
	p.story.find(&"day1", false)
	p.story.find(&"day40", false)
	p.story.drop(&"dog_tag", Vector3(3, 0, 1))
	var data: Variant = JSON.parse_string(JSON.stringify(p.save_state()))
	var p2 := await _player()
	p2.load_state(data)
	check(p2.story.journal == [&"day1", &"day40"], "the Journal, in order")
	check(p2.story.dropped.has(&"dog_tag"), "the dog tag still on the ground")
	check(not p2.story._journal_catch_up, "not taken for a game from before")
	await _tick()
	var tags := find_children("Dropped_dog_tag", "StoryNote", true, false)
	check(tags.size() == 1, "laid back where it fell (%d)" % tags.size())


func test_games_from_before_catch_up() -> void:
	var zone := await load_zone()
	var p := zone.get_node("Player") as PlayerController
	var farm := zone.get_node("AshCreekFarms/Settlement") as Settlement
	farm.is_claimed = true
	farm.pump_level = 1
	var added := []
	p.story.journal_added.connect(func(id: StringName) -> void: added.append(id))
	var said := []
	p.story.message.connect(func(t: String) -> void: said.append(t))
	# A game from 34: orders done to Chapter 3, no Journal
	var done := []
	for c: Dictionary in Orders.CHAPTERS.slice(0, 3):
		for o: Dictionary in c["orders"]:
			done.append(String(o["id"]))
	p.load_state({"story": {"mode": "story", "done": done, "stats": {"kills": 4}}})
	await _tick()
	await _tick()
	for id: StringName in [&"day1", &"day40", &"day212", &"dog_tag", &"tower", &"tomas", &"day215"]:
		check(p.story.has_entry(id), "%s already in the Journal" % id)
	check(not p.story.has_entry(&"orders") and not p.story.has_entry(&"jeb"), "nothing from chapters still to come")
	check(added.is_empty(), "quietly (no toasts): %s" % [added])
	check(said.any(func(t: String) -> bool: return t.begins_with("Your Journal: 7 entries")), "one notice: %s" % [said])
	farm.is_claimed = false
	farm.pump_level = 0
