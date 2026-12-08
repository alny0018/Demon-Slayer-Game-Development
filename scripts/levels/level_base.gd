class_name LevelBase
extends Node2D 

@export var stage_width: float = 2200.0
@export var stage_top: float = 0.0
@export var stage_bottom: float = 360.0
@export var platform_top_color: Color = Color(0.32, 0.45, 0.62, 1.0)
@export var platform_body_color: Color = Color(0.11, 0.12, 0.18, 0.94)

@onready var player: CharacterBody2D = $Tanjiro
@onready var game_ui: CanvasLayer = $GameUI

var last_safe_pos: Vector2 = Vector2(90, 290)


func _ready() -> void:
	_setup_world_boundaries()
	_decorate_platforms()
	if player != null and player.has_method("set_camera_limits"):
		player.set_camera_limits(0, int(stage_top), int(stage_width), int(stage_bottom))
	var saved_pos := GameState.consume_pending_player_position()
	if saved_pos != Vector2.INF and player != null:
		player.global_position = saved_pos
		last_safe_pos = saved_pos
	_on_act_ready()
	GameState.clear_pending_load()


func _physics_process(_delta: float) -> void:
	if player == null or player.get("is_dead"):
		return
	if player.is_on_floor():
		last_safe_pos = player.global_position
	elif player.global_position.y > stage_bottom + 90.0:
		player.global_position = last_safe_pos + Vector2(0.0, -16.0)
		player.velocity = Vector2.ZERO
		if player.has_method("take_damage"):
			player.take_damage(10.0, 0)


func _on_act_ready() -> void:
	pass


func _setup_world_boundaries() -> void:
	var walls := StaticBody2D.new()
	walls.name = "WorldBounds"
	walls.collision_layer = 1
	walls.collision_mask = 0
	add_child(walls)

	for x_pos: float in [-16.0, stage_width + 16.0]:
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(32.0, 800.0)
		col.shape = shape
		col.position = Vector2(x_pos, 160.0)
		walls.add_child(col)


func _decorate_platforms() -> void:
	_decorate_platform_group("Platforms", false)
	_decorate_platform_group("OneWayPlatforms", true)


func _decorate_platform_group(node_name: String, is_one_way: bool) -> void:
	var platforms_node := get_node_or_null(node_name)
	if platforms_node == null:
		return
	for child in platforms_node.get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			var rect_shape: RectangleShape2D = child.shape
			var sz := rect_shape.size
			var half := sz * 0.5

			var body_rect := ColorRect.new()
			body_rect.position = -half
			body_rect.size = sz
			body_rect.color = Color(platform_body_color.r, platform_body_color.g, platform_body_color.b, 0.82 if is_one_way else platform_body_color.a)
			body_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			child.add_child(body_rect)

			var top_trim := ColorRect.new()
			top_trim.position = -half
			top_trim.size = Vector2(sz.x, minf(5.0, sz.y))
			top_trim.color = platform_top_color
			top_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
			child.add_child(top_trim)

			if is_one_way:
				var bottom_line := ColorRect.new()
				bottom_line.position = Vector2(-half.x, half.y - 2.0)
				bottom_line.size = Vector2(sz.x, 2.0)
				bottom_line.color = Color(platform_top_color.r, platform_top_color.g, platform_top_color.b, 0.35)
				bottom_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
				child.add_child(bottom_line)
