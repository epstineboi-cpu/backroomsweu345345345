extends CanvasLayer

## In-game HUD: a Talk (push-to-talk) button and a Pause button.
## The pause behaviour is the key part:
##   - SOLO: opening the pause menu also pauses the SceneTree (safe to freeze).
##   - MULTIPLAYER: the world KEEPS RUNNING (you can't freeze other players), so
##     we only show a non-blocking overlay; the player can open settings or leave.
## Desktop: Esc toggles pause, hold V to talk.

@onready var pause_overlay: Control = $PauseOverlay

func _ready() -> void:
	pause_overlay.visible = false
	# The overlay must keep processing even if the tree is paused (solo case).
	process_mode = Node.PROCESS_MODE_ALWAYS

func _exit_tree() -> void:
	get_tree().paused = false

func _is_multiplayer() -> bool:
	var net := get_node_or_null("/root/Net")
	return net != null and net.is_online()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if pause_overlay.visible:
			_on_resume_pressed()
		else:
			_on_pause_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("talk"):
		_on_talk_button_down()
	elif event.is_action_released("talk"):
		_on_talk_button_up()

func _on_talk_button_down() -> void:
	var vc := get_node_or_null("/root/VoiceChat")
	if vc:
		vc.set_enabled(true)

func _on_talk_button_up() -> void:
	var vc := get_node_or_null("/root/VoiceChat")
	if vc:
		vc.set_enabled(false)

func _on_pause_pressed() -> void:
	pause_overlay.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # so the menu can be clicked
	_set_local_player_input(true)
	# Only freeze the whole game in SOLO. In multiplayer we must NOT pause the
	# tree, so the match continues while this overlay is open.
	if not _is_multiplayer():
		get_tree().paused = true

func _on_resume_pressed() -> void:
	pause_overlay.visible = false
	get_tree().paused = false
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_local_player_input(false)

func _on_settings_pressed() -> void:
	$PauseOverlay/SettingsPanel.visible = not $PauseOverlay/SettingsPanel.visible

func _on_leave_pressed() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var net := get_node_or_null("/root/Net")
	if net:
		net.disconnect_game()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _on_volume_changed(value: float) -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(value, 0.0001, 1.0)))

func _set_local_player_input(paused: bool) -> void:
	# Stop the local player from moving/looking while the menu is up, without
	# pausing the rest of the world in multiplayer.
	for p in get_tree().get_nodes_in_group("players"):
		if p.has_method("is_local_authority") and p.is_local_authority():
			if p.has_method("set_input_paused"):
				p.set_input_paused(paused)
