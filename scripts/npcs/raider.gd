class_name Raider
extends CharacterBody3D
## Melee raider: wanders near home, spots players by sight (range + view
## cone + line of sight) or by hearing gunshots, paths to them over the
## navigation mesh and attacks with a telegraphed swing.
##
## States:
##   IDLE    standing around for a few seconds
##   WANDER  walking to a random point near home
##   CHASE   running at a known target
##   ATTACK  wind-up, strike, recovery (can be dodged during the wind-up)
##   SEARCH  going to the last known / heard position and looking around
##   DEAD    fallen; despawns after a while
##
## Raids (Increment 20): a raider sent by a settlement's raid (join_raid)
## jogs in to the settlement's stores, hacking through fences in the way,
## fights any settler it sees (they go down wounded, not dead), grabs what it
## can carry and runs back out. Killed, it drops what it took.
##
## AUTHORITY: AI, perception and damage run only where the game state lives
## (single-player, or the co-op host). Clients will just replicate transform,
## state and health.
##
## Scene: res://scenes/enemies/raider.tscn

signal state_changed(state: State)
signal attacked(target: Node3D, hit: bool)
signal killed(raider: Raider)

enum State { IDLE, WANDER, CHASE, ATTACK, SEARCH, DEAD }

## Name used in kill messages ("Killed by Raider").
@export var display_name := "Raider"

@export_group("Movement")
@export var walk_speed := 1.8
@export var run_speed := 5.0
@export var acceleration := 10.0
@export var turn_speed := 8.0
@export var wander_radius := 12.0
@export var idle_time_min := 2.0
@export var idle_time_max := 5.0

@export_group("Senses")
@export var sight_range := 30.0
@export_range(10.0, 360.0) var sight_fov_degrees := 120.0
## Players closer than this are noticed even outside the view cone.
@export var proximity_range := 2.5
## Multiplies the radius of noises (gunshots) this raider can hear.
@export var hearing_multiplier := 1.0
## Seconds without seeing the target before giving up the chase and searching.
@export var lose_target_time := 4.0
@export var search_time := 6.0

@export_group("Melee")
@export var attack_range := 1.7
@export var attack_damage := 20.0
@export var attack_windup := 0.45
@export var attack_recovery := 0.8
## The strike only lands if the target is within this angle in front.
@export var attack_hit_angle_degrees := 70.0

@export_group("Armour")
## Share of bullets, blows and blasts its armour stops (Increment 26: the mid
## zone's Scorch Marauders wear scrap plate). 0 = none.
@export_range(0.0, 0.6) var armour := 0.0

@export_group("Death")
@export var despawn_time := 30.0
## Items this raider may drop when killed (one is chosen at random).
@export var drop_items: Array[ItemDefinition] = []
@export_range(0.0, 1.0) var drop_chance := 0.6
## Quantity range for non-ammo drops; ammo drops 10-20 rounds.
@export var drop_min := 1
@export var drop_max := 3

@export_group("Audio")
## Metres between footstep sounds while moving.
@export var step_length := 0.8

var state: State = State.IDLE
## Wander area centre. Set by the spawner; defaults to the starting position.
var home_position := Vector3.INF
## A player, or a settler during a raid.
var target: Node3D = null
var last_known_position := Vector3.ZERO

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _state_time := 0.0
var _state_duration := 0.0
var _time_since_seen := 999.0
var _sense_timer := 0.0
var _repath_timer := 0.0
var _move_goal := Vector3.ZERO
var _attack_cooldown := 0.0
var _strike_done := false
var _search_running := false
var _rng := RandomNumberGenerator.new()
## Construction (Increment 13): a structure in the way that we're hacking at,
## and how long we've been stuck trying to reach the target.
var break_target: Structure = null
var _stuck_time := 0.0
## Spike traps slow raiders down while they wade through (slow_down).
var _slow_factor := 1.0
var _slow_time := 0.0
## The person (29): a HumanBody, animated by _animate.
var body: HumanBody
var _act := 0.0

@onready var health: HealthComponent = %HealthComponent
@onready var agent: NavigationAgent3D = %NavAgent
@onready var eyes: Marker3D = %Eyes
@onready var visual: Node3D = %Visual
@onready var alert_label: Label3D = %AlertLabel
# Optional sound players
@onready var _alert_sound: AudioStreamPlayer3D = get_node_or_null("%AlertSound")
@onready var _pain_sound: AudioStreamPlayer3D = get_node_or_null("%PainSound")
@onready var _death_sound: AudioStreamPlayer3D = get_node_or_null("%DeathSound")
@onready var _swing_sound: AudioStreamPlayer3D = get_node_or_null("%SwingSound")
@onready var _hit_sound: AudioStreamPlayer3D = get_node_or_null("%HitSound")
@onready var _footstep_sound: AudioStreamPlayer3D = get_node_or_null("%FootstepSound")

