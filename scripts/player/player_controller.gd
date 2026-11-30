class_name PlayerController
extends CharacterBody3D
## First-person character: mouse look, walk, sprint, crouch, jump, an equipped
## HitscanWeapon (fire, reload, recoil), health, fall damage, death, an
## inventory (ammo comes from it), using items such as medkits, aiming down
## sights and climbing ladders.
##
## Movement is driven only by InputFrames passed to simulate(). The local
## player gathers its own frames from PlayerInput; remote players (co-op,
## later) and automated tests call simulate() directly with
## controlled_locally = false.
##
## Death and respawn: when health reaches zero the player enters the DEAD
## state (no movement, no weapon). Pressing jump while dead emits
## respawn_requested; the level's GameMode decides whether it is allowed yet
## and calls respawn_at(). Keeping that decision in GameMode means the host
## can enforce it in co-op.
##
## Scene: res://scenes/player/player.tscn

signal jumped
signal landed(impact_speed: float)            ## Vertical speed at touchdown (m/s).
signal stance_changed(is_crouching: bool)
signal movement_state_changed(state: MovementState)
signal died(info: DamageInfo)
signal respawn_requested
signal respawned
## Using an item (e.g. a medkit) takes time; these report its progress.
signal item_use_started(item: ItemDefinition, duration: float)
signal item_use_finished(item: ItemDefinition)
signal item_use_cancelled(item: ItemDefinition)
signal item_use_refused(reason: String)
signal item_dropped(item: ItemDefinition, quantity: int)
signal aim_changed(aiming: bool)
signal ladder_grabbed(ladder: Ladder)
signal ladder_released
## Emitted every `ladder_step_distance` metres climbed (for sound).
signal ladder_step
## A salvage container was opened / closed (the HUD shows the transfer screen).
signal container_opened(container: SalvageContainer)
signal container_closed(container: SalvageContainer)
## A take/store was refused ("Too heavy", "Inventory full", "Container full").
signal transfer_refused(reason: String)
## A new gun joined the loadout (HUD notice, sound).
signal weapon_picked_up(weapon: WeaponDefinition)
## A gun went into your backpack as a spare (Increment 16.7).
signal gun_stowed(weapon: WeaponDefinition)
## A spare gun came out of your backpack into its slot.
signal gun_equipped(weapon: WeaponDefinition)
## A spare-gun request was refused, and why.
signal gun_refused(reason: String)
## You put on a backpack (null = back to the satchel), Increment 16.8.
signal pack_changed(pack: ItemDefinition)
## A backpack request was refused, and why.
signal pack_refused(reason: String)
## Clothing and armour (Increment 22): put on / taken off / repaired, or
## refused and why.
signal armour_changed
signal armour_refused(reason: String)
signal armour_repaired(cost: Dictionary)
signal armour_worn_out(item: ItemDefinition)
## Crafting: one unit started / finished; the queue was cancelled or refused.
signal crafting_started(recipe: RecipeDefinition, duration: float)
signal crafting_finished(recipe: RecipeDefinition)
signal crafting_cancelled(recipe: RecipeDefinition)
signal craft_refused(reason: String)
## A bench was opened / closed (the HUD shows the crafting screen).
signal station_opened(station: CraftingStation)
signal station_closed(station: CraftingStation)
## Fitting or removing an attachment was refused.
signal attachment_refused(reason: String)
## Construction (Increment 13)
signal structure_placed(structure: Structure)
signal structure_repaired(structure: Structure)
signal structure_dismantled(definition: StructureDefinition)
signal structure_moved(structure: Structure)
signal build_refused(reason: String)
## Map (Increment 17): a new place you've been, pins dropped or removed,
## and why a pin couldn't be dropped.
signal place_discovered(place_name: String)
## Trucks (Increment 18): got in, got out, couldn't, refuelled.
signal vehicle_entered(truck: Truck)
signal vehicle_exited(truck: Truck)
signal vehicle_refused(reason: String)
signal vehicle_refuelled(truck: Truck, litres: float)
## Settlements (Increment 19): talked to someone who lives at one (the HUD
## opens the settlement screen at them), or opened a settlement's board.
signal settler_talked(settler: Settler)
signal settlement_board_opened(settlement: Settlement)
signal map_pins_changed
signal pin_refused(reason: String)

enum MovementState { IDLE, WALKING, SPRINTING, CROUCHING, AIRBORNE, DEAD, CLIMBING, DRIVING }

@export_group("Speeds (m/s)")
@export var walk_speed := 4.5
@export var sprint_speed := 7.5
## How much wider the view gets at full sprint (degrees), like Minecraft.
@export var sprint_fov_kick := 6.0
## Seconds spent sprinting, ever: the hook for hunger later (Increment 16.8).
var sprint_seconds := 0.0
## Hunger (Increment 21): made in _ready as the child "Hunger".
var hunger: PlayerHunger
## Clothing and armour you wear (Increment 22).
var armour := ArmourSet.new()
## Wear left on pieces you've taken off, by item id, so putting one back on
## brings its wear back with it (a piece in the grid is just an item).
var armour_wear_kept := {}
var _sprint_amount := 0.0
@export var crouch_speed := 2.2
@export var jump_velocity := 4.8

@export_group("Acceleration")
@export var ground_acceleration := 12.0
@export var ground_deceleration := 14.0
@export var air_acceleration := 2.0

@export_group("Stance (m)")
@export var stand_height := 1.8
@export var crouch_height := 1.1
## Distance from the top of the capsule down to the eyes.
@export var eye_offset := 0.12
@export var stance_transition_speed := 10.0

@export_group("Look")
@export_range(10.0, 89.0) var max_pitch_degrees := 89.0

@export_group("Head bob")
@export var head_bob_enabled := true
@export var head_bob_amplitude := 0.035
## Metres travelled per full left-right step cycle.
@export var head_bob_stride := 1.5

@export_group("Weapon handling")
## Spread multipliers by movement state (1.0 = the weapon's own spread).
@export var spread_idle := 1.0
@export var spread_walking := 1.8
@export var spread_crouching := 0.6
@export var spread_airborne := 3.0

@export_group("Fall damage (m/s)")
## Landing slower than this does no damage (≈ a 3.3 m drop).
@export var safe_fall_speed := 8.0
## Landing at this speed or faster is lethal (≈ a 16.5 m drop).
@export var lethal_fall_speed := 18.0

@export_group("Using items")
## Movement speed multiplier while using an item (bandaging, etc.).
@export var use_move_multiplier := 0.5

@export_group("Ladders")
@export var climb_speed := 2.6
## Can't grab a ladder again for this long after letting go (s).
@export var ladder_regrab_delay := 0.4
@export var ladder_step_distance := 0.45
## Looking further down than this while facing the ladder makes W climb down.
@export var ladder_look_down_degrees := 40.0
## Push away from the ladder when jumping off (m/s).
@export var ladder_jump_off_speed := 3.0

@export_group("Control")
## True for the player at this keyboard. False for remote players and tests,
## which drive the character by calling simulate().
@export var controlled_locally := true
## Falling below this height kills the player (out of the world).
@export var kill_plane_y := -30.0
## The last place you stood on solid ground (30.1): where your gear goes if
## you die out of the world.
var last_safe_position := Vector3.INF

var movement_state: MovementState = MovementState.IDLE
var is_crouching := false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _current_height := 0.0
var _bob_distance := 0.0
var _death_tween: Tween
var _using_item: ItemDefinition = null
## The item in use came from your hands (fire to use): holding fire doesn't
## cancel it (Increment 32).
var _use_from_hand := false
var _fire_was := false
var _use_left := 0.0

## The ladder being climbed, or null.
var ladder: Ladder = null
## 0..1, how far the sights are raised (simulated, so the host agrees).
var aim_amount := 0.0
var is_aiming := false
var _base_fov := 75.0
var _ladder_cooldown := 0.0
var _climb_distance := 0.0
## The salvage container whose contents are open, or null.
var current_container: SalvageContainer = null
## The crafting bench in use, or null (hand crafting).
var current_station: CraftingStation = null
## In build mode (B): weapon lowered, no firing. Set by BuildMode.
var building := false
var _craft_recipe: RecipeDefinition = null
var _craft_left := 0.0
var _craft_count := 0

@onready var collision_shape: CollisionShape3D = %CollisionShape
@onready var head: Node3D = %Head
@onready var camera: Camera3D = %Camera
@onready var head_clearance: ShapeCast3D = %HeadClearance
@onready var player_input: PlayerInput = %PlayerInput
@onready var health: HealthComponent = %HealthComponent
## The gun in hand, if any. Set by WeaponSlots when you switch.
var weapon: HitscanWeapon
## What's in your hands (%WeaponSlots), from the quick bar: keys 1-8 / the wheel.
@onready var weapon_slots: WeaponSlots = get_node_or_null("%WeaponSlots")
## The quick bar (Increment 32): eight slots you fill yourself. A child of
## the Inventory node (so it's never mistaken for the backpack).
var quick_bar: QuickBar
## The Field Manual (Increment 33): chapters open, tips shown, the book.
var field_manual: FieldManualProgress
## Your story: Story or Free Play, orders, achievements (Increment 34).
var story: StoryProgress
## What you want to be called (Increment 33.1), written in the Field Manual.
## "" until you write it: call_name() is "Survivor" till then.
var player_name := ""
signal name_changed(new_name: String)
## Asks the HUD to open the Field Manual (you took it in hand, or fired
## with it held).
signal manual_requested
@onready var interactor: PlayerInteractor = get_node_or_null("%Interactor")
@onready var inventory: PlayerInventory = get_node_or_null("%Inventory")


