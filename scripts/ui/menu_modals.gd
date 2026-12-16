extends Control

signal closed
signal save_loaded

@onready var save_load_panel: PanelContainer = $Center/SaveLoadPanel
@onready var save_load_title: Label = $Center/SaveLoadPanel/Margin/VBox/Header/Title
@onready var save_status_label: Label = $Center/SaveLoadPanel/Margin/VBox/StatusLabel
@onready var slots_container: VBoxContainer = $Center/SaveLoadPanel/Margin/VBox/SlotsList
@onready var save_back_btn: Button = $Center/SaveLoadPanel/Margin/VBox/BackBtn

@onready var options_panel: PanelContainer = $Center/OptionsPanel
@onready var master_slider: HSlider = $Center/OptionsPanel/Margin/VBox/MasterRow/Slider
@onready var master_value: Label = $Center/OptionsPanel/Margin/VBox/MasterRow/Value
@onready var music_slider: HSlider = $Center/OptionsPanel/Margin/VBox/MusicRow/Slider
@onready var music_value: Label = $Center/OptionsPanel/Margin/VBox/MusicRow/Value
@onready var sfx_slider: HSlider = $Center/OptionsPanel/Margin/VBox/SfxRow/Slider
@onready var sfx_value: Label = $Center/OptionsPanel/Margin/VBox/SfxRow/Value
@onready var test_sfx_btn: Button = $Center/OptionsPanel/Margin/VBox/BtnRow/TestSfxBtn
@onready var reset_audio_btn: Button = $Center/OptionsPanel/Margin/VBox/BtnRow/ResetBtn
@onready var options_back_btn: Button = $Center/OptionsPanel/Margin/VBox/BtnRow/BackBtn

@onready var controls_panel: PanelContainer = $Center/ControlsPanel
@onready var controls_columns: HBoxContainer = $Center/ControlsPanel/Margin/VBox/Columns
@onready var controls_back_btn: Button = $Center/ControlsPanel/Margin/VBox/BackBtn

var _allow_save: bool = false
var _syncing_sliders: bool = false


func _ready() -> void:
	theme = UITheme.get_theme()
	visible = false
	save_load_panel.visible = false
	options_panel.visible = false
	controls_panel.visible = false

	save_back_btn.pressed.connect(close_all)
	options_back_btn.pressed.connect(close_all)
	controls_back_btn.pressed.connect(close_all)

	master_slider.value_changed.connect(func(v: float) -> void: _on_volume_changed("Master", v))
	music_slider.value_changed.connect(func(v: float) -> void: _on_volume_changed("Music", v))
	sfx_slider.value_changed.connect(func(v: float) -> void: _on_volume_changed("SFX", v))
	test_sfx_btn.pressed.connect(func() -> void: GameState.play_sfx("water"))
	reset_audio_btn.pressed.connect(_on_reset_audio)

	_build_controls_guide()


func is_any_open() -> bool:
	return visible and (save_load_panel.visible or options_panel.visible or controls_panel.visible)


func open_save_load(allow_save: bool) -> void:
	_allow_save = allow_save
	_show_only(save_load_panel)
	save_load_title.text = "Save / Load Game" if allow_save else "Load Saved Game"
	save_status_label.text = "Select a slot to save or load your journey." if allow_save else "Select a saved slot to continue your journey."
	_refresh_save_slots()


func open_options() -> void:
	_show_only(options_panel)
	_sync_volume_sliders()


func open_controls() -> void:
	_show_only(controls_panel)


func close_all() -> void:
	visible = false
	save_load_panel.visible = false
	options_panel.visible = false
	controls_panel.visible = false
	closed.emit()


func _show_only(panel: Control) -> void:
	visible = true
	save_load_panel.visible = (panel == save_load_panel)
	options_panel.visible = (panel == options_panel)
	controls_panel.visible = (panel == controls_panel)


