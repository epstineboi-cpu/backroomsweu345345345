extends CharacterBody3D

## First-person player controller with touch (mobile) and keyboard/mouse (desktop).
## Multiplayer-aware: only the authority peer controls/moves its own player.
## Remote players show a hazmat figure, a nametag, and a 3D voice source.

@export var move_speed: float = 4.0
@export var look_sensitivity: float = 0.0025
@export var touch_look_sensitivity: float = 0.004
@export var gravity: float = 9.8
@export var footstep_interval: float = 0.5

@onready var camera: Camera3D = $Camera3D

var peer_id: int = 1
var player_name: String = "Player"

var _look_rotation: Vector2 = Vector2.ZERO
var _look_touch_index: int = -1
var _move_touch_index: int = -1
var _move_touch_start: Vector2 = Vector2.ZERO
var _move_vector: Vector2 = Vector2.ZERO
var _paused_input: bool = false
var _figure: Node3D = null
var _nametag: Label3D = null
var _step_timer: float = 0.0

# Synced across the network for remote players.
var _net_position: Vector3 = Vector3.ZERO
var _net_rotation_y: float = 0.0
var _remote_moving: bool = false

func get_peer_id() -> int:
	return peer_id

func _in_multiplayer() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer)

func is_local_authority() -> bool:
	return not _in_multiplayer() or peer_id == multiplayer.get_unique_id()

func setup(p_peer_id: int, p_name: String) -> void:
	peer_id = p_peer_id
	player_name = p_name

func _ready() -> void:
	add_to_group("players")
	var local := is_local_authority()

	# Hazmat figure for the body. Hidden for the local player (first person).
	var hz := load("res://scripts/HazmatFigure.gd")
	if hz:
		_figure = Node3D.new()
		_figure.set_script(hz)
		_figure.visible = not local
		add_child(_figure)

	# Nametag above remote players' heads.
	if not local:
		_nametag = Label3D.new()
		_nametag.set_script(load("res://scripts/Nametag.gd"))
		_nametag.position = Vector3(0, 2.1, 0)
		add_child(_nametag)
		if _nametag.has_method("set_player_name"):
			_nametag.set_player_name(player_name)

	_net_position = position
	_net_rotation_y = rotation.y
	camera.current = local
	if local:
		if not DisplayServer.is_touchscreen_available():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		# Remote players get a 3D voice source so we hear them by proximity.
		var vc := get_node_or_null("/root/VoiceChat")
		if vc and vc.has_method("register_voice_source"):
			vc.register_voice_source(peer_id, self)

func _exit_tree() -> void:
	if is_local_authority():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func set_input_paused(paused: bool) -> void:
	_paused_input = paused
	if paused:
		_move_touch_index = -1
		_look_touch_index = -1
		_move_vector = Vector2.ZERO

func on_caught() -> void:
	# Called by the monster AI (which only runs on the host in multiplayer).
	if is_local_authority():
		_respawn()
	elif _in_multiplayer() and multiplayer.is_server():
		_caught_remote.rpc_id(peer_id)

@rpc("authority", "call_remote", "reliable")
func _caught_remote() -> void:
	if is_local_authority():
		_respawn()

func _respawn() -> void:
	var acc := get_node_or_null("/root/Account")
	if acc and acc.is_logged_in():
		acc.set_progress("deaths", int(acc.current_data.get("deaths", 0)) + 1)
	global_position = Vector3(0, 1, 0)
	velocity = Vector3.ZERO

func _unhandled_input(event: InputEvent) -> void:
	if not is_local_authority() or _paused_input:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_look(event.relative * look_sensitivity)
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < get_viewport().get_visible_rect().size.x * 0.5:
				_move_touch_index = event.index
				_move_touch_start = event.position
			else:
				_look_touch_index = event.index
		else:
			if event.index == _move_touch_index:
				_move_touch_index = -1
				_move_vector = Vector2.ZERO
			elif event.index == _look_touch_index:
				_look_touch_index = -1
	if event is InputEventScreenDrag:
		if event.index == _move_touch_index:
			_move_vector = (event.position - _move_touch_start).limit_length(80.0) / 80.0
		elif event.index == _look_touch_index:
			_apply_look(event.relative * touch_look_sensitivity)

func _apply_look(delta_look: Vector2) -> void:
	_look_rotation.x -= delta_look.y
	_look_rotation.x = clampf(_look_rotation.x, -1.4, 1.4)
	_look_rotation.y -= delta_look.x
	rotation.y = _look_rotation.y
	camera.rotation.x = _look_rotation.x

func _physics_process(delta: float) -> void:
	if not is_local_authority():
		# Remote players: smoothly follow the synced transform.
		var t := clampf(delta * 12.0, 0.0, 1.0)
		global_position = global_position.lerp(_net_position, t)
		rotation.y = lerp_angle(rotation.y, _net_rotation_y, t)
		_update_figure_anim(_remote_moving)
		return

	var input_dir := Vector2.ZERO
	if not _paused_input:
		# Keyboard if any key is held, otherwise the touch stick.
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if input_dir == Vector2.ZERO:
			input_dir = _move_vector

	var direction: Vector3 = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction != Vector3.ZERO:
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0, move_speed)
		velocity.z = move_toward(velocity.z, 0, move_speed)

	if not is_on_floor():
		velocity.y -= gravity * delta

	move_and_slide()
	var moving := direction != Vector3.ZERO
	_update_figure_anim(moving)
	_do_footsteps(moving, delta)

	# Broadcast our transform to the other peers.
	if _in_multiplayer():
		_sync_transform.rpc(global_position, rotation.y, input_dir.length())

func _do_footsteps(moving: bool, delta: float) -> void:
	if not moving or not is_on_floor():
		_step_timer = 0.0
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = footstep_interval
		var am := get_node_or_null("/root/AudioManager")
		if am:
			am.play_footstep()

func _update_figure_anim(moving: bool) -> void:
	if _figure and _figure.has_method("set_moving"):
		_figure.set_moving(moving)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _sync_transform(pos: Vector3, rot_y: float, move_amount: float) -> void:
	# Only accept updates from the peer that owns this player.
	if multiplayer.get_remote_sender_id() != peer_id:
		return
	_net_position = pos
	_net_rotation_y = rot_y
	_remote_moving = move_amount > 0.05
