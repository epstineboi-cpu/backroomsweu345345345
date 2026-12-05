extends Node

## Autoload "Net": PIN-based LAN multiplayer using Godot's ENet high-level API.
##
## A host generates a random 4-digit PIN. The PIN maps to a UDP port. Joining
## players enter the PIN and the host's LAN IP (shown in the host's lobby).

const BASE_PORT: int = 24000
const MAX_PLAYERS: int = 8
const MAIN_MENU := "res://scenes/MainMenu.tscn"
const GAME_SCENE := "res://scenes/Main.tscn"

signal player_list_changed()
signal connection_failed()
signal connection_succeeded()

var pin: String = ""
var players: Dictionary = {}  # peer_id -> { "name": String }
var local_name: String = "Player"

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func is_online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer)

func is_host() -> bool:
	return is_online() and multiplayer.is_server()

func _pin_to_port(p: String) -> int:
	return BASE_PORT + (int(p) % 1000)

func generate_pin() -> String:
	pin = "%04d" % (randi() % 10000)
	return pin

## Private IPv4 addresses of this device, so the host can tell friends what to type.
func get_local_ips() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out

func host_game(player_name: String) -> String:
	disconnect_game()
	local_name = player_name
	generate_pin()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(_pin_to_port(pin), MAX_PLAYERS)
	if err != OK:
		push_error("Failed to host: %s" % err)
		pin = ""
		return ""
	multiplayer.multiplayer_peer = peer
	players[1] = { "name": local_name }
	player_list_changed.emit()
	return pin

func join_game(player_name: String, join_pin: String, host_ip: String) -> void:
	disconnect_game()
	local_name = player_name
	pin = join_pin
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(host_ip, _pin_to_port(join_pin))
	if err != OK:
		connection_failed.emit()
		return
	multiplayer.multiplayer_peer = peer

## Host only: tells every peer (including the host) to load the game scene.
func start_match(level_index: int) -> void:
	if not is_host():
		return
	multiplayer.multiplayer_peer.refuse_new_connections = true
	_begin_match.rpc(level_index)

@rpc("authority", "call_local", "reliable")
func _begin_match(level_index: int) -> void:
	var ld := get_node_or_null("/root/LevelData")
	if ld:
		ld.current_index = level_index  # don't save a joined level to the account
	get_tree().change_scene_to_file(GAME_SCENE)

func _on_connected_to_server() -> void:
	connection_succeeded.emit()
	_register_player.rpc_id(1, local_name)

func _on_connection_failed() -> void:
	disconnect_game()
	connection_failed.emit()

func _on_server_disconnected() -> void:
	disconnect_game()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MAIN_MENU)

func _on_peer_connected(_id: int) -> void:
	player_list_changed.emit()

func _on_peer_disconnected(id: int) -> void:
	players.erase(id)
	if multiplayer.is_server():
		_sync_players.rpc(players)
	player_list_changed.emit()

@rpc("any_peer", "reliable")
func _register_player(player_name: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	players[sender] = { "name": player_name.strip_edges().left(20) }
	_sync_players.rpc(players)
	player_list_changed.emit()

@rpc("authority", "reliable")
func _sync_players(all: Dictionary) -> void:
	players = all
	player_list_changed.emit()

func disconnect_game() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	players.clear()
	pin = ""
	player_list_changed.emit()