func _ready() -> void:
	add_to_group("players")
	add_to_group("persist")
	hunger = get_node_or_null("Hunger") as PlayerHunger
	if hunger == null:
		hunger = PlayerHunger.new()
		hunger.name = "Hunger"
		add_child(hunger)
	health.damage_modifier = _armour_absorb
	armour.changed.connect(func() -> void: armour_changed.emit())
	_current_height = stand_height
	_apply_height(stand_height)
	_base_fov = camera.fov
	health.died.connect(_on_health_died)
	landed.connect(_on_landed)
	if inventory != null:
		quick_bar = QuickBar.new()
		quick_bar.name = "QuickBar"
		quick_bar.owner_inventory = inventory
		inventory.add_child(quick_bar)
		inventory.bar = quick_bar
	if weapon_slots != null:
		weapon_slots.bar = quick_bar
		weapon_slots.setup(self, camera.get_node("WeaponMount"))
		weapon_slots.switched.connect(func(slot: int) -> void:
			if _is_manual(weapon_slots.get_item(slot)):
				manual_requested.emit())
	else:
		# Older scenes: a single %Weapon under the camera
		weapon = get_node_or_null("%Weapon")
		if weapon != null:
			weapon.aim_camera = camera
			if inventory != null:
				weapon.set_ammo_source(inventory)
	field_manual = FieldManualProgress.new()
	field_manual.player = self
	add_child(field_manual)
	field_manual.give_book()  # a new game: on slot 8 (a loaded game decides for itself)
	# Orders and achievements (34)
	story = StoryProgress.new()
	story.name = "Story"
	story.player = self
	add_child(story)
	if controlled_locally:
		camera.make_current()
	else:
		player_input.process_mode = Node.PROCESS_MODE_DISABLED
		camera.current = false


func _physics_process(delta: float) -> void:
	if controlled_locally:
		simulate(player_input.gather(), delta)
	if not is_dead():
		hunger.tick(delta, movement_state == MovementState.SPRINTING, health)
	_update_map(delta)
	if global_position.y < kill_plane_y and not is_dead():
		var info := DamageInfo.create(health.max_health * 10.0, DamageInfo.Type.ENVIRONMENT)
		health.apply_damage(info)


func _ladder_free() -> bool:
	return ladder == null


func is_dead() -> bool:
	return health.is_dead()


## Do you carry a gun (on your quick bar or in your backpack), not just a
## blade? (33.2: what it takes to claim Outpost 17.)
func has_gun() -> bool:
	for inv: InventoryComponent in [quick_bar, inventory]:
		if inv == null:
			continue
		for i in inv.slot_count:
			var it := inv.get_slot_item(i)
			if it != null and it.weapon != null and not it.weapon.melee:
				return true
	return false


## Advances the character by one physics tick. The same frames always give
## the same result, so the host can re-run a guest's movement.
func simulate(frame: InputFrame, delta: float) -> void:
	if is_dead():
		if interactor != null:
			interactor.tick(delta, false, null)
		_simulate_dead(frame, delta)
		return
	if vehicle != null:
		_simulate_driving(frame, delta)
		return

	# Mouse look is slowed while zoomed so aiming feels the same
	_apply_look(frame.look * lerpf(1.0, 1.0 / _ads_zoom(), aim_amount))
	_update_stance(frame.crouch and ladder == null, delta)
	_update_item_use(frame, delta)
	_update_crafting(delta)
	_update_aim(frame, delta)

	_ladder_cooldown = maxf(_ladder_cooldown - delta, 0.0)
	if ladder == null:
		_try_grab_ladder(frame)
	if ladder != null:
		_simulate_ladder(frame, delta)
	else:
		_simulate_walking(frame, delta)
		if is_dead():
			return  # killed by the landing

	_update_movement_state()
	_update_pack_rattle(delta)
	_update_head_bob(delta)

	_update_weapon_selection(frame, delta)
	if weapon != null:
		# Aim from the head (not the bobbing camera). Can't shoot mid-sprint;
		# pressing fire cancels sprint, so there is a short sprint-to-fire delay.
		# Hands are busy on a ladder, while using an item or switching guns.
		var switching := is_switching_weapon()
		var hands_busy := is_using_item() or ladder != null or switching or building
		if not switching:
			weapon.lowered = hands_busy  # WeaponSlots animates switches itself
		weapon.aim_amount = aim_amount
		var spread := _spread_multiplier() * lerpf(1.0, weapon.definition.ads_spread_multiplier, aim_amount)
		var recoil := weapon.tick(delta, frame.fire, frame.reload and not hands_busy, head.global_transform, self,
			spread, movement_state != MovementState.SPRINTING and not hands_busy)
		if recoil != Vector2.ZERO:
			recoil *= lerpf(1.0, weapon.definition.ads_recoil_multiplier, aim_amount)
			_apply_look(Vector2(recoil.x, -recoil.y))

	if interactor != null:
		interactor.tick(delta, frame.interact, self)

	# Walked away from an open container or bench
	if current_container != null and (not is_instance_valid(current_container)
			or not current_container.is_within_reach(head.global_position)):
		close_container()
	if current_station != null and (not is_instance_valid(current_station)
			or not current_station.is_within_reach(head.global_position)):
		close_station()


## Brings the player back to life at `spawn` with full health. Called by
## GameMode (the authority), not directly by input.
func respawn_at(spawn: Transform3D) -> void:
	if vehicle != null:
		leave_vehicle(true)
	if _death_tween != null:
		_death_tween.kill()
	health.revive(1.0)
	hunger.set_food(maxf(hunger.food, hunger.max_food * 0.6))  # a meal before you set off again
	global_transform = spawn
	velocity = Vector3.ZERO
	head.rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	camera.fov = _base_fov
	_sprint_amount = 0.0
	aim_amount = 0.0
	is_aiming = false
	ladder = null
	is_crouching = false
	_current_height = stand_height
	_apply_height(stand_height)
	# You always come back with a blade (Increment 32: unless you're carrying one)
	if weapon_slots != null and not _carries_blade():
		weapon_slots.give_starting_weapons(true)
	if weapon_slots != null and weapon_slots.current_slot > 0:
		weapon_slots.equip_immediately(weapon_slots.pending_slot if weapon_slots.pending_slot != 0 else weapon_slots.current_slot)
	# Never respawn without ammo for a gun you still have (GameMode usually
	# drops your guns and backpack where you died: DeathCache)
	for w in _owned_weapons():
		if inventory != null and w.definition.starting_reserve > 0 and not w.definition.melee:
			inventory.ensure_minimum_ammo(w.definition.ammo_type, w.definition.starting_reserve)
		w.restock()
	if weapon != null:
		weapon.visible = true
		weapon.lowered = false
	movement_state = MovementState.IDLE
	movement_state_changed.emit(movement_state)
	respawned.emit()


func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func get_state_name() -> String:
	return MovementState.keys()[movement_state]


## Fall damage for a given landing speed (0 when safe).
func fall_damage_for_speed(impact_speed: float) -> float:
	if impact_speed <= safe_fall_speed:
		return 0.0
	var t := (impact_speed - safe_fall_speed) / maxf(lethal_fall_speed - safe_fall_speed, 0.01)
	return health.max_health * t


# ---------------------------------------------------------------- items

func is_using_item() -> bool:
	return _using_item != null


## 0..1 progress of the current item use (-1 when not using one).
func get_item_use_progress() -> float:
	if _using_item == null:
		return -1.0
	return 1.0 - _use_left / maxf(_using_item.use_time, 0.001)


func get_item_in_use() -> ItemDefinition:
	return _using_item


## The name people call you by: yours, or "Survivor".
func call_name() -> String:
	return player_name if player_name != "" else "Survivor"


## The longest name the manual takes.
const NAME_MAX := 24


## `raw` made fit to be a name: trimmed, single spaces, no markup or control
## characters, at most NAME_MAX letters.
static func clean_name(raw: String) -> String:
	var out := ""
	for ch in raw.strip_edges():
		if ch in "[]{}<>\\|" or ch.unicode_at(0) < 32:
			continue
		if ch == " " and out.ends_with(" "):
			continue
		out += ch
	return out.strip_edges().left(NAME_MAX).strip_edges()


## Writes your name in the manual. Returns the name as kept.
func set_player_name(raw: String) -> String:
	var n := clean_name(raw)
	if n != player_name:
		player_name = n
		name_changed.emit(n)
	return n


## Is `item` the Field Manual?
static func _is_manual(item: ItemDefinition) -> bool:
	return item != null and item.id == &"field_manual"


## Is the item in use the one in your hands (fire used it; holding fire
## doesn't cancel it)?
func is_using_from_hand() -> bool:
	return _using_item != null and _use_from_hand


## Starts using an item from the inventory (validated). Returns true if begun.
## Called for the quick-heal key and from the inventory screen.
func request_use_item(item: ItemDefinition) -> bool:
	var reason := _use_refusal_reason(item)
	if reason != "":
		item_use_refused.emit(reason)
		return false
	_using_item = item
	_use_from_hand = false
	_use_left = item.use_time
	item_use_started.emit(item, item.use_time)
	if item.use_time <= 0.0:
		_finish_item_use()
	return true


## Eats the best thing you carry for how hungry you are (the J key).
func request_eat() -> bool:
	var food := inventory.find_best_food(hunger.missing()) if inventory != null else null
	if food == null:
		item_use_refused.emit("Nothing to eat")
		return false
	return request_use_item(food)


func cancel_item_use() -> void:
	if _using_item == null:
		return
	var item := _using_item
	_using_item = null
	_use_left = 0.0
	item_use_cancelled.emit(item)


## Drops (part of) an inventory slot on the ground in front of the player.
## Returns the Pickup created, or null.
func request_drop_slot(index: int, quantity: int = -1) -> Pickup:
	if inventory == null or is_dead():
		return null
	return _drop_from(inventory, index, quantity)


func _drop_from(from: InventoryComponent, index: int, quantity: int) -> Pickup:
	var taken := from.take_from_slot(index, quantity)
	if taken.is_empty():
		return null
	var forward := -global_basis.z
	forward.y = 0.0
	var at := global_position + forward.normalized() * 1.0 + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 3.0, PhysicsLayers.WORLD_SOLID)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		at = hit["position"]
	var parent := get_parent() if get_parent() != null else get_tree().current_scene
	var pickup := Pickup.spawn(parent, taken["item"], taken["qty"], at, taken.get("state", {}))
	item_dropped.emit(taken["item"], taken["qty"])
	return pickup


func _use_refusal_reason(item: ItemDefinition) -> String:
	if is_dead():
		return "Can't do that now"
	if item == null:
		return "No medkits"
	if inventory == null or inventory.count_of(item.id) <= 0:
		return "You don't have that"
	if is_using_item():
		return "Already busy"
	if ladder != null:
		return "Can't do that now"
	match item.category:
		ItemDefinition.Category.MEDICAL:
			if health.current_health >= health.max_health:
				return "Already at full health"
		ItemDefinition.Category.FOOD:
			if item.food_value <= 0.0:
				return "Cook it first"
			if hunger.missing() < 1.0:
				return "You're full"
		_:
			return "Can't use that"
	return ""


