extends SceneTree

const ACTIVE_SCENES := [
	"res://scenes/ui/title_screen.tscn",
	"res://scenes/ui/game_ui.tscn",
	"res://scenes/ui/menu_modals.tscn",
	"res://Assets/Scenes/tanjiro.tscn",
	"res://scenes/enemies/demon_enemy.tscn",
	"res://scenes/world/npc_interactable.tscn",
	"res://scenes/world/trap_hazard.tscn",
	"res://scenes/vfx/vfx_effect.tscn",
	"res://scenes/levels/act1_village.tscn",
	"res://scenes/levels/act2_training.tscn",
	"res://scenes/levels/act3_wisteria.tscn",
]

const REQUIRED_ACTIONS := [
	"move_left", "move_right", "move_down", "jump",
	"attack_basic", "skill_water_slash", "skill_water_wheel",
	"dash", "heal", "interact", "open_skills", "pause_game",
]

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		push_error("[FAIL] " + label)
		print("[FAIL] ", label)


func _run() -> void:
	print("=== Demon Slayer Build Integrity Tests ===")

	var gs := root.get_node_or_null("GameState")
	var sm := root.get_node_or_null("SaveManager")
	var gm := root.get_node_or_null("GameManager")
	_check(gs != null and sm != null and gm != null, "All split autoloads (GameState, SaveManager, GameManager) exist")

	# 1. InputMap actions exist in project.godot (no MOUSE_BUTTON_LEFT leak)
	for action_name: String in REQUIRED_ACTIONS:
		_check(InputMap.has_action(action_name), "InputMap has action: " + action_name)
	var has_lmb_on_attack := false
	for ev in InputMap.action_get_events("attack_basic"):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			has_lmb_on_attack = true
	_check(not has_lmb_on_attack, "attack_basic does not bind MOUSE_BUTTON_LEFT directly in InputMap")

	# 2. All active scenes load and instantiate cleanly
	for path: String in ACTIVE_SCENES:
		var packed := ResourceLoader.load(path) as PackedScene
		var ok := packed != null
		if ok:
			var inst := packed.instantiate()
			root.add_child(inst)
			await process_frame
			inst.queue_free()
			await process_frame
		_check(ok, "Scene loads & instantiates: " + path)

	# 3. Validate DemonEnemy & NpcInteractable texture bounds (loaded dynamically after autoloads init)
	var demon_script: Script = load("res://scripts/enemies/demon_enemy.gd")
	var npc_script: Script = load("res://scripts/world/npc_interactable.gd")
	var vfx_script: Script = load("res://scripts/vfx/vfx_effect.gd")
	var demon_configs: Dictionary = demon_script.get("CONFIGS")
	var npc_configs: Dictionary = npc_script.get("CONFIGS")

	for kind: String in demon_configs.keys():
		var cfg: Dictionary = demon_configs[kind]
		var tex: Texture2D = cfg["tex"]
		var fs: Vector2i = cfg["frame_size"]
		var tex_w := int(tex.get_size().x)
		var tex_h := int(tex.get_size().y)
		var max_idx := 0
		for anim_key: String in ["idle", "walk", "attack", "hurt"]:
			for idx: int in cfg[anim_key]:
				max_idx = maxi(max_idx, idx)
		var fits := (max_idx + 1) * fs.x <= tex_w and fs.y <= tex_h
		_check(fits, "DemonEnemy frames fit texture bounds: %s (max_idx=%d, tex=%dx%d)" % [kind, max_idx, tex_w, tex_h])

	var giyu_cfg: Dictionary = demon_configs["giyu_boss"]
	var sabito_cfg: Dictionary = demon_configs["sabito_boss"]
	_check(giyu_cfg["attack"] == [6, 7] and giyu_cfg["hurt"] == [8], "Giyu boss uses 9-frame attack/hurt indices")
	_check(sabito_cfg["attack"] == [6, 7] and sabito_cfg["hurt"] == [8], "Sabito boss uses 9-frame attack/hurt indices")

	for kind: String in npc_configs.keys():
		var cfg: Dictionary = npc_configs[kind]
		var tex: Texture2D = cfg["tex"]
		var fs: Vector2i = cfg["size"]
		var count: int = cfg["frames"]
		var fits := count * fs.x <= int(tex.get_size().x) and fs.y <= int(tex.get_size().y)
		_check(fits, "NpcInteractable frames fit texture bounds: %s" % kind)

	# 4. No duplicate stacked enemies in Act 1, 2, or 3
	for act_path: String in ["res://scenes/levels/act1_village.tscn", "res://scenes/levels/act2_training.tscn", "res://scenes/levels/act3_wisteria.tscn"]:
		var act := (ResourceLoader.load(act_path) as PackedScene).instantiate()
		root.add_child(act)
		await process_frame
		var seen: Dictionary = {}
		var dup_found := false
		var enemies_node := act.get_node_or_null("Enemies")
		if enemies_node != null:
			for enemy in enemies_node.get_children():
				var key := "%d,%d" % [int(round(enemy.position.x)), int(round(enemy.position.y))]
				if seen.has(key):
					dup_found = true
				seen[key] = enemy.name
		_check(not dup_found, "No stacked duplicate enemies in " + act_path)
		if act_path.ends_with("act3_wisteria.tscn"):
			var nezuko := act.get_node("NPCs/NezukoReunionNpc")
			_check(not nezuko.is_interactable_enabled(), "Act 3 NezukoReunionNpc is disabled before victory")
			nezuko.set_interactable_enabled(true)
			_check(nezuko.is_interactable_enabled(), "Act 3 NezukoReunionNpc enables cleanly after victory")
		act.queue_free()
		await process_frame
		gm.clear_pause_reasons()
		gs.clear_dialogue()

	# 5. Pause reason tracking drives get_tree().paused accurately
	gm.clear_pause_reasons()
	_check(not paused and not gm.is_paused(), "Tree starts unpaused after clear_pause_reasons")
	gm.pause("pause")
	gm.pause("skills")
	_check(paused and gm.is_paused(), "Tree pauses when pause reasons are active")
	gm.resume("pause")
	_check(paused, "Tree stays paused while another reason remains")
	gm.resume("skills")
	_check(not paused and not gm.is_paused(), "Tree unpauses once last reason is cleared")

	# 6. Dialogue queueing & act flag clearing
	gs.clear_dialogue()
	gs.start_dialogue([{"speaker": "A", "text": "First"}])
	gs.start_dialogue([{"speaker": "B", "text": "Queued"}])
	_check(gs.dialogue_active and not gs.is_dialogue_queue_empty(), "Second dialogue queues instead of overwriting active dialogue")
	gs.end_dialogue()
	_check(gs.dialogue_active and gs.is_dialogue_queue_empty(), "Ending first dialogue automatically starts queued dialogue")
	gs.end_dialogue()
	_check(not gs.dialogue_active and not gm.is_paused(), "Ending last queued dialogue resumes gameplay")
	gs.set_flag("act1_wave_1", true)
	gs.set_flag("act2_temple_defeated", true)
	gs.clear_act_flags(1)
	_check(not gs.get_flag("act1_wave_1", false) and gs.get_flag("act2_temple_defeated", false), "clear_act_flags clears only the targeted act flags")

	# 7. Combat physics check (Act 1): lunge, inactive boss guard, hit & death callbacks
	gs.reset_for_new_game(1)
	gm.clear_pause_reasons()
	var act1 := (ResourceLoader.load("res://scenes/levels/act1_village.tscn") as PackedScene).instantiate()
	root.add_child(act1)
	current_scene = act1
	await process_frame
	gs.end_dialogue()
	var tanjiro := act1.get_node("Tanjiro")
	var demon := act1.get_node("Enemies/Demon1")
	var giyu := act1.get_node("Enemies/GiyuBoss")

	# Hitting inactive boss must deal 0 damage
	giyu.take_damage(50.0, 1, 100.0)
	_check(is_equal_approx(giyu.hp, giyu.max_hp), "Inactive GiyuBoss ignores damage before trigger")

	# Basic attack lunge & hit on Demon1
	var start_x: float = tanjiro.global_position.x
	tanjiro.facing = 1
	tanjiro._apply_facing()
	tanjiro._perform_basic_attack()
	for i in 4:
		await physics_frame
	_check(tanjiro.global_position.x > start_x + 2.0, "Basic attack lunge moves Tanjiro forward")
	_check(is_equal_approx(tanjiro.sword_hitbox.scale.x, 1.0), "SwordHitbox does not use negative scale.x")

	tanjiro.global_position = demon.global_position - Vector2(20.0, 0.0)
	tanjiro.facing = 1
	tanjiro._apply_facing()
	tanjiro._perform_basic_attack()
	for i in 5:
		await physics_frame
	_check(demon.hp < demon.max_hp, "Tanjiro basic attack damages Demon1")

	# Atomic SaveManager round-trip on slot 3 (preserve any existing user save)
	var slot_path: String = sm.get_save_path(3)
	var had_backup := FileAccess.file_exists(slot_path)
	var backup_text := ""
	if had_backup:
		var bf := FileAccess.open(slot_path, FileAccess.READ)
		if bf != null:
			backup_text = bf.get_as_text()
			bf.close()

	act1.last_safe_pos = Vector2(321.0, 290.0)
	gs.gold = 777
	var saved_ok: bool = sm.save_to_slot(3)
	var tmp_leftover := FileAccess.file_exists(slot_path + ".tmp")
	var slot_info: Dictionary = sm.get_slot_info(3)
	_check(saved_ok and not tmp_leftover, "SaveManager writes slot atomically without leftover .tmp file")
	_check(int(slot_info.get("gold", -1)) == 777, "SaveManager persisted player gold")
	var sp: Variant = slot_info.get("safe_position", {})
	_check(sp is Dictionary and bool(sp.get("valid", false)) and is_equal_approx(float(sp.get("x", 0.0)), 321.0), "SaveManager persisted safe_position separately from player_position")

	if had_backup:
		var rf := FileAccess.open(slot_path, FileAccess.WRITE)
		if rf != null:
			rf.store_string(backup_text)
			rf.close()
	else:
		sm.delete_slot(3)

	# Enemy lethal strike on Tanjiro (checks deferred shape disable path)
	gs.hp = 1.0
	tanjiro.invuln_timer = 0.0
	demon.active_combat = true
	demon.global_position = tanjiro.global_position + Vector2(20.0, 0.0)
	demon.facing = -1
	demon._apply_facing()
	demon._enter_strike()
	for i in 5:
		await physics_frame
	_check(tanjiro.is_dead and gs.hp <= 0.0, "Enemy strike kills Tanjiro cleanly")

	# Cleanup before exit to verify zero ObjectDB leaks
	act1.queue_free()
	current_scene = null
	await process_frame
	vfx_script.call("clear_pool")
	demon_script.call("clear_cache")

	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
