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

const ACT_NAMES := {
	1: "Act I: Kamado Village",
	2: "Act II: Mt. Sagiri",
	3: "Act III: Final Selection",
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
var pending_safe_position: Vector2 = Vector2.INF
var playtime_seconds: float = 0.0

var _dialogue_queue: Array = []


func _ready() -> void:
	reset_vitals()


func _process(delta: float) -> void:
	if hp <= 0.0:
		return
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path in ACT_SCENES.values():
		playtime_seconds += delta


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
	clear_dialogue()
	menu_open = false
	flags.clear()
	clear_pending_load()
	playtime_seconds = 0.0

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
	if dialogue_active:
		_dialogue_queue.append(lines.duplicate())
		return
	dialogue_active = true
	dialogue_requested.emit(lines)


func end_dialogue() -> void:
	dialogue_active = false
	last_dialogue_end_msec = Time.get_ticks_msec()
	dialogue_finished.emit()
	if not dialogue_active and not _dialogue_queue.is_empty():
		start_dialogue(_dialogue_queue.pop_front())
	elif not dialogue_active and get_node_or_null("/root/GameManager") != null:
		GameManager.resume("dialogue")


func clear_dialogue() -> void:
	dialogue_active = false
	_dialogue_queue.clear()


func is_dialogue_queue_empty() -> bool:
	return _dialogue_queue.is_empty()


# ---------------------------------------------------------------------------
# Story flags / load-state helpers
# ---------------------------------------------------------------------------
func set_flag(flag_name: String, value: Variant = true) -> void:
	flags[flag_name] = value


func get_flag(flag_name: String, default_value: Variant = false) -> Variant:
	return flags.get(flag_name, default_value)


func clear_act_flags(act_number: int) -> void:
	var prefix := "act%d_" % act_number
	var to_remove: Array[String] = []
	for key: Variant in flags.keys():
		if str(key).begins_with(prefix):
			to_remove.append(str(key))
	for k: String in to_remove:
		flags.erase(k)


func consume_pending_player_position() -> Vector2:
	var pos := pending_player_position
	pending_player_position = Vector2.INF
	return pos


func consume_pending_safe_position() -> Vector2:
	var pos := pending_safe_position
	pending_safe_position = Vector2.INF
	return pos


func clear_pending_load() -> void:
	is_loading_save = false
	pending_player_position = Vector2.INF
	pending_safe_position = Vector2.INF


func export_state_dict() -> Dictionary:
	return {
		"act": current_act,
		"act_name": ACT_NAMES.get(current_act, "Act %d" % current_act),
		"level": level,
		"playtime_seconds": playtime_seconds,
		"objective": current_objective,
		"exp": exp,
		"exp_to_next": exp_to_next,
		"gold": gold,
		"skill_points": skill_points,
		"demons_slain": demons_slain,
		"vitality_rank": vitality_rank,
		"sword_rank": sword_rank,
		"breathing_rank": breathing_rank,
		"agility_rank": agility_rank,
		"water_wheel_unlocked": water_wheel_unlocked,
		"black_nichirin_unlocked": black_nichirin_unlocked,
		"onigiri_count": onigiri_count,
		"weapon_bonus_damage": weapon_bonus_damage,
		"hp": hp,
		"breath": breath,
		"flags": flags.duplicate(true),
	}


func import_state_dict(data: Dictionary) -> void:
	current_act = int(data.get("act", 1))
	current_objective = str(data.get("objective", current_objective))
	level = int(data.get("level", 1))
	exp = int(data.get("exp", 0))
	exp_to_next = int(data.get("exp_to_next", 100))
	gold = int(data.get("gold", 40))
	skill_points = int(data.get("skill_points", 0))
	demons_slain = int(data.get("demons_slain", 0))
	vitality_rank = int(data.get("vitality_rank", 0))
	sword_rank = int(data.get("sword_rank", 0))
	breathing_rank = int(data.get("breathing_rank", 0))
	agility_rank = int(data.get("agility_rank", 0))
	water_wheel_unlocked = bool(data.get("water_wheel_unlocked", false))
	black_nichirin_unlocked = bool(data.get("black_nichirin_unlocked", false))
	onigiri_count = int(data.get("onigiri_count", 2))
	weapon_bonus_damage = int(data.get("weapon_bonus_damage", 0))
	playtime_seconds = float(data.get("playtime_seconds", 0.0))

	hp = clampf(float(data.get("hp", get_max_hp())), 1.0, get_max_hp())
	breath = clampf(float(data.get("breath", get_max_breath())), 0.0, get_max_breath())

	var saved_flags: Variant = data.get("flags", {})
	flags = saved_flags.duplicate(true) if saved_flags is Dictionary else {}


static func format_playtime(total_seconds: float) -> String:
	var total := maxi(0, int(floor(total_seconds)))
	var hours := total / 3600
	var minutes := (total % 3600) / 60
	var seconds := total % 60
	return "%02d:%02d:%02d" % [hours, minutes, seconds]
