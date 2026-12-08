extends Control

@onready var start_btn: Button = $CenterBox/Panel/Margin/VBox/BtnCol/StartBtn
@onready var act2_btn: Button = $CenterBox/Panel/Margin/VBox/BtnCol/Act2Btn
@onready var act3_btn: Button = $CenterBox/Panel/Margin/VBox/BtnCol/Act3Btn
@onready var quit_btn: Button = $CenterBox/Panel/Margin/VBox/BtnCol/QuitBtn


func _ready() -> void:
	start_btn.pressed.connect(func() -> void: _launch_act(1))
	act2_btn.pressed.connect(func() -> void: _launch_act(2))
	act3_btn.pressed.connect(func() -> void: _launch_act(3))
	quit_btn.pressed.connect(func() -> void: get_tree().quit())


func _launch_act(act_num: int) -> void:
	GameState.reset_for_new_game(act_num)
	GameState.go_to_act(act_num)
