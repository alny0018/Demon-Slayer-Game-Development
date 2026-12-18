extends CanvasLayer

@onready var hp_bar: ProgressBar = $HudRoot/StatsPanel/VBox/HpBar
@onready var hp_label: Label = $HudRoot/StatsPanel/VBox/HpBar/HpText
@onready var breath_bar: ProgressBar = $HudRoot/StatsPanel/VBox/BreathBar
@onready var breath_label: Label = $HudRoot/StatsPanel/VBox/BreathBar/BreathText
@onready var exp_bar: ProgressBar = $HudRoot/StatsPanel/VBox/ExpBar
@onready var info_label: Label = $HudRoot/StatsPanel/VBox/InfoRow
@onready var skills_hint_btn: Button = $HudRoot/StatsPanel/VBox/SkillsHintBtn

@onready var objective_label: Label = $HudRoot/ObjectivePanel/ObjectiveLabel
@onready var boss_panel: PanelContainer = $HudRoot/BossPanel
@onready var boss_name_label: Label = $HudRoot/BossPanel/VBox/BossName
@onready var boss_hp_bar: ProgressBar = $HudRoot/BossPanel/VBox/BossHpBar

@onready var dialogue_panel: PanelContainer = $DialoguePanel
@onready var speaker_label: Label = $DialoguePanel/Margin/VBox/SpeakerLabel
@onready var dialogue_text_label: RichTextLabel = $DialoguePanel/Margin/VBox/DialogueText

@onready var modal_overlay: ColorRect = $ModalOverlay
@onready var upgrade_panel: PanelContainer = $ModalOverlay/UpgradePanel
@onready var modal_title: Label = $ModalOverlay/UpgradePanel/Margin/VBox/HeaderRow/ModalTitle
@onready var sp_gold_label: Label = $ModalOverlay/UpgradePanel/Margin/VBox/HeaderRow/SpGoldLabel
@onready var attr_summary_label: Label = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/AttrCol/AttrSummary
@onready var vit_btn: Button = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/AttrCol/VitBtn
@onready var sword_btn: Button = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/AttrCol/SwordBtn
@onready var breath_btn: Button = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/AttrCol/BreathBtn
@onready var agi_btn: Button = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/AttrCol/AgiBtn

@onready var shop_col: VBoxContainer = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/ShopCol
@onready var shop_note_label: Label = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/ShopCol/ShopNote
@onready var buy_onigiri_btn: Button = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/ShopCol/BuyOnigiriBtn
@onready var buy_rest_btn: Button = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/ShopCol/BuyRestBtn
@onready var buy_blade_btn: Button = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/ShopCol/BuyBladeBtn
@onready var buy_scroll_btn: Button = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/ShopCol/BuyScrollBtn
@onready var buy_wheel_btn: Button = $ModalOverlay/UpgradePanel/Margin/VBox/Columns/ShopCol/BuyWheelBtn
@onready var close_upgrade_btn: Button = $ModalOverlay/UpgradePanel/Margin/VBox/CloseUpgradeBtn

@onready var end_panel: PanelContainer = $ModalOverlay/EndPanel
@onready var end_title: Label = $ModalOverlay/EndPanel/Margin/VBox/EndTitle
@onready var end_body: Label = $ModalOverlay/EndPanel/Margin/VBox/EndBody
@onready var retry_btn: Button = $ModalOverlay/EndPanel/Margin/VBox/BtnRow/RetryBtn
@onready var title_btn: Button = $ModalOverlay/EndPanel/Margin/VBox/BtnRow/TitleBtn

@onready var pause_panel: PanelContainer = $ModalOverlay/PausePanel
@onready var pause_summary: Label = $ModalOverlay/PausePanel/Margin/VBox/PauseSummary
@onready var resume_btn: Button = $ModalOverlay/PausePanel/Margin/VBox/ResumeBtn
@onready var pause_save_load_btn: Button = $ModalOverlay/PausePanel/Margin/VBox/SaveLoadBtn
@onready var pause_options_btn: Button = $ModalOverlay/PausePanel/Margin/VBox/OptionsBtn
@onready var pause_controls_btn: Button = $ModalOverlay/PausePanel/Margin/VBox/ControlsBtn
@onready var pause_restart_btn: Button = $ModalOverlay/PausePanel/Margin/VBox/RestartBtn
@onready var pause_main_menu_btn: Button = $ModalOverlay/PausePanel/Margin/VBox/MainMenuBtn

@onready var menu_modals: Control = $MenuModals

@onready var controls_label: Label = $HudRoot/ControlsBar