var _step_distance := 0.0

enum RaidPhase { NONE, APPROACH, LOOT, FLEE }
## The settlement this raider is raiding (or null), and how far along.
var raid: Settlement = null
var raid_phase: RaidPhase = RaidPhase.NONE
var raid_exit := Vector3.ZERO
## What it's carrying off: item id -> count.
var carried := {}
## Snagged on a door frame or another raider: a step aside.
var _unstick_left := 0.0
var _unstick_dir := Vector3.ZERO


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("noise_listeners")
	_rng.randomize()
	# Follow the path's corners closely (22.1): turning for the next point
	# 0.8 m early cut them round a stair's newel post and into it
	agent.path_desired_distance = 0.45
	# The early zone's hills (37) are more navmesh than a path looks through by default
	agent.path_search_max_polygons = 0
	if home_position == Vector3.INF:
		home_position = global_position
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	if armour > 0.0:
		health.damage_modifier = armour_blocks
	alert_label.visible = false
	body = visual.get_node_or_null("Body") as HumanBody
	if body != null:
		body.pick_looks(_rng.randi())
		body.build()
	_enter(State.IDLE)


## What gets through its armour (falls, the storm and the like aren't stopped).
func armour_blocks(info: DamageInfo) -> float:
	if info.type in [DamageInfo.Type.BALLISTIC, DamageInfo.Type.MELEE, DamageInfo.Type.EXPLOSIVE]:
		return info.amount * (1.0 - armour)
	return info.amount


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	if state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		move_and_slide()
		_animate(delta)
		return

	_state_time += delta
	_attack_cooldown -= delta
	if _slow_time > 0.0:
		_slow_time -= delta
		if _slow_time <= 0.0:
			_slow_factor = 1.0
	_time_since_seen += delta
	_repath_timer -= delta
	_sense_timer -= delta
	if _sense_timer <= 0.0:
		_sense_timer = 0.1
		_update_perception()

	match state:
		State.IDLE:
			if raid != null:
				_process_raid(delta)
			else:
				_brake(delta)
				if _state_time >= _state_duration:
					_enter(State.WANDER)
		State.WANDER:
			if raid != null:
				_process_raid(delta)
			elif _move_to(_move_goal, walk_speed, delta) or _state_time > 20.0:
				_enter(State.IDLE)
		State.CHASE:
			_process_chase(delta)
		State.ATTACK:
			_process_attack(delta)
		State.SEARCH:
			_process_search(delta)

	move_and_slide()
	NpcStep.step_up(self)
	_update_footsteps(delta)
	_animate(delta)


# ---------------------------------------------------------------- public

func is_dead() -> bool:
	return state == State.DEAD


func get_state_name() -> String:
	return State.keys()[state]


## Joins `s`'s raid: in to its stores, then back out to `exit_point`.
func join_raid(s: Settlement, exit_point: Vector3) -> void:
	raid = s
	raid_phase = RaidPhase.APPROACH
	raid_exit = exit_point
	home_position = exit_point
	_enter(State.IDLE)


## Alive, and not down: something to fight.
static func is_alive_target(t: Node3D) -> bool:
	if t == null or not is_instance_valid(t) or not t.is_inside_tree():
		return false
	if t.has_method("is_down") and bool(t.call("is_down")):
		return false
	return t.has_method("is_dead") and not bool(t.call("is_dead"))


## Where to look at `t` (a player's head, a settler's eyes).
static func aim_point(t: Node3D) -> Vector3:
	if t is PlayerController:
		return (t as PlayerController).head.global_position
	if t is Settler:
		return (t as Settler).eyes.global_position
	return t.global_position + Vector3.UP * 1.5


## Starts chasing `player` immediately (used when hit, or by scripted events).
func alert_to(player: PlayerController) -> void:
	if is_dead() or player == null or player.is_dead():
		return
	var was_calm := state in [State.IDLE, State.WANDER, State.SEARCH]
	target = player
	last_known_position = player.global_position
	_time_since_seen = 0.0
	if state != State.ATTACK and state != State.CHASE:
		_enter(State.CHASE)
	if was_calm:
		_show_alert()


