extends Control

## Lobby: host a game (shows generated PIN + your LAN IP) or join by entering a
## 4-digit PIN and the host's IP. Only the host can start the match.

@onready var pin_display: Label = $VBox/HostRow/PinDisplay
@onready var pin_entry: LineEdit = $VBox/JoinRow/PinEntry
@onready var ip_entry: LineEdit = $VBox/JoinRow/IpEntry
@onready var player_list: ItemList = $VBox/PlayerList
@onready var start_button: Button = $VBox/StartButton
@onready var info_label: Label = $VBox/InfoLabel

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var net := get_node_or_null("/root/Net")
	if net:
		net.player_list_changed.connect(_refresh_players)
		net.connection_succeeded.connect(_on_connection_succeeded)
		net.connection_failed.connect(_on_connection_failed)
	start_button.disabled = true
	info_label.text = ""
	_refresh_players()

func _player_name() -> String:
	var acc := get_node_or_null("/root/Account")
	if acc and acc.is_logged_in():
		return acc.current_user
	return "Player%d" % (randi() % 1000)

func _on_host_pressed() -> void:
	var net := get_node_or_null("/root/Net")
	if net == null:
		return
	var pin: String = net.host_game(_player_name())
	if pin == "":
		pin_display.text = "Could not host"
		return
	pin_display.text = "PIN: %s" % pin
	var ips: PackedStringArray = net.get_local_ips()
	info_label.text = "Friends join with your IP: %s" % (", ".join(ips) if not ips.is_empty() else "(no network found)")
	start_button.disabled = false  # host can start

func _on_join_pressed() -> void:
	var net := get_node_or_null("/root/Net")
	if net == null:
		return
	var pin := pin_entry.text.strip_edges()
	var ip := ip_entry.text.strip_edges()
	if pin.length() != 4 or not pin.is_valid_int():
		pin_display.text = "Enter a 4-digit PIN"
		return
	if not ip.is_valid_ip_address():
		pin_display.text = "Enter the host's IP"
		return
	start_button.disabled = true
	net.join_game(_player_name(), pin, ip)
	pin_display.text = "Joining %s..." % pin

func _on_connection_succeeded() -> void:
	pin_display.text = "Connected - waiting for host"
	info_label.text = ""

func _on_connection_failed() -> void:
	pin_display.text = "Join failed"

func _refresh_players() -> void:
	var net := get_node_or_null("/root/Net")
	if net == null:
		return
	player_list.clear()
	for peer_id in net.players.keys():
		var info: Dictionary = net.players[peer_id]
		player_list.add_item("%s (%d)" % [info.get("name", "?"), peer_id])

func _on_start_pressed() -> void:
	var net := get_node_or_null("/root/Net")
	var ld := get_node_or_null("/root/LevelData")
	if net == null or not net.is_host():
		return
	net.start_match(ld.current_index if ld else 0)

func _on_back_pressed() -> void:
	var net := get_node_or_null("/root/Net")
	if net:
		net.disconnect_game()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