var pending_lines: Array = []
var line_index: int = 0
var shop_unlocked_here: bool = false
var _is_victory_screen: bool = false
var _death_timer: Timer = null


func _ready() -> void:
	_death_timer = Timer.new()
	_death_timer.one_shot = true
	_death_timer.wait_time = 0.65
	_death_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	_death_timer.timeout.connect(_show_death_screen)
	add_child(_death_timer)

	dialogue_panel.visible = false
	boss_panel.visible = false
	modal_overlay.visible = false
	upgrade_panel.visible = false
	end_panel.visible = false
	pause_panel.visible = false
	_ignore_mouse_recursive(dialogue_panel)

	GameState.stats_changed.connect(_refresh_hud)
	GameState.objective_changed.connect(_on_objective_changed)
	GameState.level_up.connect(_on_level_up)
	GameState.player_died.connect(_on_player_died)
	GameState.dialogue_requested.connect(_on_dialogue_requested)
	GameState.shop_requested.connect(open_mentor_shop)
	GameState.boss_started.connect(_on_boss_started)
	GameState.boss_hp_changed.connect(_on_boss_hp_changed)
	GameState.boss_ended.connect(_on_boss_ended)
	GameState.floating_text_requested.connect(_on_floating_text)

	skills_hint_btn.pressed.connect(func() -> void: open_skills_menu(false))
	close_upgrade_btn.pressed.connect(_close_modals)

	vit_btn.pressed.connect(func() -> void: _upgrade("vitality"))
	sword_btn.pressed.connect(func() -> void: _upgrade("sword"))
	breath_btn.pressed.connect(func() -> void: _upgrade("breathing"))
	agi_btn.pressed.connect(func() -> void: _upgrade("agility"))

	buy_onigiri_btn.pressed.connect(func() -> void: _buy("onigiri"))
	buy_rest_btn.pressed.connect(func() -> void: _buy("full_rest"))
	buy_blade_btn.pressed.connect(func() -> void: _buy("sharpen_blade"))
	buy_scroll_btn.pressed.connect(func() -> void: _buy("breathing_scroll"))
	buy_wheel_btn.pressed.connect(func() -> void: _buy("water_wheel_manual"))

	retry_btn.pressed.connect(_on_retry_pressed)
	title_btn.pressed.connect(_on_title_pressed)

	resume_btn.pressed.connect(_close_modals)
	pause_save_load_btn.pressed.connect(func() -> void: menu_modals.open_save_load(true))
	pause_options_btn.pressed.connect(func() -> void: menu_modals.open_options())
	pause_controls_btn.pressed.connect(func() -> void: menu_modals.open_controls())
	pause_restart_btn.pressed.connect(_on_restart_act_pressed)
	pause_main_menu_btn.pressed.connect(_on_title_pressed)
	menu_modals.save_loaded.connect(func() -> void: _close_modals())

	_refresh_hud()
	_on_objective_changed(GameState.current_objective)


func _unhandled_input(event: InputEvent) -> void:
	if dialogue_panel.visible:
		if event is InputEventKey and (event as InputEventKey).echo:
			return
		var is_click: bool = event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
		var advance: bool = (
			event.is_action_pressed("ui_accept")
			or event.is_action_pressed("jump")
			or event.is_action_pressed("interact")
			or is_click
		)
		if advance:
			get_viewport().set_input_as_handled()
			_advance_dialogue()
		return

	if event.is_action_pressed("open_skills") and not end_panel.visible and not pause_panel.visible and not menu_modals.is_any_open():
		get_viewport().set_input_as_handled()
		if upgrade_panel.visible:
			_close_modals()
		else:
			open_skills_menu(false)
		return

	if event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		if menu_modals.is_any_open():
			menu_modals.close_all()
		elif upgrade_panel.visible:
			_close_modals()
		elif pause_panel.visible:
			_close_modals()
		elif not end_panel.visible:
			_show_pause_menu()


func _ignore_mouse_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse_recursive(child)