## Called (via the "noise_listeners" group) when something makes a noise,
## e.g. a gunshot. Calm raiders run to investigate.
func hear_noise(origin: Vector3, radius: float, _source: Node) -> void:
	if is_dead() or state == State.CHASE or state == State.ATTACK:
		return
	if global_position.distance_to(origin) > radius * hearing_multiplier:
		return
	last_known_position = origin
	_search_running = true
	_enter(State.SEARCH)
	_show_alert()


## True if this raider can currently see `player` (or a settler).
func can_see(player: Node3D) -> bool:
	if not is_alive_target(player):
		return false
	var target_point := aim_point(player)
	var to_target := target_point - eyes.global_position
	var distance := to_target.length()
	if distance > sight_range:
		return false
	if distance > proximity_range:
		var forward := -global_basis.z
		var flat := Vector3(to_target.x, 0.0, to_target.z)
		if flat.length() > 0.01 and rad_to_deg(forward.angle_to(flat)) > sight_fov_degrees / 2.0:
			return false
	var query := PhysicsRayQueryParameters3D.create(eyes.global_position, target_point,
		PhysicsLayers.WORLD_SOLID, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


# ---------------------------------------------------------------- states

func _enter(new_state: State) -> void:
	state = new_state
	_state_time = 0.0
	_strike_done = false
	match new_state:
		State.IDLE:
			_state_duration = _rng.randf_range(idle_time_min, idle_time_max)
			target = target if is_alive_target(target) else null
		State.WANDER:
			_move_goal = _pick_wander_point()
		State.ATTACK:
			_play_windup()
		State.SEARCH:
			_move_goal = last_known_position
	state_changed.emit(new_state)


func _process_chase(delta: float) -> void:
	if not is_alive_target(target):
		target = null
		_enter(State.IDLE)
		return
	if break_target != null and (not is_instance_valid(break_target) or break_target.is_queued_for_deletion()):
		break_target = null
	# Hacking through a wall: we know they're behind it, so keep at it
	if _time_since_seen > lose_target_time and break_target == null:
		# Keep hunting: run to where the target was last seen
		_search_running = true
		_enter(State.SEARCH)
		return
	var goal := target.global_position if _time_since_seen < 0.5 else last_known_position
	var distance := global_position.distance_to(target.global_position)
	if distance <= attack_range and _time_since_seen < 0.5:
		_brake(delta)
		_face(target.global_position - global_position, delta)
		if _attack_cooldown <= 0.0:
			break_target = null
			_enter(State.ATTACK)
		return
	if break_target != null:
		if _time_since_seen < 0.5 and agent.is_target_reachable():
			break_target = null  # a way round opened up (gate, broken wall)
		else:
			# Stick with the structure we're breaking until it gives
			if _distance_to_structure(break_target) <= attack_range + 0.4:
				_brake(delta)
				_face(break_target.global_position - global_position, delta)
				if _attack_cooldown <= 0.0:
					_enter(State.ATTACK)
			else:
				_move_to(break_target.global_position, run_speed, delta)
			return
	_move_to(goal, run_speed, delta)
	# Walled out? Hack through whatever structure is in the way
	# (how fast we actually moved last tick, not how fast we're trying to)
	var moved := get_real_velocity()
	var horizontal := Vector2(moved.x, moved.z).length()
	_stuck_time = _stuck_time + delta if horizontal < 0.6 else 0.0
	if _stuck_time > 0.8 or (_state_time > 1.0 and not agent.is_target_reachable()):
		var blocker := _structure_in_way(goal)
		if blocker != null:
			break_target = blocker
			_stuck_time = 0.0
			if _attack_cooldown <= 0.0:
				_enter(State.ATTACK)


func _process_attack(delta: float) -> void:
	_brake(delta)
	if break_target != null and is_instance_valid(break_target):
		_face(break_target.global_position - global_position, delta)
	elif is_alive_target(target):
		_face(target.global_position - global_position, delta)
	if not _strike_done and _state_time >= attack_windup:
		_strike_done = true
		_strike()
	if _state_time >= attack_windup + attack_recovery:
		_attack_cooldown = 0.0
		if not is_alive_target(target):
			target = null
			_enter(State.IDLE)
		else:
			_enter(State.CHASE)


func _process_search(delta: float) -> void:
	var speed := run_speed if _search_running else walk_speed
	if _move_to(_move_goal, speed, delta):
		# Look around where we expected to find someone
		rotate_y(delta * 1.2)
	if _state_time > search_time + 8.0 or (_state_time > search_time and global_position.distance_to(_move_goal) < 2.0):
		_enter(State.WANDER)


func _strike() -> void:
	var hit := false
	if break_target != null:
		if is_instance_valid(break_target) and not break_target.is_queued_for_deletion() \
				and _distance_to_structure(break_target) <= attack_range + 0.6:
			break_target.apply_damage(attack_damage, self)
			hit = true
		if not is_instance_valid(break_target) or break_target.is_queued_for_deletion():
			break_target = null
		_play_strike()
		_play(_swing_sound)
		attacked.emit(target, hit)
		return
	if is_alive_target(target):
		var to_target := target.global_position - global_position
		var flat := Vector3(to_target.x, 0.0, to_target.z)
		var in_front := flat.length() < 0.01 or rad_to_deg((-global_basis.z).angle_to(flat)) <= attack_hit_angle_degrees
		if to_target.length() <= attack_range + 0.3 and in_front:
			var info := DamageInfo.create(attack_damage, DamageInfo.Type.MELEE, self)
			info.hit_position = target.global_position + Vector3.UP
			info.direction = flat.normalized()
			var h := HealthComponent.find_on(target)
			if h != null:
				h.apply_damage(info)
			hit = true
	_play_strike()
	_play(_swing_sound)
	attacked.emit(target, hit)


## The breakable structure between us and `goal` within reach, if any.
func _structure_in_way(goal: Vector3) -> Structure:
	var space := get_world_3d().direct_space_state
	var chest := global_position + Vector3.UP * 1.1
	var dirs: Array[Vector3] = []
	var to_goal := Vector3(goal.x - chest.x, 0.0, goal.z - chest.z)
	if to_goal.length() > 0.01:
		dirs.append(to_goal.normalized())
	var next := agent.get_next_path_position() - global_position
	next.y = 0.0
	if next.length() > 0.05:
		dirs.append(next.normalized())
	dirs.append(-global_basis.z)
	for dir in dirs:
		var q := PhysicsRayQueryParameters3D.create(chest, chest + dir * (attack_range + 1.0), PhysicsLayers.STRUCTURES, [get_rid()])
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var s := Structure.from_collider(hit["collider"])
		if s != null and s.is_breakable() and not s.is_queued_for_deletion():
			return s
	return null


func _distance_to_structure(s: Structure) -> float:
	var space := get_world_3d().direct_space_state
	var chest := global_position + Vector3.UP * 1.1
	var to := s.global_position + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(chest, to, PhysicsLayers.STRUCTURES, [get_rid()])
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and Structure.from_collider(hit["collider"]) == s:
		return chest.distance_to(hit["position"])
	return Vector2(to.x - chest.x, to.z - chest.z).length()


# ---------------------------------------------------------------- perception

func _update_perception() -> void:
	if target != null and not is_alive_target(target):
		target = null
	var best: Node3D = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group("players"):
		var player := node as PlayerController
		if player == null or not can_see(player):
			continue
		var d := global_position.distance_to(player.global_position)
		if d < best_distance:
			best = player
			best_distance = d
	# Raiding: settlers in sight are fair game too (players first)
	if best == null and raid != null:
		for node in get_tree().get_nodes_in_group("settlers"):
			var st := node as Settler
			if st == null or st.settlement != raid or not st.has_arrived() or not can_see(st):
				continue
			var d := global_position.distance_to(st.global_position)
			if d < best_distance:
				best = st
				best_distance = d
	if best == null:
		return
	if target is PlayerController and best is Settler and is_alive_target(target):
		return  # stay on the player
	var was_calm := state in [State.IDLE, State.WANDER, State.SEARCH]
	target = best
	last_known_position = best.global_position
	_time_since_seen = 0.0
	if was_calm:
		_enter(State.CHASE)
		_show_alert()


# ---------------------------------------------------------------- movement

## Walks toward `point` along the navigation mesh. Returns true on arrival.
## Moves at `factor` of normal speed for the next `duration` seconds (spike
## traps call this every tick a raider is in them).
func slow_down(factor: float, duration := 0.2) -> void:
	_slow_factor = minf(_slow_factor if _slow_time > 0.0 else 1.0, clampf(factor, 0.0, 1.0))
	_slow_time = maxf(_slow_time, duration)


func get_speed_factor() -> float:
	return _slow_factor if _slow_time > 0.0 else 1.0


func _move_to(point: Vector3, speed: float, delta: float) -> bool:
	speed *= get_speed_factor()
	if _repath_timer <= 0.0 or agent.target_position.distance_to(point) > 1.0:
		agent.target_position = point
		_repath_timer = 0.25
	var flat_distance := Vector2(point.x - global_position.x, point.z - global_position.z).length()
	if flat_distance <= agent.target_desired_distance:
		_brake(delta)
		return true
	var next := agent.get_next_path_position()
	var direction := next - global_position
	direction.y = 0.0
	if direction.length() < 0.05 and agent.is_navigation_finished():
		# No path yet (map still syncing) or right on a waypoint
		direction = Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
	direction = direction.normalized()
	var weight := 1.0 - exp(-acceleration * delta)
	velocity.x = lerpf(velocity.x, direction.x * speed, weight)
	velocity.z = lerpf(velocity.z, direction.z * speed, weight)
	_face(direction, delta)
	return false


func _brake(delta: float) -> void:
	var weight := 1.0 - exp(-acceleration * delta)
	velocity.x = lerpf(velocity.x, 0.0, weight)
	velocity.z = lerpf(velocity.z, 0.0, weight)


func _face(direction: Vector3, delta: float) -> void:
	direction.y = 0.0
	if direction.length() < 0.01:
		return
	var yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-turn_speed * delta))