func _update_item_use(frame: InputFrame, delta: float) -> void:
	var fire_pressed := frame.fire and not _fire_was
	_fire_was = frame.fire
	# A medkit or food in your hands: fire uses it
	var held := weapon_slots.held_item() if weapon_slots != null else null
	if fire_pressed and _is_manual(held):
		manual_requested.emit()
		return
	if fire_pressed and held != null and not is_using_item():
		if held.category == ItemDefinition.Category.MEDICAL or held.category == ItemDefinition.Category.FOOD:
			if request_use_item(held):
				_use_from_hand = true
			return
	if frame.use_heal:
		if is_using_item():
			cancel_item_use()
		elif inventory != null:
			request_use_item(inventory.find_best_medical())
		return
	if frame.eat:
		if is_using_item():
			cancel_item_use()
		else:
			request_eat()
		return
	if not is_using_item():
		return
	var sprinting := frame.sprint and frame.move.y < -0.3
	if (frame.fire and not _use_from_hand) or sprinting:
		cancel_item_use()
		return
	_use_left -= delta
	if _use_left <= 0.0:
		_finish_item_use()


func _finish_item_use() -> void:
	var item := _using_item
	_using_item = null
	_use_left = 0.0
	# Validate again: the item could have been dropped or health topped up
	if inventory == null or inventory.count_of(item.id) <= 0:
		item_use_cancelled.emit(item)
		return
	inventory.remove_item(item.id, 1)
	if item.heal_amount > 0.0:
		health.heal(item.heal_amount)
	if item.food_value > 0.0:
		hunger.eat(item.food_value)
	item_use_finished.emit(item)


# ---------------------------------------------------------------- containers

## Called by SalvageContainer after a validated interaction.
func open_container(container: SalvageContainer) -> void:
	if container == current_container or container == null:
		return
	close_container()
	close_station()
	cancel_item_use()
	current_container = container
	container_opened.emit(container)


func close_container() -> void:
	if current_container == null:
		return
	var c := current_container
	current_container = null
	if is_instance_valid(c):
		c.release(self)
	container_closed.emit(c)


## Moves (part of) a container slot into the player's inventory. Validated:
## the container must be open by this player and in reach. Returns the
## number moved; a refusal emits transfer_refused.
func request_take(slot: int, quantity: int = -1) -> int:
	if not _can_transfer():
		return 0
	var c := current_container
	var item := c.inventory.get_slot_item(slot)
	if item == null:
		return 0
	if item.weapon != null:
		return _take_gun(c, slot, true)
	var want := c.inventory.get_slot_quantity(slot) if quantity < 0 else mini(quantity, c.inventory.get_slot_quantity(slot))
	var moved := c.inventory.transfer_slot_to(slot, inventory, want)
	if moved < want:
		var reason := inventory.get_refusal_reason(item, want - moved)
		transfer_refused.emit(reason if reason != "" else "Inventory full")
	return moved


## Moves (part of) a player inventory slot into the open container.
func request_store(slot: int, quantity: int = -1) -> int:
	if not _can_transfer():
		return 0
	var c := current_container
	var item := inventory.get_slot_item(slot)
	if item == null:
		return 0
	var want := inventory.get_slot_quantity(slot) if quantity < 0 else mini(quantity, inventory.get_slot_quantity(slot))
	var moved := inventory.transfer_slot_to(slot, c.inventory, want)
	if moved < want:
		transfer_refused.emit("Container full")
	return moved


## Takes everything that fits. Returns the number of items moved.
func request_take_all() -> int:
	if not _can_transfer():
		return 0
	var total := 0
	var refusal := ""
	for i in current_container.inventory.slot_count:
		var item := current_container.inventory.get_slot_item(i)
		if item == null:
			continue
		if item.weapon != null:
			total += _take_gun(current_container, i, refusal == "")
			continue
		var want := current_container.inventory.get_slot_quantity(i)
		var moved := current_container.inventory.transfer_slot_to(i, inventory, want)
		total += moved
		if moved < want and refusal == "":
			refusal = inventory.get_refusal_reason(item, want - moved)
			if refusal == "":
				refusal = "Inventory full"
	if refusal != "":
		transfer_refused.emit(refusal)
	return total


## A gun in a container goes onto your quick bar (or your backpack if the
## bar's full), as it was: your own guns come back out of your dropped gear
## with their attachments and loaded rounds. Returns 1 if it left.
func _take_gun(c: SalvageContainer, slot: int, report: bool) -> int:
	var item := c.inventory.get_slot_item(slot)
	var def := item.weapon
	var reason := gun_refusal_reason(def)
	if reason != "":
		if report:
			transfer_refused.emit(reason)
		return 0
	var state := c.inventory.get_slot_state(slot)
	if c is DeathCache:
		var legacy := (c as DeathCache).legacy_state(def.id)  # caches from before Increment 32
		if not legacy.is_empty():
			state = InventoryComponent.clean_state(item, legacy)
	c.inventory.take_from_slot(slot, 1)
	receive_gun(def, false, state)
	return 1


func _can_transfer() -> bool:
	return not is_dead() and inventory != null and current_container != null \
		and is_instance_valid(current_container) and current_container.users.has(self) \
		and current_container.is_within_reach(head.global_position)


# ---------------------------------------------------------------- trucks

## How far you can turn your head from the road while driving (radians).
const DRIVE_LOOK_LIMIT := 2.0

## The truck you're driving, or null.
var vehicle: Truck
var _drive_yaw := 0.0
var _drive_interact_was := false
var _saved_layers := Vector2i.ZERO


func is_driving() -> bool:
	return vehicle != null


## Gets in to drive `truck` (called by its door after a validated E press).
## Returns true if you're now driving.
func enter_vehicle(truck: Truck) -> bool:
	if truck == null or vehicle == truck:
		return false
	var reason := truck.entry_refusal_reason(self)
	if reason == "" and ladder != null:
		reason = "Can't do that now"
	if reason != "":
		vehicle_refused.emit(reason)
		return false
	close_container()
	close_station()
	cancel_item_use()
	cancel_crafting()
	var bm := get_node_or_null("%BuildMode") as BuildMode
	if bm != null:
		bm.exit()
	is_aiming = false
	aim_amount = 0.0
	camera.fov = _base_fov
	vehicle = truck
	truck.take_driver(self)
	_saved_layers = Vector2i(collision_layer, collision_mask)
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	_drive_yaw = 0.0
	_drive_interact_was = true  # the E that got you in doesn't get you out
	head.rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	if weapon != null:
		weapon.cancel_reload()
		weapon.visible = false
	global_transform = truck.seat_transform(self)
	movement_state = MovementState.DRIVING
	movement_state_changed.emit(movement_state)
	vehicle_entered.emit(truck)
	return true


## Gets out beside the truck. Refused (with vehicle_refused) if there's no
## room to stand; `force` gets you out anyway (dying, loading a save).
func leave_vehicle(force := false) -> bool:
	if vehicle == null:
		return false
	var truck := vehicle
	var spot := truck.exit_spot() if is_instance_valid(truck) else Vector3.INF
	if spot == Vector3.INF:
		if not force:
			vehicle_refused.emit("No room to get out here")
			return false
		spot = global_position + Vector3.UP * 0.5
	var facing := rotation.y
	if is_instance_valid(truck):
		facing = truck.map_heading() + _drive_yaw
		truck.release_driver()
	vehicle = null
	collision_layer = _saved_layers.x
	collision_mask = _saved_layers.y
	global_transform = Transform3D(Basis(Vector3.UP, facing), spot)
	velocity = Vector3.ZERO
	head.rotation = Vector3(head.rotation.x, 0.0, 0.0)
	_drive_yaw = 0.0
	if weapon != null and not is_dead():
		weapon.visible = true
		weapon.lowered = false
	if not is_dead():
		movement_state = MovementState.IDLE
		movement_state_changed.emit(movement_state)
	vehicle_exited.emit(truck)
	return true


## Empties a Fuel Can into `truck` (called by its fuel cap).
func request_refuel(truck: Truck) -> float:
	if truck == null:
		return 0.0
	var reason := truck.refuel_refusal_reason(self)
	if reason != "":
		vehicle_refused.emit(reason)
		return 0.0
	var litres := truck.refuel_from(self)
	if litres > 0.0:
		vehicle_refuelled.emit(truck, litres)
	return litres


## One tick in the driver's seat: look round the cab, drive, E gets out.
func _simulate_driving(frame: InputFrame, _delta: float) -> void:
	if not is_instance_valid(vehicle):
		vehicle = null
		collision_layer = _saved_layers.x
		collision_mask = _saved_layers.y
		return
	_drive_yaw = clampf(_drive_yaw - frame.look.x, -DRIVE_LOOK_LIMIT, DRIVE_LOOK_LIMIT)
	var limit := deg_to_rad(max_pitch_degrees)
	head.rotation.x = clampf(head.rotation.x - frame.look.y, -limit, limit)
	head.rotation.y = _drive_yaw
	vehicle.set_controls(-frame.move.y, frame.move.x, frame.jump_held)
	global_transform = vehicle.seat_transform(self)
	velocity = Vector3.ZERO
	if interactor != null:
		interactor.tick(0.0, false, null)
	var pressed := frame.interact and not _drive_interact_was
	_drive_interact_was = frame.interact
	if pressed:
		leave_vehicle()


# ---------------------------------------------------------------- settlements

## Claims `s` (from its notice board). Validated by the Settlement.
func request_claim(s: Settlement) -> bool:
	return s != null and s.request_claim(self)


func request_repair_pump(s: Settlement) -> bool:
	return s != null and s.request_repair_pump(self)


## Building at a settlement (Increment 19.6): hand a ConstructionSite the
## materials it needs from your backpack. Validated by the Settlement.
func request_deliver_to_site(site: ConstructionSite) -> int:
	var st := site.settlement() if site != null and is_instance_valid(site) else null
	return st.request_deliver(self, site) if st != null else 0


## Lend a hand at a site that has its materials (a hold of E).
func request_help_build(site: ConstructionSite) -> bool:
	var st := site.settlement() if site != null and is_instance_valid(site) else null
	return st != null and st.request_help_build(self, site)


## The claimed settlement `at` is inside (or null).
func settlement_at(at: Vector3) -> Settlement:
	for n in get_tree().get_nodes_in_group("settlements"):
		var st := n as Settlement
		if st != null and st.is_claimed and Vector2(at.x - st.global_position.x, at.z - st.global_position.z).length() <= st.claim_radius:
			return st
	return null