func _refresh_hud() -> void:
	var max_hp := GameState.get_max_hp()
	hp_bar.max_value = max_hp
	hp_bar.value = GameState.hp
	hp_label.text = "HP: %d / %d" % [int(ceil(GameState.hp)), int(max_hp)]

	var max_b := GameState.get_max_breath()
	breath_bar.max_value = max_b
	breath_bar.value = GameState.breath
	breath_label.text = "Water Breath: %d / %d" % [int(floor(GameState.breath)), int(max_b)]

	exp_bar.max_value = GameState.exp_to_next
	exp_bar.value = GameState.exp

	info_label.text = "Lv.%d  |  Gold: %dG  |  Onigiri [H]: %d" % [GameState.level, GameState.gold, GameState.onigiri_count]
	if GameState.skill_points > 0:
		skills_hint_btn.text = "[U] Upgrade Skills (%d PT!)" % GameState.skill_points
		skills_hint_btn.modulate = Color(1.0, 0.9, 0.4)
	else:
		skills_hint_btn.text = "[U] Skills & Stats"
		skills_hint_btn.modulate = Color.WHITE

	var wheel_txt := "L: Water Wheel | " if GameState.water_wheel_unlocked else ""
	controls_label.text = "A/D: Move | Space: Jump | J/Click: Slash | K: Water Slash | %sShift: Dash | H: Heal | E: Interact | U: Skills | Esc: Pause" % wheel_txt

	if upgrade_panel.visible:
		_refresh_upgrade_panel()


func _on_objective_changed(text: String) -> void:
	objective_label.text = "Act %d Objective:\n%s" % [GameState.current_act, text]


func _on_level_up(new_level: int) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		_on_floating_text(player.global_position + Vector2(0.0, -56.0), "LEVEL UP! Lv.%d (+1 Skill Pt)" % new_level, Color(1.0, 0.92, 0.35))
	_refresh_hud()


func _on_dialogue_requested(lines: Array) -> void:
	pending_lines = lines.duplicate()
	line_index = 0
	dialogue_panel.visible = true
	_show_current_line()


func _show_current_line() -> void:
	if line_index >= pending_lines.size():
		dialogue_panel.visible = false
		GameState.end_dialogue()
		return
	var entry: Dictionary = pending_lines[line_index]
	speaker_label.text = str(entry.get("speaker", "Narrator"))
	dialogue_text_label.text = str(entry.get("text", ""))


func _advance_dialogue() -> void:
	line_index += 1
	_show_current_line()


func open_mentor_shop() -> void:
	open_skills_menu(true)


func open_skills_menu(with_shop: bool) -> void:
	shop_unlocked_here = with_shop
	GameManager.pause("skills")
	GameManager.resume("pause")
	modal_overlay.visible = true
	upgrade_panel.visible = true
	end_panel.visible = false
	pause_panel.visible = false
	_refresh_upgrade_panel()


func _refresh_upgrade_panel() -> void:
	modal_title.text = "Urokodaki's Mentor Shop & Training" if shop_unlocked_here else "Tanjiro's Training & Attributes"
	sp_gold_label.text = "Skill Points: %d   |   Gold: %dG" % [GameState.skill_points, GameState.gold]

	var blade_type := "Black Nichirin" if GameState.black_nichirin_unlocked else "Standard Katana"
	attr_summary_label.text = (
		"Level: %d (%d/%d EXP)\n"
		+ "Blade: %s (DMG: %d)\n"
		+ "Water Slash: %d DMG  |  Water Wheel: %s\n"
		+ "Max HP: %d  |  Max Breath: %d  |  Speed: %d"
	) % [
		GameState.level, GameState.exp, GameState.exp_to_next,
		blade_type, int(GameState.get_attack_damage()),
		int(GameState.get_water_slash_damage()),
		str(int(GameState.get_water_wheel_damage())) + " DMG" if GameState.water_wheel_unlocked else "Locked",
		int(GameState.get_max_hp()), int(GameState.get_max_breath()), int(GameState.get_move_speed()),
	]

	var has_sp := GameState.skill_points > 0
	vit_btn.disabled = not has_sp
	sword_btn.disabled = not has_sp
	breath_btn.disabled = not has_sp
	agi_btn.disabled = not has_sp

	vit_btn.text = "Vitality (Rank %d) — +25 Max HP [1 SP]" % GameState.vitality_rank
	sword_btn.text = "Sword Mastery (Rank %d) — +7 DMG [1 SP]" % GameState.sword_rank
	breath_btn.text = "Water Breathing (Rank %d) — +20 Breath & Skill DMG [1 SP]" % GameState.breathing_rank
	agi_btn.text = "Agility (Rank %d) — +Speed & Faster Dash [1 SP]" % GameState.agility_rank

	shop_col.visible = true
	shop_note_label.text = "Spend Gold with Mentor Urokodaki:" if shop_unlocked_here else "Visit Urokodaki or a Supply Shrine to buy items:"
	var full_vitals := GameState.hp >= GameState.get_max_hp() and GameState.breath >= GameState.get_max_breath()
	buy_onigiri_btn.disabled = (not shop_unlocked_here) or GameState.gold < 25
	buy_rest_btn.disabled = (not shop_unlocked_here) or GameState.gold < 35 or full_vitals
	buy_blade_btn.disabled = (not shop_unlocked_here) or GameState.gold < 60
	buy_scroll_btn.disabled = (not shop_unlocked_here) or GameState.gold < 75
	if GameState.water_wheel_unlocked:
		buy_wheel_btn.text = "Second Form: Water Wheel — Learned!"
		buy_wheel_btn.disabled = true
	else:
		buy_wheel_btn.text = "Learn Water Wheel [L] — 100G"
		buy_wheel_btn.disabled = (not shop_unlocked_here) or GameState.gold < 100