func _pick_wander_point() -> Vector3:
	var map := get_world_3d().navigation_map
	for attempt in 6:
		var angle := _rng.randf() * TAU
		var radius := _rng.randf_range(2.0, wander_radius)
		var candidate := home_position + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		var on_mesh := NavigationServer3D.map_get_closest_point(map, candidate)
		# Skip points on roofs and wall tops
		if absf(on_mesh.y - home_position.y) < 0.6:
			return on_mesh
	return home_position


# ---------------------------------------------------------------- reactions

func _on_damaged(_amount: float, info: DamageInfo) -> void:
	if is_dead():
		return
	_play(_hit_sound)
	if health.current_health > 0.0 and (_pain_sound == null or not _pain_sound.playing):
		_play(_pain_sound)
	# Flinch (unless mid-swing)
	if state != State.ATTACK and body != null and _act <= 0.0:
		body.play(&"Hit_Chest", 1.0, 0.05, true)
		_act = 0.3
	if info.source is PlayerController:
		alert_to(info.source as PlayerController)
	elif info.source is Settler and raid != null and is_alive_target(info.source as Node3D) and state != State.ATTACK:
		# A guard shooting at us: go for them (unless we're after a player)
		if not (target is PlayerController and is_alive_target(target)):
			target = info.source as Node3D
			last_known_position = target.global_position
			_time_since_seen = 0.0
			if state != State.CHASE:
				_enter(State.CHASE)