## "" if you can plan `plan` at `xform` (build mode), otherwise why not.
func site_refusal_reason(plan: StringName, xform: Transform3D) -> String:
	var st := settlement_at(xform.origin)
	if st == null:
		return "Plan buildings inside a settlement you hold"
	return st.site_refusal_reason(self, plan, xform)


## Plans a building at `xform` for your settlers to build (validated).
func request_place_site(plan: StringName, xform: Transform3D) -> ConstructionSite:
	var st := settlement_at(xform.origin)
	if st == null:
		build_refused.emit("Plan buildings inside a settlement you hold")
		return null
	return st.request_place_site(self, plan, xform)


## Talking to a settler: a survivor is asked to come to your settlement (the
## first you have with a free bed); someone who lives at one opens it.
func talk_to(settler: Settler) -> void:
	if settler == null or is_dead():
		return
	if settler.is_down() and settler.settlement != null:
		settler.settlement.request_help_up(self, settler)
		return
	# Someone who knew Sgt. Vance says what they know first (35); the E that
	# put their card down doesn't talk to them again
	if is_inside_tree() and StoryReader.just_closed(get_tree()):
		return
	if story != null and not settler.is_down() and story.speak_to(settler):
		return
	if settler.settlement == null:
		var home := best_settlement_for_recruit(settler.global_position)
		if home != null:
			home.request_recruit(self, settler)
		else:
			settler_talked.emit(settler)
		return
	settler_talked.emit(settler)


## A claimed settlement with a free bed, else any claimed one, else any.
## With several, the nearest to `near` (where the survivor is, 23): Old Jeb
## at Black Ridge stays at the mine once it's yours. (With none claimed, the
## nearest says why not: 33.2 made Outpost 17 a settlement too.)
func best_settlement_for_recruit(near := Vector3.INF) -> Settlement:
	var any: Settlement = null
	var any_d := INF
	var claimed_one: Settlement = null
	var with_bed: Settlement = null
	var bed_d := INF
	var at := near if near != Vector3.INF else global_position
	for n in get_tree().get_nodes_in_group("settlements"):
		var s := n as Settlement
		if s.global_position.distance_to(at) < any_d:
			any_d = s.global_position.distance_to(at)
			any = s
		if s.is_claimed:
			claimed_one = s if claimed_one == null else claimed_one
			var d := s.global_position.distance_to(at)
			if s.free_beds() > 0 and d < bed_d:
				bed_d = d
				with_bed = s
	if with_bed != null:
		return with_bed
	return claimed_one if claimed_one != null else any


# ---------------------------------------------------------------- map

## How often the ground round you is revealed on the map (s).
const MAP_UPDATE_INTERVAL := 0.25

## What you know of each zone's map: zone id -> MapKnowledge.
var maps := {}
var _map_timer := 0.0


## The map knowledge for the zone you're in (made on first use).
var map_knowledge: MapKnowledge:
	get:
		return map_for(map_zone_id())


## The id of the zone you're in ("early_zone"), from its folder.
func map_zone_id() -> String:
	var zone := Zone.of(self)
	if zone != null and zone.scene_file_path != "":
		return zone.scene_file_path.get_base_dir().get_file()
	var scene := get_tree().current_scene if is_inside_tree() else null
	return scene.scene_file_path.get_base_dir().get_file() if scene != null and scene.scene_file_path != "" else "default"


func map_for(zone_id: String) -> MapKnowledge:
	if not maps.has(zone_id):
		var k := MapKnowledge.new()
		k.pins_changed.connect(func() -> void: map_pins_changed.emit())
		maps[zone_id] = k
	return maps[zone_id]


## Reveals the map round you and notes the places you reach. Runs where the
## game state lives (the host), for every player.
func _update_map(delta: float) -> void:
	_map_timer -= delta
	if _map_timer > 0.0 or is_dead() or not is_inside_tree():
		return
	_map_timer = MAP_UPDATE_INTERVAL
	var k := map_knowledge
	k.reveal_around(global_position)
	var place := Landmark.at(get_tree(), global_position)
	if place != null and place.radius > 0.0 and k.visit(place.display_name):
		place_discovered.emit(place.display_name)


## Drops a pin on the map at `at` (x, z). Returns its number, or 0 (and
## pin_refused) if it can't.
func request_add_pin(at: Vector2) -> int:
	var reason := map_knowledge.pin_refusal_reason(at)
	if reason != "":
		pin_refused.emit(reason)
		return 0
	return map_knowledge.add_pin(at)


func request_remove_pin(number: int) -> bool:
	return map_knowledge.remove_pin(number)


# ---------------------------------------------------------------- saving

## Plain data for SaveManager: where you are, where you're looking, health,
## inventory and the rounds in the magazine.
func save_state() -> Dictionary:
	var p := global_position
	if vehicle != null:
		# Saved standing beside the truck, not in its seat
		var spot := vehicle.exit_spot()
		p = spot if spot != Vector3.INF else vehicle.global_position + Vector3.UP * 3.0
	return {
		"position": [p.x, p.y, p.z],
		"yaw": rotation.y,
		"pitch": head.rotation.x,
		"health": health.current_health,
		"inventory": inventory.to_data() if inventory != null else [],
		"magazine": weapon.ammo_in_magazine if weapon != null else 0,
		"quick_bar": quick_bar.to_data() if quick_bar != null else [],
		"manual": field_manual.save_state() if field_manual != null else {},
		"story": story.save_state() if story != null else {},
		"player_name": player_name,
		"loadout": weapon_slots.save_state() if weapon_slots != null else {},
		"pack": String(inventory.pack.id) if inventory != null and inventory.pack != null else "",
		"maps": _maps_data(),
		"food": hunger.save_state(),
		"armour": armour.to_data(),
		"armour_kept": armour_wear_kept.duplicate(true),
	}


func _maps_data() -> Dictionary:
	var out := {}
	for id: String in maps:
		out[id] = (maps[id] as MapKnowledge).to_data()
	return out


## Restores save_state() data. Anything missing or malformed keeps its
## current value; the player always ends up alive with at least 1 health.
func load_state(data: Dictionary) -> void:
	var pos := global_position
	var raw_pos: Variant = data.get("position")
	if raw_pos is Array and raw_pos.size() == 3 and raw_pos.all(func(v: Variant) -> bool: return v is float or v is int):
		pos = Vector3(raw_pos[0], raw_pos[1], raw_pos[2])
	var yaw := _number(data.get("yaw"), rotation.y)
	# respawn_at resets everything transient: death camera, ladder, crouch...
	close_container()
	cancel_crafting()
	close_station()
	cancel_item_use()
	ladder = null
	respawn_at(Transform3D(Basis(Vector3.UP, yaw), pos))
	var limit := deg_to_rad(max_pitch_degrees)
	head.rotation.x = clampf(_number(data.get("pitch"), 0.0), -limit, limit)
	if inventory != null and data.get("inventory") is Array:
		# The backpack first: it decides how many slots there are to fill
		var pack_def := ItemDatabase.get_item(StringName(str(data.get("pack", ""))))
		inventory.clear()
		inventory.set_pack(pack_def if pack_def != null and pack_def.is_pack() else null)
		inventory.from_data(data["inventory"])
	var loadout: Variant = data.get("loadout")
	if weapon_slots != null and quick_bar != null and data.get("quick_bar") is Array:
		quick_bar.clear()
		quick_bar.from_data(data["quick_bar"])
		if quick_bar.get_free_slot_count() == quick_bar.slot_count:
			weapon_slots.give_starting_weapons()  # never left with nothing in hand
		weapon_slots.load_state(loadout if loadout is Dictionary else {})
	elif weapon_slots != null and loadout is Dictionary and not (loadout as Dictionary).is_empty():
		# Saves from before the quick bar: guns into slots 1-5 as they were
		weapon_slots.migrate_loadout(loadout)
	elif weapon != null:
		# Version-1 saves from before the loadout: one magazine for the rifle
		weapon.cancel_reload()
		weapon.ammo_in_magazine = clampi(int(_number(data.get("magazine"), weapon.ammo_in_magazine)), 0, weapon.definition.magazine_size)
	if weapon != null:
		weapon.ammo_changed.emit(weapon.ammo_in_magazine, weapon.reserve_ammo)
	var hp := _number(data.get("health"), health.max_health)
	health.revive(clampf(hp, 1.0, health.max_health) / health.max_health)
	# Hunger (Increment 21): older saves start full
	hunger.load_state(data.get("food"))
	# Armour (Increment 22): older saves wear none
	armour.from_data(data.get("armour", {}))
	armour_wear_kept.clear()
	var kept: Variant = data.get("armour_kept")
	if kept is Dictionary:
		for k in kept:
			if kept[k] is Array:
				armour_wear_kept[StringName(str(k))] = (kept[k] as Array).filter(func(v: Variant) -> bool: return (v is float or v is int) and is_finite(float(v)))
	# The map (Increment 17). Older saves have none: you start mapping afresh
	var raw_maps: Variant = data.get("maps")
	for id: String in maps:
		(maps[id] as MapKnowledge).from_data({})
	if raw_maps is Dictionary:
		for id in raw_maps:
			if id is String:
				map_for(id).from_data(raw_maps[id])
	_map_timer = 0.0
	# The Field Manual (Increment 33). A game from before it gets the book,
	# every chapter open
	if field_manual != null:
		field_manual.load_state(data.get("manual"))
	# Orders and achievements (34): a game from before carries on in Story
	if story != null:
		story.load_state(data.get("story"))
	player_name = clean_name(str(data.get("player_name", ""))) if data.get("player_name") is String else ""


static func _number(value: Variant, fallback: float) -> float:
	return float(value) if (value is float or value is int) and is_finite(float(value)) else fallback


# ---------------------------------------------------------------- weapons

func is_switching_weapon() -> bool:
	return weapon_slots != null and weapon_slots.is_switching()


