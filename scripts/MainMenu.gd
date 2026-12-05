extends Control

## Main menu: Level picker / Play / Multiplayer / Settings / Logout / Quit.

@onready var level_picker: OptionButton = $VBox/LevelPicker

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var acc := get_node_or_null("/root/Account")
	if acc and has_node("VBox/WelcomeLabel") and acc.is_logged_in():
		$VBox/WelcomeLabel.text = "Signed in as %s" % acc.current_user
	var ld := get_node_or_null("/root/LevelData")
	if ld:
		# First visit after login: resume the level saved on the account.
		if acc and acc.is_logged_in() and ld.current_index == 0:
			ld.current_index = int(acc.current_data.get("level", 0))
		for lvl in ld.levels:
			level_picker.add_item("Level %d - %s" % [int(lvl.get("number", 0)), lvl.get("name", "?")])
		level_picker.select(clampi(ld.current_index, 0, maxi(0, level_picker.item_count - 1)))

func _on_level_selected(index: int) -> void:
	var ld := get_node_or_null("/root/LevelData")
	if ld:
		ld.set_current(index)

func _on_play_pressed() -> void:
	var net := get_node_or_null("/root/Net")
	if net:
		net.disconnect_game()  # make sure solo play never inherits a stale lobby
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _on_multiplayer_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")

func _on_settings_pressed() -> void:
	$SettingsPanel.visible = not $SettingsPanel.visible

func _on_logout_pressed() -> void:
	var acc := get_node_or_null("/root/Account")
	if acc:
		acc.logout()
	var ld := get_node_or_null("/root/LevelData")
	if ld:
		ld.current_index = 0
	get_tree().change_scene_to_file("res://scenes/LoginScreen.tscn")

func _on_quit_pressed() -> void:
	get_tree().quit()
