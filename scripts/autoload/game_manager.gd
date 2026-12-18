extends Node

const SCENES := {
	"title": "res://scenes/ui/title_screen.tscn",
	"act1": "res://scenes/levels/act1_village.tscn",
	"act2": "res://scenes/levels/act2_training.tscn",
	"act3": "res://scenes/levels/act3_wisteria.tscn",
}

const SFX_RATE := 22050
const BGM_RATE := 22050

var master_volume: float = 1.0
var music_volume: float = 0.8
var sfx_volume: float = 0.9

var _pause_reasons: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next: int = 0
var _bgm_player: AudioStreamPlayer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_audio_buses()
	_load_audio_settings()
	_setup_sfx_players()
	_setup_bgm_player()
	GameState.dialogue_requested.connect(_on_dialogue_requested)


func _exit_tree() -> void:
	for p: AudioStreamPlayer in _sfx_players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_sfx_players.clear()
	_sfx_cache.clear()
	if _bgm_player != null and is_instance_valid(_bgm_player):
		_bgm_player.stop()
		_bgm_player.stream = null
	_bgm_player = null
	VFXEffect.clear_pool()
	DemonEnemy.clear_cache()


func _on_dialogue_requested(_lines: Array) -> void:
	pause("dialogue")


# ---------------------------------------------------------------------------
# Reason-based pause (Tight_Lines pattern)
# ---------------------------------------------------------------------------
func pause(reason: String) -> void:
	if reason == "":
		return
	_pause_reasons[reason] = true
	_sync_pause_state()


func resume(reason: String) -> void:
	_pause_reasons.erase(reason)
	_sync_pause_state()


func clear_pause_reasons() -> void:
	_pause_reasons.clear()
	_sync_pause_state()


func is_paused() -> bool:
	return not _pause_reasons.is_empty()


func has_pause_reason(reason: String) -> bool:
	return _pause_reasons.has(reason)


func _sync_pause_state() -> void:
	var paused := not _pause_reasons.is_empty()
	GameState.menu_open = paused
	if get_tree() != null:
		get_tree().paused = paused


# ---------------------------------------------------------------------------
# Scene transitions
# ---------------------------------------------------------------------------
func go_to_act(act_number: int) -> void:
	var key := "act%d" % act_number
	var path: String = SCENES.get(key, GameState.ACT_SCENES.get(act_number, ""))
	if path == "":
		return
	clear_pause_reasons()
	GameState.clear_dialogue()
	VFXEffect.clear_pool()
	GameState.current_act = act_number
	GameState.boss_ended.emit()
	GameState.act_changed.emit(act_number)
	get_tree().change_scene_to_file(path)


func go_to_title() -> void:
	clear_pause_reasons()
	GameState.clear_dialogue()
	GameState.clear_pending_load()
	VFXEffect.clear_pool()
	GameState.boss_ended.emit()
	get_tree().change_scene_to_file(SCENES["title"])


# ---------------------------------------------------------------------------
# Audio buses, ambient music, and procedural SFX
# ---------------------------------------------------------------------------
func _setup_audio_buses() -> void:
	for bus_name: String in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _load_audio_settings() -> void:
	var settings := SaveManager.load_settings()
	master_volume = float(settings.get("master_volume", 1.0))
	music_volume = float(settings.get("music_volume", 0.8))
	sfx_volume = float(settings.get("sfx_volume", 0.9))
	set_bus_volume("Master", master_volume, false)
	set_bus_volume("Music", music_volume, false)
	set_bus_volume("SFX", sfx_volume, false)


func set_bus_volume(bus_name: String, linear: float, persist: bool = true) -> void:
	var clamped := clampf(linear, 0.0, 1.0)
	match bus_name:
		"Master":
			master_volume = clamped
		"Music":
			music_volume = clamped
		"SFX":
			sfx_volume = clamped
	var idx := AudioServer.get_bus_index(bus_name)
	if idx != -1:
		AudioServer.set_bus_mute(idx, clamped <= 0.001)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(clamped, 0.0001)))
	if persist:
		SaveManager.save_settings(master_volume, music_volume, sfx_volume)


func get_bus_volume(bus_name: String) -> float:
	match bus_name:
		"Master":
			return master_volume
		"Music":
			return music_volume
		"SFX":
			return sfx_volume
	return 1.0


func reset_audio_defaults() -> void:
	set_bus_volume("Master", 1.0, false)
	set_bus_volume("Music", 0.8, false)
	set_bus_volume("SFX", 0.9, true)


func _setup_sfx_players() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.volume_db = -6.0
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_players.append(p)


func _setup_bgm_player() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Music"
	_bgm_player.volume_db = -18.0
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_player.stream = _make_ambient_bgm()
	add_child(_bgm_player)
	if AudioServer.get_driver_name() != "Dummy":
		_bgm_player.play()


func _make_ambient_bgm() -> AudioStreamWAV:
	# Soft loopable Japanese pentatonic pad (D minor / Yo-like mood) on the Music bus.
	var duration := 4.0
	var n := int(BGM_RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	var notes := [146.83, 174.61, 220.0, 261.63]
	for i in range(n):
		var t := float(i) / float(BGM_RATE)
		var env := 0.5 - 0.5 * cos(TAU * t / duration)
		var sig := 0.0
		for note_i in range(notes.size()):
			var f: float = notes[note_i]
			var swell := 0.5 + 0.5 * sin(TAU * t / duration * float(note_i + 1) * 0.5)
			sig += sin(TAU * f * t) * (0.22 * swell)
		sig = sig * (0.45 + 0.55 * env) * 0.35
		data.encode_s16(i * 2, int(clampf(sig, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = BGM_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = data
	return wav


func play_sfx(sfx_name: String) -> void:
	if _sfx_players.is_empty():
		return
	if not _sfx_cache.has(sfx_name):
		_sfx_cache[sfx_name] = _make_sfx(sfx_name)
	var stream: AudioStream = _sfx_cache[sfx_name]
	if stream == null:
		return
	var player := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_players.size()
	player.stream = stream
	if AudioServer.get_driver_name() != "Dummy":
		player.play()


func _make_sfx(sfx_name: String) -> AudioStreamWAV:
	# [start_freq, end_freq, duration, noise_mix]
	var cfg := {
		"jump": [320.0, 560.0, 0.12, 0.0],
		"dash": [700.0, 200.0, 0.14, 0.5],
		"slash": [900.0, 300.0, 0.10, 0.4],
		"water": [400.0, 900.0, 0.22, 0.25],
		"hit": [220.0, 90.0, 0.10, 0.6],
		"hurt": [260.0, 70.0, 0.22, 0.3],
	}
	if not cfg.has(sfx_name):
		return null
	var c: Array = cfg[sfx_name]
	var f0: float = c[0]
	var f1: float = c[1]
	var dur: float = c[2]
	var noise_mix: float = c[3]
	var n := int(SFX_RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SFX_RATE)
		var tone := sin(phase)
		var noise := randf_range(-1.0, 1.0)
		var env := (1.0 - t) * minf(1.0, t * 40.0)
		var v := (tone * (1.0 - noise_mix) + noise * noise_mix) * env * 0.5
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SFX_RATE
	wav.stereo = false
	wav.data = data
	return wav
