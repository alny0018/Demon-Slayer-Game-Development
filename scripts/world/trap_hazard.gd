extends Area2D

@export var damage: float = 15.0

var cooldown: float = 0.0
@onready var scent_line: Line2D = $ScentWarning


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if GameState.dialogue_active or GameManager.is_paused():
		return
	if cooldown > 0.0:
		cooldown = maxf(0.0, cooldown - delta)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		var dist := global_position.distance_to(player.global_position)
		scent_line.modulate.a = clampf(1.0 - (dist / 160.0), 0.15, 0.95)


func _on_body_entered(body: Node2D) -> void:
	if GameState.dialogue_active or GameManager.is_paused() or cooldown > 0.0:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		cooldown = 0.9
		var push_dir := -1 if body.global_position.x < global_position.x else 1
		body.take_damage(damage, push_dir)
		GameState.floating_text_requested.emit(global_position + Vector2(0.0, -34.0), "Trap!", Color(1.0, 0.55, 0.25))
