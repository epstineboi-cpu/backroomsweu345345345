extends Control

## Login / signup screen. On success, shows the main menu.

@onready var username_edit: LineEdit = $Panel/VBox/Username
@onready var password_edit: LineEdit = $Panel/VBox/Password
@onready var status_label: Label = $Panel/VBox/Status

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	password_edit.text_submitted.connect(func(_t: String) -> void: _on_login_pressed())
	var acc := get_node_or_null("/root/Account")
	if acc and acc.is_logged_in():
		_go_to_menu.call_deferred()

func _on_login_pressed() -> void:
	var acc := get_node_or_null("/root/Account")
	if acc == null:
		_show("Account autoload missing.")
		return
	var res: Dictionary = acc.login(username_edit.text, password_edit.text)
	if res.get("ok", false):
		_go_to_menu()
	else:
		_show(res.get("error", "Login failed."))

func _on_signup_pressed() -> void:
	var acc := get_node_or_null("/root/Account")
	if acc == null:
		_show("Account autoload missing.")
		return
	var res: Dictionary = acc.signup(username_edit.text, password_edit.text)
	if res.get("ok", false):
		_go_to_menu()
	else:
		_show(res.get("error", "Signup failed."))

func _show(msg: String) -> void:
	status_label.text = msg

func _go_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
