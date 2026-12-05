extends Node

## Autoload "VoiceChat": proximity voice over the Net multiplayer peers.
##
## Captures microphone audio, sends 16-bit mono chunks to peers via RPC, and
## plays each remote speaker from an AudioStreamPlayer3D attached to their avatar
## so volume falls off with distance (proximity chat).
##
## Requires:
##   - Project Settings > Audio > Driver > Enable Input = ON (already set)
##   - Android export preset: permissions RECORD_AUDIO and INTERNET enabled.

const CHUNK_FRAMES: int = 1024
const PROXIMITY_RANGE: float = 18.0   # metres at which voice is inaudible
const HISTORY_SECONDS: float = 2.0    # how much of each speaker we remember

var _capture: AudioEffectCapture
var _record_player: AudioStreamPlayer
var _enabled: bool = false
var _asked_permission: bool = false

# peer_id -> AudioStreamPlayer3D used to play that peer's voice in 3D space.
var _voice_players: Dictionary = {}
# peer_id -> rolling buffer of recent samples (mono floats), used by the AI to lure.
var last_samples: Dictionary = {}

func _ready() -> void:
	_setup_capture()

func _setup_capture() -> void:
	var bus_idx := AudioServer.get_bus_index("Record")
	if bus_idx == -1:
		AudioServer.add_bus()
		bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus_idx, "Record")
		AudioServer.set_bus_mute(bus_idx, true)  # don't hear our own mic locally
	var effect := AudioEffectCapture.new()
	AudioServer.add_bus_effect(bus_idx, effect)
	_capture = effect

	_record_player = AudioStreamPlayer.new()
	_record_player.stream = AudioStreamMicrophone.new()
	_record_player.bus = "Record"
	add_child(_record_player)

func _is_online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer)

func set_enabled(on: bool) -> void:
	_enabled = on
	if on:
		if OS.get_name() == "Android" and not _asked_permission:
			_asked_permission = true
			OS.request_permission("RECORD_AUDIO")
		if not _record_player.playing:
			_capture.clear_buffer()
			_record_player.play()
	elif _record_player.playing:
		_record_player.stop()

func register_voice_source(peer_id: int, parent: Node3D) -> void:
	if _voice_players.has(peer_id) and is_instance_valid(_voice_players[peer_id]):
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = AudioServer.get_mix_rate()
	gen.buffer_length = 0.2
	var p := AudioStreamPlayer3D.new()
	p.max_distance = PROXIMITY_RANGE
	p.unit_size = 4.0
	p.stream = gen
	parent.add_child(p)
	p.play()
	_voice_players[peer_id] = p

func _process(_delta: float) -> void:
	if not _enabled or _capture == null:
		return
	var available := _capture.get_frames_available()
	while available >= CHUNK_FRAMES:
		var stereo := _capture.get_buffer(CHUNK_FRAMES)
		available -= CHUNK_FRAMES
		if not _is_online():
			continue
		# Downmix to mono and pack as 16-bit to keep bandwidth low.
		var mono := PackedFloat32Array()
		mono.resize(stereo.size())
		var bytes := PackedByteArray()
		bytes.resize(stereo.size() * 2)
		for i in stereo.size():
			var s := clampf((stereo[i].x + stereo[i].y) * 0.5, -1.0, 1.0)
			mono[i] = s
			bytes.encode_s16(i * 2, int(s * 32767.0))
		_remember(multiplayer.get_unique_id(), mono)
		_send_voice.rpc(bytes)

func _remember(peer_id: int, samples: PackedFloat32Array) -> void:
	var buf: PackedFloat32Array = last_samples.get(peer_id, PackedFloat32Array())
	buf.append_array(samples)
	var max_len := int(AudioServer.get_mix_rate() * HISTORY_SECONDS)
	if buf.size() > max_len:
		buf = buf.slice(buf.size() - max_len)
	last_samples[peer_id] = buf

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _send_voice(bytes: PackedByteArray) -> void:
	var sender := multiplayer.get_remote_sender_id()
	var n := bytes.size() / 2
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		samples[i] = bytes.decode_s16(i * 2) / 32768.0
	_remember(sender, samples)
	_play_samples(sender, samples)

func _play_samples(peer_id: int, samples: PackedFloat32Array) -> void:
	if not _voice_players.has(peer_id):
		return
	var player: AudioStreamPlayer3D = _voice_players[peer_id]
	if not is_instance_valid(player):
		_voice_players.erase(peer_id)
		return
	var gen := player.get_stream_playback() as AudioStreamGeneratorPlayback
	if gen == null:
		return
	var to_push: int = mini(samples.size(), gen.get_frames_available())
	for i in to_push:
		gen.push_frame(Vector2(samples[i], samples[i]))

## Called by the monster (host only): every peer replays what it last heard from
## `peer_id_to_mimic` at the monster's position, to lure OTHER players.
func lure(peer_id_to_mimic: int, world_pos: Vector3) -> void:
	if _is_online():
		_play_lure.rpc(peer_id_to_mimic, world_pos)
	else:
		_play_lure(peer_id_to_mimic, world_pos)

@rpc("authority", "call_local", "reliable")
func _play_lure(peer_id_to_mimic: int, world_pos: Vector3) -> void:
	if not last_samples.has(peer_id_to_mimic):
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = AudioServer.get_mix_rate()
	gen.buffer_length = HISTORY_SECONDS
	var lure_player := AudioStreamPlayer3D.new()
	lure_player.max_distance = PROXIMITY_RANGE * 1.5  # lure carries a bit farther
	lure_player.unit_size = 5.0
	lure_player.stream = gen
	scene.add_child(lure_player)
	lure_player.global_position = world_pos
	lure_player.play()
	var pb := lure_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb:
		var s: PackedFloat32Array = last_samples[peer_id_to_mimic]
		var n: int = mini(s.size(), pb.get_frames_available())
		for i in n:
			pb.push_frame(Vector2(s[i], s[i]))
	# Clean up the temporary lure emitter after it has played.
	await get_tree().create_timer(HISTORY_SECONDS + 0.5).timeout
	if is_instance_valid(lure_player):
		lure_player.queue_free()
