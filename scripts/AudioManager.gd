extends Node

## Autoload "AudioManager": ambient drone + buzzing loop and footstep hooks.
## Register in Project Settings > Autoload as "AudioManager".
##
## IMPORTANT: no audio files are bundled. Drop your own CC0 / properly licensed
## sounds into res://audio/ and set the paths below. Good CC0 sources:
##   - https://freesound.org  (filter by CC0)
##   - https://kenney.nl/assets  (CC0 game assets)
## Suggested files:
##   res://audio/ambient_hum.ogg   (looping fluorescent buzz / room tone)
##   res://audio/footstep.ogg      (single footstep)

@export var ambient_path: String = "res://audio/ambient_hum.ogg"
@export var footstep_path: String = "res://audio/footstep.ogg"

var _ambient: AudioStreamPlayer
var _footstep: AudioStreamPlayer

func _ready() -> void:
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = "Master"
	_ambient.volume_db = -8.0
	add_child(_ambient)

	_footstep = AudioStreamPlayer.new()
	_footstep.bus = "Master"
	add_child(_footstep)

	_load_optional(ambient_path, _ambient, true)
	_load_optional(footstep_path, _footstep, false)

func _load_optional(path: String, player: AudioStreamPlayer, loop: bool) -> void:
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: missing %s (add a licensed sound here)." % path)
		return
	var stream := load(path)
	player.stream = stream
	if loop and stream is AudioStream:
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		player.play()

func play_footstep() -> void:
	if _footstep.stream:
		_footstep.pitch_scale = randf_range(0.9, 1.1)
		_footstep.play()