func _refresh_save_slots() -> void:
	for child in slots_container.get_children():
		child.queue_free()

	for info: Dictionary in GameState.get_all_save_slots():
		var slot: int = int(info.get("slot", 1))
		var is_empty: bool = bool(info.get("empty", true))

		var card := PanelContainer.new()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var text_col := VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.add_theme_constant_override("separation", 3)
		row.add_child(text_col)

		var title_lbl := Label.new()
		title_lbl.add_theme_font_size_override("font_size", 15)
		var detail_lbl := Label.new()
		detail_lbl.add_theme_font_size_override("font_size", 12)

		if is_empty:
			title_lbl.text = "Slot %d — Empty" % slot
			title_lbl.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82, 0.85))
			detail_lbl.text = "No saved data in this slot."
			detail_lbl.add_theme_color_override("font_color", Color(0.55, 0.62, 0.72, 0.75))
		else:
			var act_name := str(info.get("act_name", "Act %d" % int(info.get("act", 1))))
			var lv := int(info.get("level", 1))
			var playtime_str := GameState.format_playtime(float(info.get("playtime_seconds", 0.0)))
			var timestamp := str(info.get("timestamp", "--"))
			title_lbl.text = "Slot %d — %s" % [slot, act_name]
			title_lbl.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0, 1.0))
			detail_lbl.text = "Level %d   |   Playtime: %s   |   Saved: %s" % [lv, playtime_str, timestamp]
			detail_lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96, 0.95))

		text_col.add_child(title_lbl)
		text_col.add_child(detail_lbl)

		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 6)
		btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(btn_row)

		if _allow_save:
			var save_btn := Button.new()
			save_btn.text = "Save"
			save_btn.custom_minimum_size = Vector2(72, 34)
			save_btn.pressed.connect(func() -> void: _on_save_slot(slot))
			btn_row.add_child(save_btn)

		var load_btn := Button.new()
		load_btn.text = "Load"
		load_btn.custom_minimum_size = Vector2(72, 34)
		load_btn.disabled = is_empty
		load_btn.pressed.connect(func() -> void: _on_load_slot(slot))
		btn_row.add_child(load_btn)

		var del_btn := Button.new()
		del_btn.text = "Delete"
		del_btn.custom_minimum_size = Vector2(72, 34)
		del_btn.disabled = is_empty
		del_btn.pressed.connect(func() -> void: _on_delete_slot(slot))
		btn_row.add_child(del_btn)

		slots_container.add_child(card)


func _on_save_slot(slot: int) -> void:
	if GameState.save_to_slot(slot):
		GameState.play_sfx("water")
		save_status_label.text = "Saved progress to Slot %d." % slot
		_refresh_save_slots()
	else:
		save_status_label.text = "Failed to save to Slot %d." % slot


func _on_load_slot(slot: int) -> void:
	if GameState.load_from_slot(slot):
		save_loaded.emit()
	else:
		save_status_label.text = "Could not load Slot %d." % slot


func _on_delete_slot(slot: int) -> void:
	if GameState.delete_slot(slot):
		save_status_label.text = "Deleted Slot %d." % slot
		_refresh_save_slots()


func _sync_volume_sliders() -> void:
	_syncing_sliders = true
	master_slider.value = round(GameState.master_volume * 100.0)
	music_slider.value = round(GameState.music_volume * 100.0)
	sfx_slider.value = round(GameState.sfx_volume * 100.0)
	_update_volume_labels()
	_syncing_sliders = false


func _on_volume_changed(bus_name: String, slider_val: float) -> void:
	if _syncing_sliders:
		return
	GameState.set_bus_volume(bus_name, slider_val / 100.0, true)
	_update_volume_labels()


func _on_reset_audio() -> void:
	GameState.set_bus_volume("Master", 1.0, false)
	GameState.set_bus_volume("Music", 0.8, false)
	GameState.set_bus_volume("SFX", 0.9, true)
	_sync_volume_sliders()
	GameState.play_sfx("water")


func _update_volume_labels() -> void:
	master_value.text = "%d%%" % int(round(master_slider.value))
	music_value.text = "%d%%" % int(round(music_slider.value))
	sfx_value.text = "%d%%" % int(round(sfx_slider.value))


func _build_controls_guide() -> void:
	for child in controls_columns.get_children():
		child.queue_free()

	var sections := [
		{
			"title": "Movement",
			"items": [
				["Move Left / Right", "A / D  or  Left / Right"],
				["Jump", "Space,  W,  or  Up"],
				["Drop Through Platform", "S  or  Down"],
				["Dash (Evade)", "Shift"],
			],
		},
		{
			"title": "Combat & Actions",
			"items": [
				["Sword Slash", "J,  Z,  or  Left Click"],
				["Water Surface Slash", "K  or  X"],
				["Water Wheel (Unlock)", "L  or  C"],
				["Eat Onigiri (+50 HP)", "H  or  Q"],
				["Interact / Talk / Shop", "E"],
				["Skills & Attributes", "U  or  Tab"],
				["Pause / Back", "Esc"],
			],
		},
	]

	for sec: Dictionary in sections:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 8)

		var header := Label.new()
		header.text = str(sec["title"])
		header.add_theme_font_size_override("font_size", 16)
		header.add_theme_color_override("font_color", Color(0.98, 0.86, 0.48, 1.0))
		col.add_child(header)

		for pair: Array in sec["items"]:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)

			var action_lbl := Label.new()
			action_lbl.text = str(pair[0])
			action_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			action_lbl.add_theme_font_size_override("font_size", 13)
			action_lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.98, 1.0))

			var key_lbl := Label.new()
			key_lbl.text = str(pair[1])
			key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			key_lbl.add_theme_font_size_override("font_size", 13)
			key_lbl.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0, 1.0))

			row.add_child(action_lbl)
			row.add_child(key_lbl)
			col.add_child(row)

		controls_columns.add_child(col)
