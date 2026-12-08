extends Node

signal stats_changed
signal player_died
signal level_up(new_level: int)
signal act_changed(act_number: int)
signal objective_changed(text: String)
signal dialogue_requested(lines: Array)
signal dialogue_finished
signal shop_requested
signal boss_started(boss_name: String, max_hp: float)
signal boss_hp_changed(hp: float, max_hp: float)
signal boss_ended
signal floating_text_requested(world_pos: Vector2, text: String, color: Color)

const ACT_SCENES := {
	1: "res://scenes/levels/act1_village.tscn",
	2: "res://scenes/levels/act2_training.tscn",
	3: "res://scenes/levels/act3_wisteria.tscn",
}

var current_act: int = 1
var current_objective: String = "Speak with the villagers or head right to confront Giyu."
var dialogue_active: bool = false
var last_dialogue_end_msec: int = -10000
var menu_open: bool = false

# Progression & RPG stats
var level: int = 1
var exp: int = 0
var exp_to_next: int = 100
var gold: int = 40
var skill_points: int = 0
var demons_slain: int = 0

# Upgrade ranks
var vitality_rank: int = 0
var sword_rank: int = 0
var breathing_rank: int = 0
var agility_rank: int = 0

# Shop / Story unlocks
var water_wheel_unlocked: bool = false
var black_nichirin_unlocked: bool = false
var onigiri_count: int = 2
var weapon_bonus_damage: int = 0

# Live player vitals
var hp: float = 100.0
var breath: float = 100.0

# Story flags & load-state (used by the act scripts)
var flags: Dictionary = {}
var is_loading_save: bool = false
var pending_player_position: Vector2 = Vector2.INF

# Procedural sound effects (no audio files needed)
const SFX_RATE := 22050
var _sfx_cache: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next: int = 0


func _ready() -> void:
	_setup_input_actions()
	_setup_sfx_players()
	reset_vitals()


func _setup_input_actions() -> void:
	var bindings := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"move_down": [KEY_S, KEY_DOWN],
		"jump": [KEY_SPACE, KEY_W, KEY_UP],
		"attack_basic": [KEY_J, KEY_Z],
		"skill_water_slash": [KEY_K, KEY_X],
		"skill_water_wheel": [KEY_L, KEY_C],
		"dash": [KEY_SHIFT],
		"heal": [KEY_H, KEY_Q],
		"interact": [KEY_E],
		"open_skills": [KEY_U, KEY_TAB],
		"pause_game": [KEY_ESCAPE],
	}
	for action_name: String in bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		for key_code: Key in bindings[action_name]:
			if not _has_key_event(action_name, key_code):
				var ev := InputEventKey.new()
				ev.physical_keycode = key_code
				InputMap.action_add_event(action_name, ev)

	# Also bind left mouse click to basic slash for convenience
	if not _has_mouse_event("attack_basic", MOUSE_BUTTON_LEFT):
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack_basic", mb)


func _has_key_event(action_name: String, key_code: Key) -> bool:
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey and ev.physical_keycode == key_code:
			return true
	return false


func _has_mouse_event(action_name: String, button_idx: MouseButton) -> bool:
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventMouseButton and ev.button_index == button_idx:
			return true
	return false


func get_max_hp() -> float:
	return 100.0 + float(vitality_rank) * 25.0 + float(level - 1) * 10.0


func get_max_breath() -> float:
	return 100.0 + float(breathing_rank) * 20.0


func get_breath_regen() -> float:
	return 14.0 + float(breathing_rank) * 3.5


func get_attack_damage() -> float:
	var nichirin_bonus := 12.0 if black_nichirin_unlocked else 0.0
	return 20.0 + float(sword_rank) * 7.0 + float(weapon_bonus_damage) + nichirin_bonus


func get_water_slash_damage() -> float:
	return get_attack_damage() * (1.75 + float(breathing_rank) * 0.15)


func get_water_wheel_damage() -> float:
	return get_attack_damage() * (2.25 + float(breathing_rank) * 0.2)


func get_move_speed() -> float:
	return 225.0 + float(agility_rank) * 18.0


func get_dash_cooldown() -> float:
	return maxf(0.45, 0.9 - float(agility_rank) * 0.08)


