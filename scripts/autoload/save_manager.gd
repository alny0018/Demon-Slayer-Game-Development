extends Node

const SAVE_DIR := "user://saves"
const SAVE_SLOTS := 3
const SETTINGS_PATH := "user://settings.cfg"


func get_save_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]


func get_slot_info(slot: int) -> Dictionary:
	if slot < 1 or slot > SAVE_SLOTS:
		return {"slot": slot, "empty": true}
	var path := get_save_path(slot)
	if not FileAccess.file_exists(path):
		return {"slot": slot, "empty": true}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"slot": slot, "empty": true}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {"slot": slot, "empty": true}
	var data: Dictionary = parsed
	data["slot"] = slot
	data["empty"] = false
	return data


func get_all_save_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for i in range(1, SAVE_SLOTS + 1):
		slots.append(get_slot_info(i))
	return slots


func has_any_save() -> bool:
	return get_most_recent_slot() != -1


func get_most_recent_slot() -> int:
	var best_slot := -1
	var best_time := -1.0
	for i in range(1, SAVE_SLOTS + 1):
		var info := get_slot_info(i)
		if not info.get("empty", true):
			var unix_t := float(info.get("saved_unix", 0.0))
			if unix_t >= best_time:
				best_time = unix_t
				best_slot = i
	return best_slot


func save_to_slot(slot: int) -> bool:
	if slot < 1 or slot > SAVE_SLOTS:
		return false
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

	var player_pos := {"valid": false, "x": 0.0, "y": 0.0}
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		player_pos = {"valid": true, "x": player.global_position.x, "y": player.global_position.y}

	var safe_pos := {"valid": false, "x": 0.0, "y": 0.0}
	var scene := get_tree().current_scene
	if scene != null and scene.get("last_safe_pos") is Vector2:
		var sp: Vector2 = scene.get("last_safe_pos")
		if sp.is_finite():
			safe_pos = {"valid": true, "x": sp.x, "y": sp.y}

	var payload := GameState.export_state_dict()
	payload["version"] = 2
	payload["slot"] = slot
	payload["timestamp"] = Time.get_datetime_string_from_system(false, true)
	payload["saved_unix"] = Time.get_unix_time_from_system()
	payload["player_position"] = player_pos
	payload["safe_position"] = safe_pos

	# Atomic write: write temp file first, then swap onto final slot path.
	var target_path := get_save_path(slot)
	var tmp_path := "%s.tmp" % target_path
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()

	if FileAccess.file_exists(target_path):
		var rm_err := DirAccess.remove_absolute(target_path)
		if rm_err != OK:
			DirAccess.remove_absolute(tmp_path)
			return false
	var rename_err := DirAccess.rename_absolute(tmp_path, target_path)
	if rename_err != OK:
		return false
	return true


func load_from_slot(slot: int) -> bool:
	var data := get_slot_info(slot)
	if data.get("empty", true):
		return false
	var act_num := int(data.get("act", 1))
	if not GameState.ACT_SCENES.has(act_num):
		return false

	GameState.import_state_dict(data)

	var pos_dict: Variant = data.get("player_position", {})
	if pos_dict is Dictionary and bool(pos_dict.get("valid", false)):
		GameState.pending_player_position = Vector2(float(pos_dict.get("x", 0.0)), float(pos_dict.get("y", 0.0)))
	else:
		GameState.pending_player_position = Vector2.INF

	var safe_dict: Variant = data.get("safe_position", {})
	if safe_dict is Dictionary and bool(safe_dict.get("valid", false)):
		GameState.pending_safe_position = Vector2(float(safe_dict.get("x", 0.0)), float(safe_dict.get("y", 0.0)))
	else:
		GameState.pending_safe_position = Vector2.INF

	GameState.is_loading_save = true
	GameState.stats_changed.emit()
	GameManager.go_to_act(GameState.current_act)
	return true


func delete_slot(slot: int) -> bool:
	var path := get_save_path(slot)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(path) == OK


func save_settings(master_vol: float, music_vol: float, sfx_vol: float) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_vol)
	cfg.set_value("audio", "music_volume", music_vol)
	cfg.set_value("audio", "sfx_volume", sfx_vol)
	cfg.save(SETTINGS_PATH)


func load_settings() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		return {
			"master_volume": float(cfg.get_value("audio", "master_volume", 1.0)),
			"music_volume": float(cfg.get_value("audio", "music_volume", 0.8)),
			"sfx_volume": float(cfg.get_value("audio", "sfx_volume", 0.9)),
		}
	return {
		"master_volume": 1.0,
		"music_volume": 0.8,
		"sfx_volume": 0.9,
	}
