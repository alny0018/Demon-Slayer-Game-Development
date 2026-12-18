extends Control

@onready var main_col: VBoxContainer = $CenterBox/Panel/Margin/VBox/MainCol
@onready var continue_btn: Button = $CenterBox/Panel/Margin/VBox/MainCol/ContinueBtn
@onready var play_btn: Button = $CenterBox/Panel/Margin/VBox/MainCol/PlayBtn
@onready var save_load_btn: Button = $CenterBox/Panel/Margin/VBox/MainCol/SaveLoadBtn
@onready var options_btn: Button = $CenterBox/Panel/Margin/VBox/MainCol/OptionsBtn
@onready var controls_btn: Button = $CenterBox/Panel/Margin/VBox/MainCol/ControlsBtn
@onready var quit_btn: Button = $CenterBox/Panel/Margin/VBox/MainCol/QuitBtn

@onready var act_col: VBoxContainer = $CenterBox/Panel/Margin/VBox/ActCol
@onready var act1_btn: Button = $CenterBox/Panel/Margin/VBox/ActCol/Act1Btn
@onready var act2_btn: Button = $CenterBox/Panel/Margin/VBox/ActCol/Act2Btn
@onready var act3_btn: Button = $CenterBox/Panel/Margin/VBox/ActCol/Act3Btn
@onready var act_back_btn: Button = $CenterBox/Panel/Margin/VBox/ActCol/ActBackBtn

@onready var menu_modals: Control = $MenuModals


func _ready() -> void:
	GameManager.clear_pause_reasons()
	_refresh_continue_button()

	continue_btn.pressed.connect(_on_continue_pressed)
	play_btn.pressed.connect(func() -> void: _show_act_select(true))
	save_load_btn.pressed.connect(func() -> void: menu_modals.open_save_load(false))
	options_btn.pressed.connect(func() -> void: menu_modals.open_options())
	controls_btn.pressed.connect(func() -> void: menu_modals.open_controls())
	quit_btn.pressed.connect(func() -> void: get_tree().quit())

	act1_btn.pressed.connect(func() -> void: _launch_act(1))
	act2_btn.pressed.connect(func() -> void: _launch_act(2))
	act3_btn.pressed.connect(func() -> void: _launch_act(3))
	act_back_btn.pressed.connect(func() -> void: _show_act_select(false))

	menu_modals.closed.connect(_refresh_continue_button)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if menu_modals.is_any_open():
			get_viewport().set_input_as_handled()
			menu_modals.close_all()
		elif act_col.visible:
			get_viewport().set_input_as_handled()
			_show_act_select(false)


func _refresh_continue_button() -> void:
	var recent_slot := SaveManager.get_most_recent_slot()
	if recent_slot == -1:
		continue_btn.disabled = true
		continue_btn.text = "Continue (No Saved Game)"
	else:
		var info := SaveManager.get_slot_info(recent_slot)
		var act_num := int(info.get("act", 1))
		var lv := int(info.get("level", 1))
		continue_btn.disabled = false
		continue_btn.text = "Continue — Slot %d (Act %d, Lv.%d)" % [recent_slot, act_num, lv]


func _show_act_select(show_acts: bool) -> void:
	main_col.visible = not show_acts
	act_col.visible = show_acts


func _on_continue_pressed() -> void:
	var recent_slot := SaveManager.get_most_recent_slot()
	if recent_slot != -1:
		SaveManager.load_from_slot(recent_slot)


func _launch_act(act_num: int) -> void:
	GameState.reset_for_new_game(act_num)
	GameManager.go_to_act(act_num)