## Puts a gun on your quick bar (validated in WeaponSlots), loaded unless
## `state` says otherwise. With only a blade (or nothing) in hand, the new gun
## comes straight out. Returns false if the bar is full.
func give_weapon(def: WeaponDefinition, state: Dictionary = {}) -> bool:
	if weapon_slots == null or quick_bar == null or is_dead() or def == null:
		return false
	var at := quick_bar.first_empty() + 1
	# Bare-handed: nothing (or only a blade) in hand or coming out
	var showing := weapon_slots.pending_slot if weapon_slots.pending_slot != 0 else weapon_slots.current_slot
	var in_hand := weapon_slots.get_item(showing)
	var bare := in_hand == null or (in_hand.weapon != null and in_hand.weapon.melee)
	if not weapon_slots.give_weapon(def, state):
		return false
	last_bar_slot = at
	if bare and not def.melee and weapon_slots.current_slot != at:
		weapon_slots.request_slot(at)
	return true


# ---------------------------------------------------------------- the quick bar (Increment 32)

## The quick bar slot (1-8) the last gun you got went onto.
var last_bar_slot := 0

## Where a gun you get goes:
const GUN_TO_SLOT := "slot"          ## onto the first empty slot of your quick bar
const GUN_TO_BACKPACK := "backpack"  ## into your backpack (the bar's full)


## Where `def` would go if you got it now ("" = nowhere: no room).
func gun_destination(def: WeaponDefinition) -> String:
	if def == null or weapon_slots == null or quick_bar == null or is_dead():
		return ""
	var item := ItemDatabase.find_weapon_item(def.id)
	if item == null:
		return ""
	if quick_bar.can_add(item, 1) >= 1:
		return GUN_TO_SLOT
	if inventory != null and inventory.can_add(item, 1) >= 1:
		return GUN_TO_BACKPACK
	return ""


## Why you can't take `def` right now ("" = you can).
func gun_refusal_reason(def: WeaponDefinition) -> String:
	if gun_destination(def) != "":
		return ""
	if def == null or weapon_slots == null or is_dead():
		return "Can't carry that"
	var item := ItemDatabase.find_weapon_item(def.id)
	if item == null or inventory == null:
		return "Can't carry that"
	var why := inventory.get_refusal_reason(item, 1)
	if why != "":
		return "No room for the %s: %s" % [def.display_name, why.to_lower()]
	return "No room for the " + def.display_name


## Gives you a gun you found, crafted or took: onto your quick bar, or into
## your backpack if the bar's full. Found and crafted guns come loaded; a gun
## out of your own dropped gear comes back as it was (`state`). Returns where
## it went ("" = refused, nothing changed).
func receive_gun(def: WeaponDefinition, announce := true, state: Dictionary = {}) -> String:
	var dest := gun_destination(def)
	if state.is_empty() and def != null:
		state = {"magazine": def.magazine_size, "attachments": []}
	match dest:
		GUN_TO_SLOT:
			give_weapon(def, state)
			weapon_picked_up.emit(def)
		GUN_TO_BACKPACK:
			inventory.add_item(ItemDatabase.find_weapon_item(def.id), 1, state)
			if announce:
				gun_stowed.emit(def)
	return dest


## Why you can't move what's in backpack slot `index` onto bar slot
## `bar_slot` (0-based) ("" = you can). Whatever's on that bar slot swaps
## into the backpack.
func bar_refusal_reason(index: int, bar_slot: int) -> String:
	if is_dead() or inventory == null or quick_bar == null:
		return "Can't do that now"
	var item := inventory.get_slot_item(index)
	if item == null:
		return "Nothing there"
	var why := QuickBar.refusal_reason(item)
	if why != "":
		return why
	if bar_slot < 0 or bar_slot >= quick_bar.slot_count:
		return "No such slot"
	return ""


## Moves backpack slot `index` onto bar slot `bar_slot` (0-based; -1 = a
## stack of the same thing already there, else the first empty slot). A
## stack of medkits or food goes up whole. Whatever was there swaps into
## its place.
## Validated; a refusal emits gun_refused. Returns true if anything moved.
func request_move_to_bar(index: int, bar_slot: int = -1) -> bool:
	if bar_slot < 0 and quick_bar != null:
		var item := inventory.get_slot_item(index) if inventory != null else null
		bar_slot = _bar_slot_for(item)
		if bar_slot < 0 and item != null and QuickBar.holdable(item):
			gun_refused.emit("Your quick bar's full")
			return false
	var reason := bar_refusal_reason(index, maxi(bar_slot, 0))
	if reason != "":
		gun_refused.emit(reason)
		return false
	cancel_item_use()
	var moved := _swap_between(inventory, index, quick_bar, bar_slot)
	if not moved:
		gun_refused.emit("Your quick bar's full")
	return moved


## Moves bar slot `bar_slot` (0-based) into the backpack: onto `index` if
## given (swapping what's there, if that can go on the bar), else wherever it
## fits. Validated. Returns true if it moved.
func request_move_to_backpack(bar_slot: int, index: int = -1) -> bool:
	if is_dead() or inventory == null or quick_bar == null or quick_bar.is_slot_empty(bar_slot):
		gun_refused.emit("Nothing there")
		return false
	cancel_item_use()
	var item := quick_bar.get_slot_item(bar_slot)
	if index >= 0:
		# Onto that backpack slot, swapping what's there up onto the bar (if
		# it can go there; otherwise it goes wherever it fits)
		var there := inventory.get_slot_item(index)
		if there == null or there == item or QuickBar.holdable(there):
			var before := quick_bar.get_slot_item(bar_slot)
			if _swap_between(quick_bar, bar_slot, inventory, index):
				if before.weapon != null:
					gun_stowed.emit(before.weapon)
				return true
			if there == null or QuickBar.holdable(there):
				return false
	var qty := quick_bar.get_slot_quantity(bar_slot)
	var moved := quick_bar.transfer_slot_to(bar_slot, inventory, qty)
	if moved < qty:
		gun_refused.emit("No room in your backpack" if moved == 0 else "Not all of it fits")
	if moved > 0 and item.weapon != null:
		gun_stowed.emit(item.weapon)
	return moved > 0


## Rearranges the quick bar: `from` onto `to` (0-based), swapping.
func request_move_in_bar(from: int, to: int) -> bool:
	if is_dead() or quick_bar == null:
		return false
	return quick_bar.move_slot(from, to)


## Drops bar slot `bar_slot` (0-based) on the ground in front of you (a gun
## with its rounds and attachments). Returns the Pickup, or null.
func request_drop_bar_slot(bar_slot: int, quantity: int = -1) -> Pickup:
	if quick_bar == null or is_dead():
		return null
	var item := quick_bar.get_slot_item(bar_slot)
	if item != null and item.weapon != null and item.weapon.melee and not _carries_blade(bar_slot):
		gun_refused.emit("Keep your blade")
		return null
	return _drop_from(quick_bar, bar_slot, quantity)


## The bar slot `item` would go to: a stack of it already there, else the
## first empty slot (-1 = none).
func _bar_slot_for(item: ItemDefinition) -> int:
	if item == null or quick_bar == null:
		return -1
	if not InventoryComponent.has_state(item):
		for i in quick_bar.slot_count:
			var there := quick_bar.get_slot_item(i)
			if there == item and quick_bar.get_slot_quantity(i) < item.max_stack:
				return i
	return quick_bar.first_empty()


## Moves `a[ai]` onto `b[bi]` whole, swapping with what's there (or topping
## up a stack of the same thing). Never fails for weight: what's carried
## stays carried. Returns false if nothing could move.
func _swap_between(a: InventoryComponent, ai: int, b: InventoryComponent, bi: int) -> bool:
	var before := inventory.get_total_weight()
	if not _swap_raw(a, ai, b, bi):
		return false
	# A gun coming off the bar into the backpack weighs again: not past what
	# you can carry (unless you were already over)
	var after := inventory.get_total_weight()
	if inventory.max_weight > 0.0 and after > inventory.max_weight + 0.001 and after > before + 0.001:
		_swap_raw(b, bi, a, ai)
		gun_refused.emit("Too heavy")
		return false
	return true


func _swap_raw(a: InventoryComponent, ai: int, b: InventoryComponent, bi: int) -> bool:
	if a.is_slot_empty(ai):
		return false
	var item := a.get_slot_item(ai)
	var there := b.get_slot_item(bi)
	if b == quick_bar and not QuickBar.holdable(item):
		return false
	if there == item and not InventoryComponent.has_state(item):
		var n := b.add_to_stack(bi, a.get_slot_quantity(ai))
		if n > 0:
			a.take_from_slot(ai, n)
		return n > 0
	if there != null and a == quick_bar and not QuickBar.holdable(there):
		return false
	var mine := a.take_from_slot(ai)
	var theirs := b.take_from_slot(bi) if there != null else {}
	b.add_to_slot(bi, mine["item"], mine["qty"], mine.get("state", {}), true)
	if not theirs.is_empty():
		a.add_to_slot(ai, theirs["item"], theirs["qty"], theirs.get("state", {}), true)
	return true


## Are you carrying a blade (on the bar but for bar slot `except`, or in
## your backpack)?
func _carries_blade(except := -1) -> bool:
	for inv: InventoryComponent in [quick_bar, inventory]:
		if inv == null:
			continue
		for i in inv.slot_count:
			var it := inv.get_slot_item(i)
			if (inv != quick_bar or i != except) and it != null and it.weapon != null and it.weapon.melee:
				return true
	return false


## Puts `slot`'s gun (1-based, as WeaponSlots counts) into your backpack.
func request_stow_gun(slot: int) -> bool:
	return request_move_to_backpack(slot - 1)


func _drop_at_feet(item: ItemDefinition, qty: int, state: Dictionary = {}) -> void:
	var parent := get_parent() if get_parent() != null else get_tree().current_scene
	Pickup.spawn(parent, item, qty, global_position + Vector3.UP * 0.3, state)


# ---------------------------------------------------------------- backpacks (Increment 16.8)

var _rattle_left := 0.0


## Why you can't put on the backpack in slot `index` ("" = you can). The pack
## you're wearing goes into the backpack in its place, so everything (it
## included) has to fit the new one.
func wear_pack_refusal_reason(index: int) -> String:
	var item := inventory.get_slot_item(index) if inventory != null else null
	if is_dead() or inventory == null:
		return "Can't do that now"
	if item == null or not item.is_pack():
		return "That's not a backpack"
	var old := inventory.pack
	var used := inventory.slot_count - inventory.get_free_slot_count()
	var after_used := used - (1 if inventory.get_slot_quantity(index) == 1 else 0) + (1 if old != null else 0)
	var after_weight := inventory.get_total_weight() - item.weight + (old.weight if old != null else 0.0)
	if after_used > item.pack_slots:
		return "The %s has %d slots: empty %d first" % [item.display_name, item.pack_slots, after_used - item.pack_slots]
	if after_weight > item.pack_carry_weight + 0.001:
		return "The %s carries %.0f kg: drop %.1f kg first" % [item.display_name, item.pack_carry_weight, after_weight - item.pack_carry_weight]
	return ""


