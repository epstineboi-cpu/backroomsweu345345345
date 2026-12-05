extends Node

## Autoload "Account": local login / signup / logout with saved player data.
##
## Stores accounts in user://accounts.cfg. Passwords are NEVER stored in plain
## text: we store an iterated SHA-256 hash of (salt + password). This is a LOCAL,
## single-device account system (good for saving progress and a display name).
## It is not a secure online auth server; swap in a real backend later if you
## add internet accounts.

const STORE_PATH := "user://accounts.cfg"
const HASH_ROUNDS := 5000

signal logged_in(username: String)
signal logged_out()

var current_user: String = ""
var current_data: Dictionary = {}

var _cfg := ConfigFile.new()

func _ready() -> void:
	_cfg.load(STORE_PATH)  # ok if it doesn't exist yet

func _hash(salt: String, password: String) -> String:
	var digest := (salt + password).to_utf8_buffer()
	for i in HASH_ROUNDS:
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(digest)
		ctx.update((salt + password).to_utf8_buffer())
		digest = ctx.finish()
	return digest.hex_encode()

func _make_salt() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

func _valid_username(username: String) -> bool:
	# Section names in ConfigFile break on characters like [ ] / and spaces, so
	# keep usernames simple.
	var re := RegEx.new()
	re.compile("^[A-Za-z0-9_-]{3,20}$")
	return re.search(username) != null

func is_logged_in() -> bool:
	return current_user != ""

func signup(username: String, password: String) -> Dictionary:
	username = username.strip_edges()
	if not _valid_username(username):
		return { "ok": false, "error": "Username: 3-20 letters, numbers, _ or -." }
	if password.length() < 4:
		return { "ok": false, "error": "Password must be at least 4 characters." }
	if _cfg.has_section(username):
		return { "ok": false, "error": "That username is already taken." }
	var salt := _make_salt()
	_cfg.set_value(username, "salt", salt)
	_cfg.set_value(username, "hash", _hash(salt, password))
	_cfg.set_value(username, "data", { "level": 0, "deaths": 0 })
	_cfg.save(STORE_PATH)
	return login(username, password)

func login(username: String, password: String) -> Dictionary:
	username = username.strip_edges()
	if not _cfg.has_section(username):
		return { "ok": false, "error": "No account with that username." }
	var salt: String = _cfg.get_value(username, "salt", "")
	var stored: String = _cfg.get_value(username, "hash", "")
	if _hash(salt, password) != stored:
		return { "ok": false, "error": "Incorrect password." }
	current_user = username
	current_data = _cfg.get_value(username, "data", {})
	logged_in.emit(username)
	return { "ok": true }

func logout() -> void:
	if current_user != "":
		save_data()
	current_user = ""
	current_data = {}
	logged_out.emit()

func save_data() -> void:
	if current_user == "":
		return
	_cfg.set_value(current_user, "data", current_data)
	_cfg.save(STORE_PATH)

func set_progress(key: String, value) -> void:
	if current_user == "":
		return
	current_data[key] = value
	save_data()
