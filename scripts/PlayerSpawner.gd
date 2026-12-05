extends Node3D

## Spawns a Player instance for every connected peer (or a single local player in
## solo play). Child of Main. Every peer must name the nodes identically (the
## peer id) so RPC node paths match across the network.

const PLAYER_SCENE := "res://scenes/Player.tscn"

func _ready() -> void:
	var net := get_node_or_null("/root/Net")
	if net == null or net.players.is_empty():
		_spawn_player(1, _local_name(), 0)
		return
	var i := 0
	for peer_id in net.players.keys():
		var info: Dictionary = net.players[peer_id]
		_spawn_player(peer_id, info.get("name", "Player"), i)
		i += 1
	net.player_list_changed.connect(_remove_departed)

func _local_name() -> String:
	var acc := get_node_or_null("/root/Account")
	if acc and acc.is_logged_in():
		return acc.current_user
	return "Player"

func _spawn_player(peer_id: int, pname: String, index: int = 0) -> void:
	var scene := load(PLAYER_SCENE) as PackedScene
	if scene == null:
		push_error("PlayerSpawner: missing %s" % PLAYER_SCENE)
		return
	var p := scene.instantiate()
	p.name = str(peer_id)
	if p.has_method("setup"):
		p.setup(peer_id, pname)
	# Spread spawns so players don't stack on each other. Position is set before
	# add_child so Player._ready sees the real spawn point.
	var angle := index * 1.2
	p.position = Vector3(cos(angle) * 2.0, 1.0, sin(angle) * 2.0)
	add_child(p)

func _remove_departed() -> void:
	var net := get_node_or_null("/root/Net")
	if net == null:
		return
	for child in get_children():
		if str(child.name).is_valid_int() and not net.players.has(int(str(child.name))):
			child.queue_free()