func reset_for_new_game(start_act: int = 1) -> void:
	current_act = start_act
	level = 1
	exp = 0
	exp_to_next = 100
	gold = 40
	skill_points = 0
	demons_slain = 0
	vitality_rank = 0
	sword_rank = 0
	breathing_rank = 0
	agility_rank = 0
	weapon_bonus_damage = 0
	onigiri_count = 2
	water_wheel_unlocked = start_act >= 3
	black_nichirin_unlocked = false
	dialogue_active = false
	menu_open = false
	flags.clear()
	is_loading_save = false
	pending_player_position = Vector2.INF

	# Give appropriate baseline progression when jumping straight to Act II or III
	if start_act == 2:
		level = 2
		skill_points = 2
		gold = 90
		exp_to_next = 150
	elif start_act == 3:
		level = 4
		skill_points = 3
		gold = 180
		sword_rank = 1
		vitality_rank = 1
		breathing_rank = 1
		exp_to_next = 250

	reset_vitals()
	stats_changed.emit()


func reset_vitals() -> void:
	hp = get_max_hp()
	breath = get_max_breath()
	stats_changed.emit()


func heal(amount: float) -> void:
	hp = minf(get_max_hp(), hp + amount)
	stats_changed.emit()


func use_onigiri() -> bool:
	if onigiri_count <= 0 or hp >= get_max_hp():
		return false
	onigiri_count -= 1
	heal(50.0)
	return true


func spend_breath(cost: float) -> bool:
	if breath < cost:
		return false
	breath -= cost
	stats_changed.emit()
	return true


func regen_breath(delta: float) -> void:
	var max_b := get_max_breath()
	if breath < max_b:
		breath = minf(max_b, breath + get_breath_regen() * delta)
		stats_changed.emit()


func take_damage(amount: float) -> bool:
	hp = maxf(0.0, hp - amount)
	stats_changed.emit()
	if hp <= 0.0:
		player_died.emit()
		return true
	return false


func add_rewards(exp_gain: int, gold_gain: int, count_kill: bool = true) -> void:
	exp += exp_gain
	gold += gold_gain
	if count_kill:
		demons_slain += 1
	while exp >= exp_to_next:
		exp -= exp_to_next
		level += 1
		skill_points += 1
		exp_to_next = int(round(float(exp_to_next) * 1.4))
		hp = get_max_hp()
		breath = get_max_breath()
		level_up.emit(level)
	stats_changed.emit()


func upgrade_attribute(attr_name: String) -> bool:
	if skill_points <= 0:
		return false
	match attr_name:
		"vitality":
			vitality_rank += 1
			hp = minf(get_max_hp(), hp + 25.0)
		"sword":
			sword_rank += 1
		"breathing":
			breathing_rank += 1
			breath = minf(get_max_breath(), breath + 20.0)
		"agility":
			agility_rank += 1
		_:
			return false
	skill_points -= 1
	stats_changed.emit()
	return true


func buy_shop_item(item_id: String) -> bool:
	match item_id:
		"onigiri":
			if gold < 25:
				return false
			gold -= 25
			onigiri_count += 1
		"full_rest":
			if gold < 35 or (hp >= get_max_hp() and breath >= get_max_breath()):
				return false
			gold -= 35
			reset_vitals()
		"sharpen_blade":
			if gold < 60:
				return false
			gold -= 60
			weapon_bonus_damage += 6
		"breathing_scroll":
			if gold < 75:
				return false
			gold -= 75
			breathing_rank += 1
			breath = get_max_breath()
		"water_wheel_manual":
			if water_wheel_unlocked or gold < 100:
				return false
			gold -= 100
			water_wheel_unlocked = true
		_:
			return false
	stats_changed.emit()
	return true


func set_objective(text: String) -> void:
	current_objective = text
	objective_changed.emit(text)


func start_dialogue(lines: Array) -> void:
	if lines.is_empty():
		return
	dialogue_active = true
	dialogue_requested.emit(lines)


func end_dialogue() -> void:
	dialogue_active = false
	last_dialogue_end_msec = Time.get_ticks_msec()
	dialogue_finished.emit()


func go_to_act(act_number: int) -> void:
	if not ACT_SCENES.has(act_number):
		return
	current_act = act_number
	dialogue_active = false
	menu_open = false
	boss_ended.emit()
	act_changed.emit(act_number)
	get_tree().change_scene_to_file(ACT_SCENES[act_number])


# ---------------------------------------------------------------------------
# Story flags / load-state helpers
# ---------------------------------------------------------------------------
func set_flag(flag_name: String, value: Variant = true) -> void:
	flags[flag_name] = value


func get_flag(flag_name: String, default_value: Variant = false) -> Variant:
	return flags.get(flag_name, default_value)


func consume_pending_player_position() -> Vector2:
	var pos := pending_player_position
	pending_player_position = Vector2.INF
	return pos


func clear_pending_load() -> void:
	is_loading_save = false
	pending_player_position = Vector2.INF


# ---------------------------------------------------------------------------
# Sound effects (generated in code, so no .wav/.ogg files are required)
# ---------------------------------------------------------------------------
func _setup_sfx_players() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -10.0
		add_child(p)
		_sfx_players.append(p)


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
