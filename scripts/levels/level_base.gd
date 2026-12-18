class_name LevelBase
extends Node2D

const ENEMY_SCENE := preload("res://scenes/enemies/demon_enemy.tscn")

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
	var saved_safe := GameState.consume_pending_safe_position()
	if saved_pos != Vector2.INF and player != null:
		player.global_position = saved_pos
	if saved_safe != Vector2.INF:
		last_safe_pos = saved_safe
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


func register_checkpoint(x_pos: float, y_pos: float, label: String) -> void:
	var area := Area2D.new()
	area.position = Vector2(x_pos, y_pos)
	area.collision_layer = 0
	area.collision_mask = 2

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(48.0, 96.0)
	col.shape = shape
	area.add_child(col)

	var post := ColorRect.new()
	post.position = Vector2(-3.0, -44.0)
	post.size = Vector2(6.0, 44.0)
	post.color = Color(0.28, 0.22, 0.16, 0.9)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(post)

	var lantern := ColorRect.new()
	lantern.position = Vector2(-7.0, -54.0)
	lantern.size = Vector2(14.0, 14.0)
	lantern.color = Color(0.35, 0.85, 1.0, 0.85)
	lantern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(lantern)

	area.body_entered.connect(func(body: Node2D) -> void:
		if not body.is_in_group("player"):
			return
		area.set_deferred("monitoring", false)
		last_safe_pos = Vector2(x_pos, y_pos - 16.0)
		lantern.color = Color(0.98, 0.88, 0.4, 1.0)
		GameState.heal(20.0)
		GameState.breath = minf(GameState.get_max_breath(), GameState.breath + 30.0)
		GameState.stats_changed.emit()
		GameState.floating_text_requested.emit(Vector2(x_pos, y_pos - 68.0), "Checkpoint: %s" % label, Color(0.45, 0.92, 1.0))
	)
	add_child(area)


func spawn_enemy(kind: String, pos: Vector2, patrol_dist: float = 110.0) -> CharacterBody2D:
	var enemy := ENEMY_SCENE.instantiate() as CharacterBody2D
	enemy.set("enemy_kind", kind)
	enemy.set("patrol_distance", patrol_dist)
	enemy.position = pos
	var parent_node := get_node_or_null("Enemies")
	if parent_node == null:
		parent_node = self
	parent_node.add_child(enemy)
	return enemy


func add_ambush_encounter(trigger_x: float, flag_name: String, specs: Array, objective_text: String = "") -> void:
	if GameState.get_flag(flag_name, false):
		return
	var area := Area2D.new()
	area.position = Vector2(trigger_x, 200.0)
	area.collision_layer = 0
	area.collision_mask = 2

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(40.0, 420.0)
	col.shape = shape
	area.add_child(col)

	area.body_entered.connect(func(body: Node2D) -> void:
		if not body.is_in_group("player"):
			return
		area.set_deferred("monitoring", false)
		GameState.set_flag(flag_name, true)
		for spec: Dictionary in specs:
			spawn_enemy(str(spec.get("kind", "purple_demon")), spec.get("pos", Vector2(trigger_x + 140.0, 280.0)), float(spec.get("patrol", 120.0)))
		if objective_text != "":
			GameState.set_objective(objective_text)
		GameState.floating_text_requested.emit(body.global_position + Vector2(0.0, -56.0), "Demon Ambush!", Color(1.0, 0.45, 0.45))
	)
	add_child(area)


func start_wave_survival(waves: Array, on_complete: Callable, wave_prefix: String = "Wave") -> void:
	if waves.is_empty():
		on_complete.call()
		return
	_run_wave_index(waves, 0, on_complete, wave_prefix)


func _run_wave_index(waves: Array, idx: int, on_complete: Callable, wave_prefix: String) -> void:
	if not is_inside_tree() or GameState.hp <= 0.0:
		return
	if idx >= waves.size():
		on_complete.call()
		return
	var wave: Dictionary = waves[idx]
	var specs: Array = wave.get("enemies", [])
	var title: String = str(wave.get("title", "%s %d/%d" % [wave_prefix, idx + 1, waves.size()]))
	var obj: String = str(wave.get("objective", "Defeat all demons (%s)!" % title))
	GameState.set_objective(obj)
	if player != null:
		GameState.floating_text_requested.emit(player.global_position + Vector2(0.0, -64.0), title, Color(1.0, 0.78, 0.35))

	var remaining := [0]
	for spec: Dictionary in specs:
		remaining[0] += 1
		var enemy := spawn_enemy(str(spec.get("kind", "purple_demon")), spec.get("pos", Vector2(400.0, 280.0)), float(spec.get("patrol", 140.0)))
		enemy.defeated.connect(func(_e: Node2D) -> void:
			remaining[0] -= 1
			if remaining[0] <= 0:
				if not is_inside_tree() or GameState.hp <= 0.0:
					return
				var timer := get_tree().create_timer(1.6, false)
				timer.timeout.connect(func() -> void:
					if not is_inside_tree() or GameState.hp <= 0.0:
						return
					GameState.heal(15.0)
					GameState.breath = minf(GameState.get_max_breath(), GameState.breath + 35.0)
					GameState.stats_changed.emit()
					_run_wave_index(waves, idx + 1, on_complete, wave_prefix)
				)
		, CONNECT_ONE_SHOT)
