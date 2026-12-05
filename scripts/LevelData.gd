extends Node

## Autoload "LevelData": the list of levels and the currently selected one.

var levels: Array = []
var current_index: int = 0

func _ready() -> void:
	load_levels()

func load_levels() -> void:
	var path := "res://data/levels.json"
	if not FileAccess.file_exists(path):
		push_warning("levels.json not found at %s" % path)
		return
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("levels"):
		levels = parsed["levels"]
	else:
		push_warning("levels.json malformed: expected an object with a 'levels' array")

func get_current() -> Dictionary:
	if levels.is_empty():
		return {}
	current_index = clampi(current_index, 0, levels.size() - 1)
	return levels[current_index]

func set_current(index: int) -> void:
	current_index = clampi(index, 0, maxi(0, levels.size() - 1))
	var acc := get_node_or_null("/root/Account")
	if acc and acc.is_logged_in():
		acc.set_progress("level", current_index)

func next_level() -> void:
	if current_index < levels.size() - 1:
		set_current(current_index + 1)