## Puts on the backpack from slot `index`; the one you had on goes into the
## backpack in its place. Validated.
func request_wear_pack(index: int) -> bool:
	var reason := wear_pack_refusal_reason(index)
	if reason != "":
		pack_refused.emit(reason)
		return false
	var item := inventory.get_slot_item(index)
	var old := inventory.pack
	inventory.take_from_slot(index, 1)
	inventory.set_pack(item)
	if old != null:
		var limit := inventory.max_weight
		inventory.max_weight = 0.0
		if inventory.add_to_slot(index, old, 1) == 0:
			inventory.add_item(old, 1)
		inventory.max_weight = limit
	pack_changed.emit(item)
	return true


# ---------------------------------------------------------------- armour (22)

## How much of a hit gets past what you wear; tells you when a piece wears out.
func _armour_absorb(info: DamageInfo) -> float:
	var fine: Array[int] = []
	for slot in ArmourSet.SLOTS:
		if armour.worn(slot) != null and not armour.is_worn_out(slot):
			fine.append(slot)
	var through := armour.absorb(info.amount, info.type)
	for slot in fine:
		if armour.is_worn_out(slot):
			armour_worn_out.emit(armour.worn(slot))
	return through


func wear_armour_refusal_reason(index: int) -> String:
	if is_dead() or inventory == null:
		return "Can't do that now"
	var item := inventory.get_slot_item(index)
	if item == null or not item.is_armour():
		return "That's not something to wear"
	if vehicle != null:
		return "Not while driving"
	return ""


## Puts on the piece in backpack slot `index`; what you had on in that slot
## goes into its place in the grid.
func request_wear_armour(index: int) -> bool:
	var reason := wear_armour_refusal_reason(index)
	if reason != "":
		armour_refused.emit(reason)
		return false
	var item := inventory.get_slot_item(index)
	inventory.take_from_slot(index, 1)
	var old := armour.put_on(item, _kept_wear(item.id))
	if not old.is_empty():
		_keep_wear(old)
		var limit := inventory.max_weight
		inventory.max_weight = 0.0
		if inventory.add_to_slot(index, old["item"], 1) == 0:
			inventory.add_item(old["item"], 1)
		inventory.max_weight = limit
	return true


func take_off_armour_refusal_reason(slot: int) -> String:
	if is_dead() or inventory == null:
		return "Can't do that now"
	var item := armour.worn(slot)
	if item == null:
		return "Nothing worn there"
	if inventory.can_add(item, 1) < 1:
		return "No room in your backpack"
	return ""


## Takes off what you wear in `slot` (ArmourSet.HEAD, BODY or LEGS) into the
## backpack.
func request_take_off_armour(slot: int) -> bool:
	var reason := take_off_armour_refusal_reason(slot)
	if reason != "":
		armour_refused.emit(reason)
		return false
	var old := armour.take_off(slot)
	_keep_wear(old)
	inventory.add_item(old["item"], 1)
	return true


func _keep_wear(entry: Dictionary) -> void:
	if entry.is_empty():
		return
	var item: ItemDefinition = entry["item"]
	if float(entry["wear"]) >= item.armour_durability:
		return  # as good as new: nothing to remember
	var list: Array = armour_wear_kept.get(item.id, [])
	list.append(float(entry["wear"]))
	armour_wear_kept[item.id] = list


## The wear a piece of `id` you're putting on has left (-1: new).
func _kept_wear(id: StringName) -> float:
	var list: Array = armour_wear_kept.get(id, [])
	if list.is_empty():
		return -1.0
	var w := float(list.pop_back())
	if list.is_empty():
		armour_wear_kept.erase(id)
	return w


## A workbench within reach (for repairs).
func near_workbench() -> bool:
	for n in get_tree().get_nodes_in_group("crafting_stations"):
		var st := n as CraftingStation
		if st != null and st.station == RecipeDefinition.Station.WORKBENCH and st.global_position.distance_to(global_position) <= 3.5:
			return true
	return false


## What mending everything you wear would cost: {item id: n}.
func armour_repair_cost() -> Dictionary:
	var cost := {}
	for slot in ArmourSet.SLOTS:
		var it := armour.worn(slot)
		if it != null and armour.condition(slot) < 0.999:
			for id in it.armour_repair:
				cost[id] = int(cost.get(id, 0)) + int(it.armour_repair[id])
	return cost


func repair_armour_refusal_reason() -> String:
	if is_dead() or inventory == null:
		return "Can't do that now"
	var cost := armour_repair_cost()
	if cost.is_empty():
		return "Nothing you wear needs repairing"
	if not near_workbench():
		return "Repair it at a workbench"
	for id in cost:
		if inventory.count_of(StringName(id)) < int(cost[id]):
			return "Needs " + SettlementPlans.cost_text(cost)
	return ""


## Repairs everything you wear, at a workbench, with leather or scrap.
func request_repair_armour() -> bool:
	var reason := repair_armour_refusal_reason()
	if reason != "":
		armour_refused.emit(reason)
		return false
	var cost := armour_repair_cost()
	for id in cost:
		inventory.remove_item(StringName(id), int(cost[id]))
	for slot in ArmourSet.SLOTS:
		if armour.worn(slot) != null:
			armour.repair(slot)
	armour_repaired.emit(cost)
	return true


## Why you can't take your backpack off ("" = you can): everything, the
## pack included, has to fit the satchel.
func take_off_pack_refusal_reason() -> String:
	if is_dead() or inventory == null:
		return "Can't do that now"
	var old := inventory.pack
	if old == null:
		return "You're wearing your satchel"
	var used := inventory.slot_count - inventory.get_free_slot_count() + 1
	var w := inventory.get_total_weight() + old.weight
	if used > PlayerInventory.SATCHEL_SLOTS:
		return "Your satchel has %d slots: empty %d first" % [PlayerInventory.SATCHEL_SLOTS, used - PlayerInventory.SATCHEL_SLOTS]
	if w > PlayerInventory.SATCHEL_WEIGHT + 0.001:
		return "Your satchel carries %.0f kg: drop %.1f kg first" % [PlayerInventory.SATCHEL_WEIGHT, w - PlayerInventory.SATCHEL_WEIGHT]
	return ""


## Takes the backpack off (into your satchel). Validated.
func request_take_off_pack() -> bool:
	var reason := take_off_pack_refusal_reason()
	if reason != "":
		pack_refused.emit(reason)
		return false
	var old := inventory.pack
	inventory.set_pack(null)
	inventory.add_item(old, 1)
	pack_changed.emit(null)
	return true


## A rattling frame pack makes a noise raiders hear as you move (not crouched).
func _update_pack_rattle(delta: float) -> void:
	var pack := inventory.pack if inventory != null else null
	if pack == null or pack.pack_rattle_radius <= 0.0 or is_dead():
		return
	var moving := movement_state == MovementState.WALKING or movement_state == MovementState.SPRINTING
	if not moving:
		_rattle_left = 0.0
		return
	_rattle_left -= delta
	if _rattle_left > 0.0:
		return
	_rattle_left = 0.6
	var radius := pack.pack_rattle_radius * (1.5 if movement_state == MovementState.SPRINTING else 1.0)
	get_tree().call_group("noise_listeners", "hear_noise", global_position, radius, self)


# ---------------------------------------------------------------- construction

## "" if `kit` can be placed at `xform` (as `variant`, one of the kit's
## variants; null = the kit's own structure), otherwise why not.
func place_refusal_reason(kit: ItemDefinition, xform: Transform3D, variant: StructureDefinition = null) -> String:
	if kit == null or kit.structure == null:
		return "That can't be built"
	if variant != null and not kit.structure.get_variants().has(variant):
		return "That can't be built"
	if inventory == null or inventory.count_of(kit.id) <= 0:
		return "You don't have a " + kit.display_name
	return ConstructionRules.refusal_reason(self, variant if variant != null else kit.structure, xform)


## Uses one kit from the inventory and builds its structure (validated).
func request_place_structure(kit: ItemDefinition, xform: Transform3D, variant: StructureDefinition = null) -> Structure:
	var reason := place_refusal_reason(kit, xform, variant)
	if reason != "":
		build_refused.emit(reason)
		return null
	var def := variant if variant != null else kit.structure
	var root := ConstructionRules.structures_root(get_parent())
	inventory.remove_item(kit.id, 1)
	var s := (load(def.scene_path) as PackedScene).instantiate() as Structure
	s.name = "%s_%d" % [def.id, Time.get_ticks_usec() % 100000000]
	s.transform = root.global_transform.affine_inverse() * xform
	s.kit = kit
	s.placed_msec = Time.get_ticks_msec()
	root.add_child(s)
	s._one_shot(load("res://assets/audio/build_place.wav"))
	structure_placed.emit(s)
	return s


## "" if `s` can be repaired now, otherwise why not.
func repair_refusal_reason(s: Structure) -> String:
	if is_dead() or inventory == null or s == null or not is_instance_valid(s) or s.is_queued_for_deletion():
		return "Can't do that now"
	if not _within_build_reach(s):
		return "Too far away"
	if not s.is_damaged():
		return "Not damaged"
	for item: ItemDefinition in s.definition.repair_cost:
		var have := inventory.count_of(item.id)
		if have < s.definition.repair_cost[item]:
			return "Need %d %s" % [s.definition.repair_cost[item] - have, item.display_name]
	return ""


## Repairs `s` to full, using its repair cost (validated).
func request_repair_structure(s: Structure) -> bool:
	var reason := repair_refusal_reason(s)
	if reason != "":
		build_refused.emit(reason)
		return false
	for item: ItemDefinition in s.definition.repair_cost:
		inventory.remove_item(item.id, s.definition.repair_cost[item])
	s.repair_full()
	s._one_shot(load("res://assets/audio/build_place.wav"))
	structure_repaired.emit(s)
	return true


