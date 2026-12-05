extends CharacterBody3D

## Adaptive monster AI.
##  - Patrols randomly until it detects a player within sight range.
##  - Chases the nearest visible player; attacks on contact.
##  - "Adaptive": tracks how often players escape and ramps speed / sight over
##    time so the entity gets harder the longer a session runs.
## In multiplayer only the HOST simulates the monster; other peers just follow
## the position the host broadcasts. Players must be in the "players" group.

@export var patrol_speed: float = 1.8
@export var chase_speed: float = 3.2
@export var sight_range: float = 14.0
@export var attack_range: float = 1.2
@export var gravity: float = 9.8

enum State { PATROL, CHASE }
var _state: int = State.PATROL
var _target: Node3D = null
var _patrol_point: Vector3 = Vector3.ZERO
var _repath_timer: float = 0.0
var _lure_cooldown: float = 0.0

# Adaptive difficulty
var _difficulty: float = 1.0
var _escapes: int = 0

# Replicated state on non-host peers.
var _net_position: Vector3 = Vector3.ZERO
var _net_rotation_y: float = 0.0

signal spotted_player(player: Node3D)
signal lost_player()

func _ready() -> void:
	_net_position = global_position
	_pick_patrol_point()

func _in_multiplayer() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer)

func _simulates_here() -> bool:
	return not _in_multiplayer() or multiplayer.is_server()

func register_escape() -> void:
	_escapes += 1
	_difficulty = minf(2.5, 1.0 + _escapes * 0.15)

func _current_sight() -> float:
	return sight_range * _difficulty

func _current_chase_speed() -> float:
	return chase_speed * _difficulty

func _pick_patrol_point() -> void:
	_patrol_point = global_position + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10))

func _find_visible_player() -> Node3D:
	var best: Node3D = null
	var best_dist := _current_sight()
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D):
			continue
		var d := global_position.distance_to(p.global_position)
		if d < best_dist and _has_line_of_sight(p):
			best = p
			best_dist = d
	return best

func _has_line_of_sight(target: Node3D) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.2
	var to := target.global_position + Vector3.UP * 1.2
	# The exclude list must hold RIDs, not nodes.
	var query := PhysicsRayQueryParameters3D.create(from, to, collision_mask, [get_rid()])
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	return hit.collider == target

func _face(dir: Vector3) -> void:
	if dir.length() > 0.01:
		look_at(global_position + dir, Vector3.UP)

func _physics_process(delta: float) -> void:
	if not _simulates_here():
		var t := clampf(delta * 10.0, 0.0, 1.0)
		global_position = global_position.lerp(_net_position, t)
		rotation.y = lerp_angle(rotation.y, _net_rotation_y, t)
		return

	_repath_timer -= delta
	_lure_cooldown -= delta
	if not is_on_floor():
		velocity.y -= gravity * delta

	match _state:
		State.PATROL:
			_do_patrol(delta)
			var seen := _find_visible_player()
			if seen:
				_target = seen
				_state = State.CHASE
				spotted_player.emit(seen)
		State.CHASE:
			_do_chase(delta)

	move_and_slide()
	if _in_multiplayer():
		_sync_monster.rpc(global_position, rotation.y)

func _do_patrol(_delta: float) -> void:
	if global_position.distance_to(_patrol_point) < 1.0 or _repath_timer <= 0.0:
		_pick_patrol_point()
		_repath_timer = 3.0
	var dir := (_patrol_point - global_position)
	dir.y = 0
	dir = dir.normalized()
	velocity.x = dir.x * patrol_speed
	velocity.z = dir.z * patrol_speed
	_face(dir)

func _do_chase(_delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		_state = State.PATROL
		_target = null
		lost_player.emit()
		return
	var d := global_position.distance_to(_target.global_position)
	if d > _current_sight() * 1.3:
		# Player escaped: the AI adapts and gets harder next time.
		register_escape()
		_target = null
		_state = State.PATROL
		lost_player.emit()
		return
	var dir := (_target.global_position - global_position)
	dir.y = 0
	dir = dir.normalized()
	velocity.x = dir.x * _current_chase_speed()
	velocity.z = dir.z * _current_chase_speed()
	_face(dir)

	# Voice-luring: when very close to a player, the AI can replay that
	# player's recent voice from here to lure OTHER players.
	if d <= 3.0:
		_try_voice_lure()

	if d <= attack_range and _target.has_method("on_caught"):
		_target.on_caught()

func _try_voice_lure() -> void:
	if _lure_cooldown > 0.0 or _target == null:
		return
	var vc := get_node_or_null("/root/VoiceChat")
	if vc and _target.has_method("get_peer_id"):
		vc.lure(_target.get_peer_id(), global_position)
		_lure_cooldown = 8.0

@rpc("authority", "call_remote", "unreliable_ordered")
func _sync_monster(pos: Vector3, rot_y: float) -> void:
	_net_position = pos
	_net_rotation_y = rot_y