func _upgrade(attr_name: String) -> void:
	GameState.upgrade_attribute(attr_name)
	_refresh_upgrade_panel()


func _buy(item_id: String) -> void:
	GameState.buy_shop_item(item_id)
	_refresh_upgrade_panel()


func _close_modals() -> void:
	modal_overlay.visible = false
	upgrade_panel.visible = false
	end_panel.visible = false
	pause_panel.visible = false
	if menu_modals.is_any_open():
		menu_modals.close_all()
	GameManager.resume("skills")
	GameManager.resume("pause")
	GameManager.resume("end_screen")


func _show_pause_menu() -> void:
	GameManager.pause("pause")
	modal_overlay.visible = true
	upgrade_panel.visible = false
	end_panel.visible = false
	pause_panel.visible = true
	pause_summary.text = "Act %d — Lv.%d  |  Playtime: %s  |  Gold: %dG" % [
		GameState.current_act,
		GameState.level,
		GameState.format_playtime(GameState.playtime_seconds),
		GameState.gold,
	]


func _on_player_died() -> void:
	if _death_timer != null:
		_death_timer.start()


func _show_death_screen() -> void:
	if not is_inside_tree() or GameState.hp > 0.0:
		return
	_is_victory_screen = false
	GameManager.pause("end_screen")
	modal_overlay.visible = true
	upgrade_panel.visible = false
	pause_panel.visible = false
	end_panel.visible = true
	end_title.text = "You Were Overwhelmed..."
	end_body.text = "Do not give up—Nezuko is counting on you!\nRetry Act %d with your current level and upgrades." % GameState.current_act
	retry_btn.text = "Retry Act"


func show_victory_screen() -> void:
	_is_victory_screen = true
	GameManager.pause("end_screen")
	modal_overlay.visible = true
	upgrade_panel.visible = false
	pause_panel.visible = false
	end_panel.visible = true
	end_title.text = "Demon Slayer Corps — Journey Milestone Complete!"
	end_body.text = (
		"Tanjiro survived Final Selection, defeated the Hand Demon,\n"
		+ "reunited with Nezuko, and received his Black Nichirin Sword!\n\n"
		+ "Final Level: %d  |  Demons Slain: %d  |  Gold: %dG"
	) % [GameState.level, GameState.demons_slain, GameState.gold]
	retry_btn.text = "Play Again (Act I)"


func _on_retry_pressed() -> void:
	if _is_victory_screen:
		_is_victory_screen = false
		GameState.reset_for_new_game(1)
		GameManager.go_to_act(1)
	else:
		_on_restart_act_pressed()


func _on_restart_act_pressed() -> void:
	GameState.clear_act_flags(GameState.current_act)
	GameState.reset_vitals()
	GameManager.go_to_act(GameState.current_act)


func _on_title_pressed() -> void:
	_is_victory_screen = false
	GameManager.go_to_title()


func _on_boss_started(b_name: String, max_hp: float) -> void:
	boss_panel.visible = true
	boss_name_label.text = b_name
	boss_hp_bar.max_value = max_hp
	boss_hp_bar.value = max_hp


func _on_boss_hp_changed(hp_val: float, max_hp: float) -> void:
	boss_hp_bar.max_value = max_hp
	boss_hp_bar.value = hp_val


func _on_boss_ended() -> void:
	boss_panel.visible = false


func _on_floating_text(world_pos: Vector2, text: String, color: Color) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.z_index = 60
	lbl.position = world_pos - Vector2(40.0, 0.0)
	lbl.custom_minimum_size = Vector2(80.0, 20.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_font_size_override("font_size", 11)
	root.add_child(lbl)

	var tween := lbl.create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", lbl.position.y - 24.0, 0.75)
	tween.tween_property(lbl, "modulate:a", 0.0, 0.75).set_delay(0.25)
	tween.chain().tween_callback(lbl.queue_free)