## "" if `s` can be dismantled now, otherwise why not.
func dismantle_refusal_reason(s: Structure) -> String:
	if is_dead() or inventory == null or s == null or not is_instance_valid(s) or s.is_queued_for_deletion():
		return "Can't do that now"
	if not _within_build_reach(s):
		return "Too far away"
	if s is LevelProp and (s as LevelProp).scrapped:
		return "Can't do that now"
	var blocked := s.dismantle_block_reason()
	if blocked != "":
		return blocked
	if not ConstructionRules.resting_on(s).is_empty():
		return "Take down what's built on it first"
	if s.can_undo():
		return "" if inventory.can_add(s.kit, 1) >= 1 else "No room for " + s.kit.display_name
	for item: ItemDefinition in s.definition.dismantle_return:
		if inventory.can_add(item, s.definition.dismantle_return[item]) < s.definition.dismantle_return[item]:
			return "No room for " + item.display_name
	return ""


## Takes `s` apart and gives back its dismantle return (validated).
func request_dismantle_structure(s: Structure) -> bool:
	var reason := dismantle_refusal_reason(s)
	if reason != "":
		build_refused.emit(reason)
		return false
	var def := s.definition
	if s.can_undo():
		inventory.receive(s.kit, 1)  # changed your mind: the kit back
	else:
		for item: ItemDefinition in def.dismantle_return:
			inventory.receive(item, def.dismantle_return[item])
	s._one_shot(load("res://assets/audio/build_place.wav"))
	s.take_down()
	structure_dismantled.emit(def)
	return true


## Close enough to work on `s` (big things like trucks: measured to their
## nearer end, roughly).
func _within_build_reach(s: Structure) -> bool:
	var extra := 0.0
	if s.definition != null:
		extra = maxf(s.definition.footprint.x, s.definition.footprint.z) * 0.5 - 0.5
	return head.global_position.distance_to(s.global_position + Vector3.UP) <= ConstructionRules.REACH + maxf(extra, 0.0)


## "" if `s` can be moved to `xform` now, otherwise why not.
func move_refusal_reason(s: Structure, xform: Transform3D) -> String:
	if is_dead() or s == null or not is_instance_valid(s) or s.is_queued_for_deletion() or not s.is_inside_tree():
		return "Can't do that now"
	if s.definition == null or not s.definition.movable or not get_parent().is_ancestor_of(s):
		return "Can't move that"
	if s is LevelProp and (s as LevelProp).scrapped:
		return "Can't do that now"
	var blocked := s.move_block_reason()
	if blocked != "":
		return blocked
	if not ConstructionRules.resting_on(s).is_empty():
		return "Take down what's built on it first"
	return ConstructionRules.refusal_reason(self, s.definition, xform, s)


## Moves `s` (with its damage and contents) to `xform` (validated).
func request_move_structure(s: Structure, xform: Transform3D) -> bool:
	var reason := move_refusal_reason(s, xform)
	if reason != "":
		build_refused.emit(reason)
		return false
	s.apply_transform(xform)
	if s.definition.blocks_navigation:
		NavRebaker.request(s)
	s._one_shot(load("res://assets/audio/build_place.wav"))
	structure_moved.emit(s)
	return true


# ---------------------------------------------------------------- attachments

## "" if `item` can be fitted to the gun in `weapon_slot`, otherwise why not.
## Only at a weapons bench.
func attachment_refusal_reason(weapon_slot: int, item: ItemDefinition) -> String:
	if is_dead() or inventory == null or weapon_slots == null:
		return "Can't do that now"
	if get_crafting_station() != RecipeDefinition.Station.WEAPONS_BENCH:
		return "Needs a Weapons Bench"
	var w := weapon_slots.get_weapon(weapon_slot)
	if w == null:
		return "No weapon in that slot"
	if item == null or item.attachment == null:
		return "That isn't an attachment"
	if inventory.count_of(item.id) <= 0:
		return "You don't have a " + item.display_name
	if not item.attachment.fits(w.base_definition.id):
		return "Doesn't fit the " + w.base_definition.display_name
	var old := w.get_attachment(item.attachment.slot)
	if old == item.attachment:
		return "Already fitted"
	if old != null:
		var old_item := ItemDatabase.find_attachment_item(old.id)
		var remove: Dictionary[ItemDefinition, int] = {item: 1}
		if old_item != null and not inventory.can_exchange(remove, old_item, 1):
			return "No room for the " + old_item.display_name
	return ""


## Fits an attachment from the inventory (validated). Whatever it replaces
## goes back into the inventory.
func request_fit_attachment(weapon_slot: int, item: ItemDefinition) -> bool:
	var reason := attachment_refusal_reason(weapon_slot, item)
	if reason != "":
		attachment_refused.emit(reason)
		return false
	var w := weapon_slots.get_weapon(weapon_slot)
	inventory.remove_item(item.id, 1)
	var old := w.fit_attachment(item.attachment)
	if old != null:
		var old_item := ItemDatabase.find_attachment_item(old.id)
		if old_item != null:
			inventory.add_item(old_item, 1)
	return true


## Takes an attachment off and puts it in the inventory (validated).
func request_remove_attachment(weapon_slot: int, slot: AttachmentDefinition.Slot) -> bool:
	var reason := ""
	var w := weapon_slots.get_weapon(weapon_slot) if weapon_slots != null else null
	if is_dead() or inventory == null or w == null:
		reason = "Can't do that now"
	elif get_crafting_station() != RecipeDefinition.Station.WEAPONS_BENCH:
		reason = "Needs a Weapons Bench"
	elif w.get_attachment(slot) == null:
		reason = "Nothing fitted there"
	else:
		var item := ItemDatabase.find_attachment_item(w.get_attachment(slot).id)
		if item == null or inventory.can_add(item, 1) < 1:
			reason = inventory.get_refusal_reason(item, 1) if item != null else "Can't remove that"
	if reason != "":
		attachment_refused.emit(reason)
		return false
	var att := w.remove_attachment(slot)
	inventory.add_item(ItemDatabase.find_attachment_item(att.id), 1)
	return true


func _owned_weapons() -> Array[HitscanWeapon]:
	if weapon_slots != null:
		return weapon_slots.owned()
	var single: Array[HitscanWeapon] = []
	if weapon != null:
		single.append(weapon)
	return single


func _update_weapon_selection(frame: InputFrame, delta: float) -> void:
	if weapon_slots == null:
		return
	# Number keys pick a slot, the wheel cycles; not while healing
	if not is_using_item():
		if frame.slot > 0:
			weapon_slots.request_slot(frame.slot)
		elif frame.cycle != 0:
			weapon_slots.cycle(signi(frame.cycle))
	weapon_slots.tick(delta)


# ---------------------------------------------------------------- crafting

## Called by CraftingStation after a validated interaction.
func open_station(station: CraftingStation) -> void:
	if station == current_station or station == null:
		return
	close_container()
	close_station()
	current_station = station
	station_opened.emit(station)


func close_station() -> void:
	if current_station == null:
		return
	var s := current_station
	current_station = null
	# Bench recipes need the bench; hand recipes keep going
	if _craft_recipe != null and _craft_recipe.station != RecipeDefinition.Station.HAND:
		cancel_crafting()
	station_closed.emit(s)


## The station you're crafting with right now (HAND if no bench is open).
func get_crafting_station() -> RecipeDefinition.Station:
	if current_station != null and is_instance_valid(current_station) and current_station.is_within_reach(head.global_position):
		return current_station.station
	return RecipeDefinition.Station.HAND


func is_crafting() -> bool:
	return _craft_recipe != null


func get_crafting_recipe() -> RecipeDefinition:
	return _craft_recipe


## How many more are queued, including the one in progress.
func get_crafting_count() -> int:
	return _craft_count


## 0..1 progress of the unit being made (-1 when idle).
func get_crafting_progress() -> float:
	if _craft_recipe == null:
		return -1.0
	return 1.0 - _craft_left / maxf(_craft_recipe.craft_time, 0.001)


## "" if one of `recipe` could be crafted right now, otherwise why not.
func craft_refusal_reason(recipe: RecipeDefinition) -> String:
	if recipe == null or recipe.output == null:
		return "Unknown recipe"
	if is_dead() or inventory == null:
		return "Can't do that now"
	if not recipe.can_make_at(get_crafting_station()):
		return "Needs a Cooking Stove or a Workbench" if recipe.station == RecipeDefinition.Station.STOVE else "Needs a " + RecipeDefinition.station_name(recipe.station)
	for item: ItemDefinition in recipe.inputs:
		var have := inventory.count_of(item.id)
		if have < recipe.inputs[item]:
			return "Missing %d %s" % [recipe.inputs[item] - have, item.display_name]
	if recipe.output.weapon != null:
		return gun_refusal_reason(recipe.output.weapon)
	if not inventory.can_exchange(recipe.inputs, recipe.output, recipe.output_quantity):
		return "Inventory full"
	return ""


## Starts crafting `count` of a recipe (validated). Adding to the same
## recipe extends the queue; a different recipe replaces it.
func request_craft(recipe: RecipeDefinition, count: int = 1) -> bool:
	var reason := craft_refusal_reason(recipe)
	if reason != "":
		craft_refused.emit(reason)
		return false
	count = clampi(count, 1, 99)
	if _craft_recipe == recipe:
		_craft_count = mini(_craft_count + count, 99)
		return true
	if _craft_recipe != null:
		cancel_crafting()
	_craft_recipe = recipe
	_craft_count = count
	_craft_left = recipe.craft_time
	crafting_started.emit(recipe, recipe.craft_time)
	return true


func cancel_crafting() -> void:
	if _craft_recipe == null:
		return
	var r := _craft_recipe
	_craft_recipe = null
	_craft_count = 0
	_craft_left = 0.0
	crafting_cancelled.emit(r)


func _update_crafting(delta: float) -> void:
	if _craft_recipe == null:
		return
	_craft_left -= delta
	if _craft_left > 0.0:
		return
	# Check again: materials may have been dropped, the bench left behind
	var recipe := _craft_recipe
	var reason := craft_refusal_reason(recipe)
	if reason != "":
		craft_refused.emit(reason)
		cancel_crafting()
		return
	for item: ItemDefinition in recipe.inputs:
		inventory.remove_item(item.id, recipe.inputs[item])
	if recipe.output.weapon != null:
		# A gun goes into its weapon slot, or your backpack as a spare
		receive_gun(recipe.output.weapon)
	else:
		inventory.receive(recipe.output, recipe.output_quantity)
	crafting_finished.emit(recipe)
	_craft_count -= 1
	if _craft_count <= 0:
		_craft_recipe = null
		_craft_left = 0.0
		return
	if craft_refusal_reason(recipe) != "":
		# Out of materials for the rest of the queue
		_craft_recipe = null
		_craft_count = 0
		_craft_left = 0.0
		crafting_cancelled.emit(recipe)
		return
	_craft_left = recipe.craft_time
	crafting_started.emit(recipe, recipe.craft_time)