func _on_died(_info: DamageInfo) -> void:
	StoryProgress.on_raider_killed(self, _info)  # (34: orders and achievements)
	state = State.DEAD
	state_changed.emit(state)
	target = null
	alert_label.visible = false
	# Bullets and players pass through the body; it still rests on the ground
	collision_layer = 0
	collision_mask = PhysicsLayers.TERRAIN | PhysicsLayers.STRUCTURES
	remove_from_group("noise_listeners")
	_play(_death_sound)
	_drop_loot()
	_drop_carried()
	killed.emit(self)
	get_tree().create_timer(despawn_time).timeout.connect(queue_free)


func _show_alert() -> void:
	if not alert_label.visible:
		_play(_alert_sound)
	alert_label.visible = true
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if is_instance_valid(alert_label):
			alert_label.visible = false)


## The swing (29): the blade comes down at the end of the windup.
func _play_windup() -> void:
	if body == null:
		return
	var total := attack_windup + attack_recovery
	body.play(&"Sword_Attack", body.length_of(&"Sword_Attack") / maxf(total, 0.1), 0.08, true)
	_act = total


func _play_strike() -> void:
	pass


## Their body's animation for what they're doing (29).
func _animate(delta: float) -> void:
	if body == null or body.anim == null:
		return
	_act -= delta
	if state == State.DEAD:
		body.play(&"Death01", 1.0, 0.12, false, false)
		return
	if _act > 0.0:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed > 3.8:
		body.play(&"Sprint", clampf(speed / 5.5, 0.7, 1.4))
	elif speed > 2.2:
		body.play(&"Jog_Fwd", clampf(speed / 3.6, 0.7, 1.5))
	elif speed > 0.25:
		body.play(&"Walk", clampf(speed / 1.4, 0.6, 1.6))
	elif raid != null and raid_phase == RaidPhase.LOOT:
		body.play(&"PickUp_Table")
	elif state == State.CHASE or state == State.ATTACK:
		body.play(&"Sword_Idle", 1.0, 0.2, false, false)
	else:
		body.play(&"Idle")


