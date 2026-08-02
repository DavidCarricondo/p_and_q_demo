extends Node

## Plays music, ambience and sound effects by ID on the proper bus
## (Sections 4.9, 10.3).
##
## Content data never contains file paths: everything is looked up in the audio
## registry, which is also the single place a placeholder asset is swapped for
## the final one.

const FADE_DEFAULT: float = 1.0
const SFX_VOICES: int = 8

var _music_player: AudioStreamPlayer = null
var _ambient_player: AudioStreamPlayer = null
var _sfx_players: Array[AudioStreamPlayer] = []
var _current_music: String = ""
var _current_ambient: String = ""
var _stream_cache: Dictionary = {}
var _tween: Tween = null


func _ready() -> void:
	_ensure_buses()
	_music_player = _make_player(Statuses.BUS_MUSIC)
	_ambient_player = _make_player(Statuses.BUS_AMBIENT)
	for i: int in SFX_VOICES:
		_sfx_players.append(_make_player(Statuses.BUS_SFX))


## Plays `music_id`, crossfading from whatever is playing. Re-requesting the
## track that is already playing is a no-op, so stepping between rooms never
## restarts the bar music (10.3).
func play_music(music_id: String, fade_sec: float = FADE_DEFAULT) -> void:
	if music_id == _current_music:
		return
	_current_music = music_id
	_play_stream(_music_player, music_id, fade_sec)


func stop_music(fade_sec: float = FADE_DEFAULT) -> void:
	_current_music = ""
	_fade_out(_music_player, fade_sec)


func set_ambient(ambient_id: String, fade_sec: float = FADE_DEFAULT) -> void:
	if ambient_id == _current_ambient:
		return
	_current_ambient = ambient_id
	if ambient_id.is_empty():
		_fade_out(_ambient_player, fade_sec)
		return
	_play_stream(_ambient_player, ambient_id, fade_sec)


func play_sfx(sfx_id: String) -> void:
	var stream: AudioStream = _load_stream(sfx_id)
	if stream == null:
		return
	for player: AudioStreamPlayer in _sfx_players:
		if not player.playing:
			player.stream = stream
			player.play()
			return
	Log.runtime_warning("AudioService", "all SFX voices busy; dropped '%s'" % sfx_id)


## Applies a room's authored audio in one call (10.3).
func set_room_audio(music_id: String, ambient_id: String) -> void:
	if music_id.is_empty():
		stop_music()
	else:
		play_music(music_id)
	set_ambient(ambient_id)


func get_current_music() -> String:
	return _current_music


func get_current_ambient() -> String:
	return _current_ambient


## Volume of a bus as a 0..1 linear value (options menu, Section 18.4).
func get_bus_volume(bus_name: String) -> float:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		return 1.0
	return db_to_linear(AudioServer.get_bus_volume_db(index))


func set_bus_volume(bus_name: String, linear: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(clampf(linear, 0.0, 1.0)))


## Handles the audio ops of the effect catalog (Section 8.3).
func handle_op(op: Dictionary, _blocking: bool, _skipping: bool) -> bool:
	match String(op.get("op", "")):
		Ops.PLAY_SFX:
			play_sfx(String(op.get("sfx_id", "")))
		Ops.PLAY_MUSIC:
			play_music(String(op.get("music_id", "")), float(op.get("fade_sec", FADE_DEFAULT)))
		Ops.STOP_MUSIC:
			stop_music(float(op.get("fade_sec", FADE_DEFAULT)))
		Ops.SET_AMBIENT:
			var ambient_id: Variant = op.get("amb_id")
			set_ambient(
				"" if ambient_id == null else String(ambient_id),
				float(op.get("fade_sec", FADE_DEFAULT))
			)
	return false


func _make_player(bus: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


## Creates the Section 4.9 bus tree at runtime, keeping it text-authorable
## rather than hidden in a binary layout resource (2.4).
func _ensure_buses() -> void:
	for bus_name: String in Statuses.BUS_ALL:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		var index: int = AudioServer.bus_count
		AudioServer.add_bus(index)
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")


func _play_stream(player: AudioStreamPlayer, sound_id: String, fade_sec: float) -> void:
	var stream: AudioStream = _load_stream(sound_id)
	if stream == null:
		return
	player.stream = stream
	player.volume_db = linear_to_db(0.001)
	player.play()
	_fade(player, 1.0, fade_sec)


func _fade_out(player: AudioStreamPlayer, fade_sec: float) -> void:
	if not player.playing:
		return
	_fade(player, 0.001, fade_sec)


func _fade(player: AudioStreamPlayer, target_linear: float, fade_sec: float) -> void:
	if fade_sec <= 0.0:
		player.volume_db = linear_to_db(target_linear)
		if target_linear <= 0.001:
			player.stop()
		return
	var tween: Tween = create_tween()
	tween.tween_property(player, "volume_db", linear_to_db(target_linear), fade_sec)
	if target_linear <= 0.001:
		tween.tween_callback(player.stop)


func _load_stream(sound_id: String) -> AudioStream:
	if _stream_cache.has(sound_id):
		return _stream_cache[sound_id]
	var sound: SoundDef = ContentDB.get_sound(sound_id)
	if sound == null:
		Log.runtime_warning("AudioService", "unknown sound id '%s'" % sound_id)
		return null
	if not ResourceLoader.exists(sound.path):
		Log.runtime_warning("AudioService", "missing audio asset '%s'" % sound.path)
		return null
	var stream: AudioStream = load(sound.path)
	if stream != null and sound.loop:
		_apply_loop(stream)
	_stream_cache[sound_id] = stream
	return stream


func _apply_loop(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