# ---------------------------------------------------------------- walking

func _simulate_walking(frame: InputFrame, delta: float) -> void:
	var on_floor := is_on_floor()
	if not on_floor:
		velocity.y -= _gravity * delta
	elif frame.jump and not is_crouching:
		velocity.y = jump_velocity
		on_floor = false
		jumped.emit()

	# Horizontal movement relative to where the body faces
	var wish := global_basis * Vector3(frame.move.x, 0.0, frame.move.y)
	wish.y = 0.0
	wish = wish.limit_length(1.0)
	var target := wish * _target_speed(frame)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if on_floor:
		var rate := ground_acceleration if target.length() > 0.01 else ground_deceleration
		horizontal = horizontal.lerp(target, 1.0 - exp(-rate * delta))
	elif target.length() > 0.01:
		horizontal = horizontal.lerp(target, 1.0 - exp(-air_acceleration * delta))
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	var was_on_floor := is_on_floor()
	var impact_speed := -velocity.y
	move_and_slide()
	if not was_on_floor and is_on_floor():
		landed.emit(impact_speed)
	if is_on_floor() and global_position.y > kill_plane_y + 5.0 and _ladder_free():
		last_safe_position = global_position


# ---------------------------------------------------------------- aiming

func _ads_zoom() -> float:
	return weapon.definition.ads_zoom if weapon != null else 1.0


func _update_aim(frame: InputFrame, delta: float) -> void:
	var can_aim := frame.aim and weapon != null and not weapon.definition.melee and ladder == null \
		and not is_using_item() and not weapon.is_reloading and not is_switching_weapon()
	var ads_time := weapon.definition.ads_time if weapon != null else 0.2
	aim_amount = move_toward(aim_amount, 1.0 if can_aim else 0.0, delta / maxf(ads_time, 0.01))
	if can_aim != is_aiming:
		is_aiming = can_aim
		aim_changed.emit(is_aiming)
	var eased := aim_amount * aim_amount * (3.0 - 2.0 * aim_amount)
	# Sprinting widens the view a little (eases in and out)
	var sprinting := movement_state == MovementState.SPRINTING
	_sprint_amount = move_toward(_sprint_amount, 1.0 if sprinting else 0.0, delta * 4.0)
	if sprinting:
		sprint_seconds += delta
	camera.fov = lerpf(_base_fov, _base_fov / _ads_zoom(), eased) + sprint_fov_kick * _sprint_amount * (1.0 - eased)


# ---------------------------------------------------------------- ladders

## Attaches to a ladder the player is moving into: towards it from in front,
## or off the top edge towards it.
func _try_grab_ladder(frame: InputFrame) -> void:
	if _ladder_cooldown > 0.0 or frame.move.length() < 0.3:
		return
	var wish := global_basis * Vector3(frame.move.x, 0.0, frame.move.y)
	wish.y = 0.0
	wish = wish.normalized()
	for node in get_tree().get_nodes_in_group("ladders"):
		var l := node as Ladder
		if l == null or not l.is_in_reach(global_position):
			continue
		var out := l.get_outward()
		var at_top := global_position.y >= l.get_top_y() - 0.3
		if (at_top and wish.dot(out) > 0.5) or (not at_top and wish.dot(-out) > 0.5):
			_grab_ladder(l)
			return


func _grab_ladder(l: Ladder) -> void:
	cancel_item_use()
	ladder = l
	velocity = Vector3.ZERO
	_climb_distance = 0.0
	ladder_grabbed.emit(l)


func _release_ladder() -> void:
	ladder = null
	_ladder_cooldown = ladder_regrab_delay
	ladder_released.emit()


func _simulate_ladder(frame: InputFrame, delta: float) -> void:
	var l := ladder
	var out := l.get_outward()
	var top := l.get_top_y()

	if frame.jump:
		_release_ladder()
		velocity = out * ladder_jump_off_speed + Vector3.UP * 2.0
		jumped.emit()
		move_and_slide()
		return

	# W climbs up when facing the ladder, down with your back to it (stepping
	# off the top) or when looking well down. S is the reverse.
	var facing := -global_basis.z
	facing.y = 0.0
	facing = facing.normalized()
	var direction := 1.0
	if facing.dot(-out) < -0.2 or head.rotation.x < -deg_to_rad(ladder_look_down_degrees):
		direction = -1.0
	var climb := -frame.move.y * direction * climb_speed

	# Keep the body on the climbing line in front of the ladder
	var error := l.get_climb_point(global_position.y) - global_position
	error.y = 0.0
	var horizontal := (error * 10.0).limit_length(4.0)
	if error.length() > 0.2:
		climb = 0.0  # still moving onto the ladder (e.g. from the top)

	# Over the top: step forward onto the floor
	if climb > 0.0 and global_position.y >= top + 0.05:
		_release_ladder()
		velocity = -out * 3.0 + Vector3.UP * 1.0
		move_and_slide()
		return

	velocity = Vector3(horizontal.x, climb, horizontal.z)
	move_and_slide()

	# Reached the ground while climbing down
	if climb < 0.0 and is_on_floor():
		_release_ladder()
		return

	_climb_distance += absf(get_real_velocity().y) * delta
	if _climb_distance >= ladder_step_distance:
		_climb_distance = 0.0
		ladder_step.emit()


# ---------------------------------------------------------------- internals

func _simulate_dead(frame: InputFrame, delta: float) -> void:
	# The body still falls and slides to a stop, but ignores all other input.
	if not is_on_floor():
		velocity.y -= _gravity * delta
	velocity.x = move_toward(velocity.x, 0.0, ground_deceleration * delta)
	velocity.z = move_toward(velocity.z, 0.0, ground_deceleration * delta)
	move_and_slide()
	if frame.jump:
		respawn_requested.emit()


func _on_landed(impact_speed: float) -> void:
	var damage := fall_damage_for_speed(impact_speed)
	if damage > 0.0:
		var info := DamageInfo.create(damage, DamageInfo.Type.FALL)
		info.direction = Vector3.DOWN
		health.apply_damage(info)


func _on_health_died(info: DamageInfo) -> void:
	if vehicle != null:
		leave_vehicle(true)
	cancel_item_use()
	close_container()
	cancel_crafting()
	close_station()
	if ladder != null:
		_release_ladder()
	aim_amount = 0.0
	is_aiming = false
	camera.fov = _base_fov
	movement_state = MovementState.DEAD
	movement_state_changed.emit(movement_state)
	if weapon != null:
		weapon.visible = false
		weapon.cancel_reload()
	# Death camera: drop towards the ground and roll onto one side
	if _death_tween != null:
		_death_tween.kill()
	_death_tween = create_tween().set_parallel()
	_death_tween.tween_property(head, "position:y", 0.35, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_death_tween.tween_property(head, "rotation:z", deg_to_rad(70.0), 0.7)
	_death_tween.tween_property(head, "rotation:x", deg_to_rad(-20.0), 0.7)
	died.emit(info)


func _apply_look(look: Vector2) -> void:
	rotate_y(-look.x)
	var limit := deg_to_rad(max_pitch_degrees)
	head.rotation.x = clampf(head.rotation.x - look.y, -limit, limit)


func _target_speed(frame: InputFrame) -> float:
	var speed := walk_speed
	if is_crouching:
		speed = crouch_speed
	elif frame.sprint and frame.move.y < -0.3 and not frame.fire and not is_aiming and not is_using_item() and hunger.can_sprint():
		# Sprint only while moving mostly forward, not while aiming (nor hungry)
		return sprint_speed
	speed *= hunger.speed_multiplier() * armour.speed()
	if is_using_item():
		speed *= use_move_multiplier
	if weapon != null:
		speed *= lerpf(1.0, weapon.definition.ads_move_multiplier, aim_amount)
	return speed


func _spread_multiplier() -> float:
	match movement_state:
		MovementState.CROUCHING:
			return spread_crouching
		MovementState.WALKING, MovementState.SPRINTING:
			return spread_walking
		MovementState.AIRBORNE:
			return spread_airborne
	return spread_idle


func _update_stance(wants_crouch: bool, delta: float) -> void:
	var crouch := wants_crouch
	if not crouch and is_crouching and _is_head_blocked():
		crouch = true  # can't stand up under a low ceiling
	if crouch != is_crouching:
		is_crouching = crouch
		stance_changed.emit(is_crouching)

	var target_height := crouch_height if is_crouching else stand_height
	_current_height = lerpf(_current_height, target_height, 1.0 - exp(-stance_transition_speed * delta))
	if absf(_current_height - target_height) < 0.002:
		_current_height = target_height
	_apply_height(_current_height)


func _apply_height(height: float) -> void:
	var capsule := collision_shape.shape as CapsuleShape3D
	capsule.height = height
	collision_shape.position.y = height / 2.0
	head.position.y = height - eye_offset


func _is_head_blocked() -> bool:
	head_clearance.force_shapecast_update()
	return head_clearance.is_colliding()


func _update_movement_state() -> void:
	var state: MovementState
	var speed := get_horizontal_speed()
	if ladder != null:
		state = MovementState.CLIMBING
	elif not is_on_floor():
		state = MovementState.AIRBORNE
	elif is_crouching:
		state = MovementState.CROUCHING
	elif speed < 0.2:
		state = MovementState.IDLE
	elif speed > walk_speed + 0.5:
		state = MovementState.SPRINTING
	else:
		state = MovementState.WALKING
	if state != movement_state:
		movement_state = state
		movement_state_changed.emit(state)


func _update_head_bob(delta: float) -> void:
	var target := Vector3.ZERO
	var speed := get_horizontal_speed()
	if head_bob_enabled and is_on_floor() and speed > 0.2:
		_bob_distance += speed * delta
		var phase := _bob_distance / head_bob_stride * TAU
		var amplitude := head_bob_amplitude * clampf(speed / walk_speed, 0.0, 1.5)
		target = Vector3(sin(phase) * amplitude * 0.6, absf(sin(phase)) * amplitude, 0.0)
	camera.position = camera.position.lerp(target, 1.0 - exp(-12.0 * delta))