func _play(player: AudioStreamPlayer3D) -> void:
	if player != null and player.is_inside_tree():
		player.play()


func _update_footsteps(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or speed < 0.5:
		return
	_step_distance += speed * delta
	if _step_distance >= step_length:
		_step_distance = 0.0
		_play(_footstep_sound)


# ---------------------------------------------------------------- raids

func _process_raid(delta: float) -> void:
	if not is_instance_valid(raid):
		raid = null
		return
	match raid_phase:
		RaidPhase.APPROACH:
			var goal := raid.raid_goal()
			if _break_through(goal, delta):
				return
			if _move_to(goal, run_speed * 0.7, delta):
				raid_phase = RaidPhase.LOOT
				_state_time = 0.0
		RaidPhase.LOOT:
			_brake(delta)
			if _state_time > 4.0:
				carried = raid.raid_steal(self)
				raid_phase = RaidPhase.FLEE
				_state_time = 0.0
		RaidPhase.FLEE:
			if _break_through(raid_exit, delta):
				return
			if _move_to(raid_exit, run_speed, delta) or Vector2(raid_exit.x - global_position.x, raid_exit.z - global_position.z).length() < 3.0:
				raid.raid_escaped(self)
				raid = null
				queue_free()


## Hacking through a fence (or anything built) that stops us reaching
## `goal`. True while busy with it.
func _break_through(goal: Vector3, delta: float) -> bool:
	if _unstick_left > 0.0:
		_unstick_left -= delta
		var weight := 1.0 - exp(-acceleration * delta)
		velocity.x = lerpf(velocity.x, _unstick_dir.x * walk_speed, weight)
		velocity.z = lerpf(velocity.z, _unstick_dir.z * walk_speed, weight)
		return true
	if break_target != null and (not is_instance_valid(break_target) or break_target.is_queued_for_deletion()):
		break_target = null
	if break_target != null:
		if _distance_to_structure(break_target) <= attack_range + 0.4:
			_brake(delta)
			_face(break_target.global_position - global_position, delta)
			if _attack_cooldown <= 0.0 and _state_time > 0.3:
				_enter(State.ATTACK)
		else:
			_move_to(break_target.global_position, run_speed, delta)
		return true
	var moved := get_real_velocity()
	_stuck_time = _stuck_time + delta if Vector2(moved.x, moved.z).length() < 0.6 and _state_time > 1.0 else 0.0
	if _stuck_time > 1.2:
		_stuck_time = 0.0
		var blocker := _structure_in_way(goal)
		if blocker != null:
			break_target = blocker
			return true
		# Not a wall: snagged on a corner or someone. Step aside and go on.
		var to := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z).normalized()
		_unstick_dir = (to.cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0) - to * 0.5).normalized()
		_unstick_left = 0.7
		_repath_timer = 0.0
		return true
	return false


## Killed while carrying loot: it falls where it dies.
func _drop_carried() -> void:
	if carried.is_empty():
		return
	var parent := get_parent() if get_parent() != null else get_tree().current_scene
	var i := 0
	for id: StringName in carried:
		var item := ItemDatabase.get_item(id)
		if item != null and int(carried[id]) > 0:
			var p := Pickup.spawn(parent, item, int(carried[id]), global_position + Vector3(0.5 * i, 0.3, 0.3))
			p.animate = true
			i += 1
	if raid != null and is_instance_valid(raid):
		raid.raid_recovered(carried)
	carried = {}


func _drop_loot() -> void:
	if drop_items.is_empty() or _rng.randf() > drop_chance:
		return
	var item: ItemDefinition = drop_items[_rng.randi() % drop_items.size()]
	if item == null:
		return
	var amount := _rng.randi_range(10, 20) if item.category == ItemDefinition.Category.AMMO \
		else _rng.randi_range(drop_min, drop_max)
	# Drop at the feet, on the ground
	var origin := global_position + Vector3(0, 0.5, 0)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 3.0, PhysicsLayers.WORLD_SOLID)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var at: Vector3 = hit["position"] if not hit.is_empty() else global_position
	var parent := get_parent() if get_parent() != null else get_tree().current_scene
	var pickup := Pickup.spawn(parent, item, amount, at)
	pickup.animate = true
