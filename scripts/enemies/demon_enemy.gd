class_name DemonEnemy
extends CharacterBody2D

signal defeated(enemy: Node2D)

enum State { PATROL, CHASE, WINDUP, STRIKE, RECOVER, HURT, DEAD }

const GRAVITY := 980.0
const CULL_DISTANCE_X := 950.0

static var _frames_cache: Dictionary = {}

const CONFIGS := {
	"purple_demon": {
		"title": "Lesser Demon",
		"tex": preload("res://Assets/Effects/demon_footsoldier_purple_sheet.png"),
		"frame_size": Vector2i(54, 52),
		"idle": [0], "walk": [0, 1, 2, 3], "attack": [2, 3], "hurt": [0],
		"hp": 55.0, "damage": 12.0, "speed": 78.0, "exp": 35, "gold": 18,
		"attack_range": 42.0, "aggro_range": 240.0, "vfx": "blood_slash", "scale": 1.0, "boss": false,
	},
	"red_demon": {
		"title": "Crimson Demon",
		"tex": preload("res://Assets/Effects/demon_footsoldier_red_sheet.png"),
		"frame_size": Vector2i(54, 52),
		"idle": [0], "walk": [0, 1, 2, 3], "attack": [2, 3], "hurt": [0],
		"hp": 85.0, "damage": 16.0, "speed": 108.0, "exp": 55, "gold": 28,
		"attack_range": 44.0, "aggro_range": 270.0, "vfx": "blood_slash", "scale": 1.0, "boss": false,
	},
	"blood_demon": {
		"title": "Temple Demon",
		"tex": preload("res://Assets/Effects/blood_demon_sheet.png"),
		"frame_size": Vector2i(72, 72),
		"idle": [0, 1], "walk": [2, 3, 4, 5], "attack": [6, 7, 8], "hurt": [9],
		"hp": 190.0, "damage": 20.0, "speed": 94.0, "exp": 110, "gold": 65,
		"attack_range": 52.0, "aggro_range": 320.0, "vfx": "blood_slash", "scale": 1.05, "boss": false,
	},
	"hand_demon": {
		"title": "Hand Demon — Final Selection Boss",
		"tex": preload("res://Assets/Effects/meat_eater_sheet.png"),
		"frame_size": Vector2i(54, 52),
		"idle": [0], "walk": [0, 1, 2, 3], "attack": [2, 3], "hurt": [0],
		"hp": 460.0, "damage": 26.0, "speed": 88.0, "exp": 320, "gold": 220,
		"attack_range": 72.0, "aggro_range": 460.0, "vfx": "explosion", "scale": 1.35, "boss": true,
	},
	"giyu_boss": {
		"title": "Giyu Tomioka — Water Hashira",
		"tex": preload("res://Assets/Characters/giyu_sheet.png"),
		"frame_size": Vector2i(54, 52),
		"idle": [0, 1], "walk": [2, 3, 4, 5], "attack": [6, 7], "hurt": [8],
		"hp": 140.0, "damage": 13.0, "speed": 115.0, "exp": 80, "gold": 45,
		"attack_range": 48.0, "aggro_range": 380.0, "vfx": "water_slash", "scale": 1.05, "boss": true,
	},
	"sabito_boss": {
		"title": "Sabito — Guardian of Mt. Sagiri",
		"tex": preload("res://Assets/Characters/sabito_sheet.png"),
		"frame_size": Vector2i(54, 52),
		"idle": [0, 1], "walk": [2, 3, 4, 5], "attack": [6, 7], "hurt": [8],
		"hp": 210.0, "damage": 18.0, "speed": 135.0, "exp": 130, "gold": 80,
		"attack_range": 48.0, "aggro_range": 400.0, "vfx": "hit", "scale": 1.05, "boss": true,
	},
}

@export var enemy_kind: String = "purple_demon"
@export var is_boss_override: bool = false
@export var custom_title: String = ""
@export var patrol_distance: float = 95.0
@export var active_combat: bool = true

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D
@onready var floor_check: RayCast2D = $FloorCheck
@onready var hp_bar_bg: ColorRect = $HpBarBg
@onready var hp_bar_fill: ColorRect = $HpBarBg/HpBarFill

var max_hp: float = 55.0
var hp: float = 55.0
var damage: float = 12.0
var move_speed: float = 78.0
var exp_reward: int = 35
var gold_reward: int = 18
var attack_range: float = 42.0
var aggro_range: float = 240.0
var attack_vfx: String = "blood_slash"
var is_boss: bool = false
var display_title: String = "Demon"

var spawn_x: float = 0.0
var facing: int = -1
var state: State = State.PATROL
var state_timer: float = 0.0
var attack_cooldown: float = 0.0
var boss_announced: bool = false
var struck_this_swing: bool = false
var _player_ref: Node2D = null
var _attack_shape_base_x: float = 26.0


static func clear_cache() -> void:
	_frames_cache.clear()


func _ready() -> void:
	add_to_group("enemies")
	spawn_x = global_position.x
	_attack_shape_base_x = absf(attack_shape.position.x)
	attack_shape.disabled = true
	attack_hitbox.body_entered.connect(_on_attack_body_entered)
	_apply_config()


func _apply_config() -> void:
	var cfg: Dictionary = CONFIGS.get(enemy_kind, CONFIGS["purple_demon"])
	display_title = custom_title if custom_title != "" else cfg["title"]
	max_hp = cfg["hp"]
	hp = max_hp
	damage = cfg["damage"]
	move_speed = cfg["speed"]
	exp_reward = cfg["exp"]
	gold_reward = cfg["gold"]
	attack_range = cfg["attack_range"]
	aggro_range = cfg["aggro_range"]
	attack_vfx = cfg["vfx"]
	is_boss = is_boss_override or cfg["boss"]

	var sprite_scale: float = cfg["scale"]
	anim.scale = Vector2(sprite_scale, sprite_scale)
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var frame_size: Vector2i = cfg["frame_size"]
	anim.position = Vector2(0.0, -float(frame_size.y) * 0.5 * sprite_scale)
	anim.modulate = Color.WHITE

	if not _frames_cache.has(enemy_kind):
		var frames := SpriteFrames.new()
		var tex: Texture2D = cfg["tex"]
		_add_anim(frames, "idle", tex, frame_size, cfg["idle"], 5.0, true)
		_add_anim(frames, "walk", tex, frame_size, cfg["walk"], 8.0, true)
		_add_anim(frames, "attack", tex, frame_size, cfg["attack"], 10.0, false)
		_add_anim(frames, "hurt", tex, frame_size, cfg["hurt"], 6.0, false)
		_frames_cache[enemy_kind] = frames
	anim.sprite_frames = _frames_cache[enemy_kind]
	anim.play("idle")

	if is_boss:
		hp_bar_bg.visible = false
	else:
		hp_bar_bg.visible = false
		hp_bar_bg.position = Vector2(-18.0, -float(frame_size.y) * sprite_scale - 8.0)


func _add_anim(
	frames: SpriteFrames,
	anim_name: String,
	tex: Texture2D,
	frame_size: Vector2i,
	indices: Array,
	fps: float,
	loop: bool
) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, loop)
	for idx: int in indices:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(idx * frame_size.x, 0, frame_size.x, frame_size.y)
		frames.add_frame(anim_name, atlas)


func set_combat_active(enabled: bool) -> void:
	active_combat = enabled
	if not enabled:
		attack_shape.set_deferred("disabled", true)
		anim.modulate = Color.WHITE
	elif is_boss and not boss_announced:
		boss_announced = true
		GameState.boss_started.emit(display_title, max_hp)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	var player := _get_player()
	if not is_boss and player != null and absf(player.global_position.x - global_position.x) > CULL_DISTANCE_X:
		attack_shape.set_deferred("disabled", true)
		anim.modulate = Color.WHITE
		return

	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, 780.0)

	if GameState.dialogue_active or GameManager.is_paused() or not active_combat:
		attack_shape.set_deferred("disabled", true)
		anim.modulate = Color.WHITE
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		move_and_slide()
		if anim.animation != &"idle":
			anim.play(&"idle")
		return

	attack_cooldown = maxf(0.0, attack_cooldown - delta)

	match state:
		State.HURT:
			state_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			if state_timer <= 0.0:
				state = State.CHASE
		State.WINDUP:
			state_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			anim.modulate = Color(1.35, 0.75, 0.75) if int(state_timer * 20.0) % 2 == 0 else Color.WHITE
			if state_timer <= 0.0:
				anim.modulate = Color.WHITE
				_enter_strike()
		State.STRIKE:
			state_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 450.0 * delta)
			if state_timer <= 0.0:
				attack_shape.disabled = true
				state = State.RECOVER
				state_timer = 0.35 if is_boss else 0.5
		State.RECOVER:
			state_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
			if anim.animation != &"idle":
				anim.play(&"idle")
			if state_timer <= 0.0:
				state = State.CHASE
		_:
			_process_movement_ai(player)

	_apply_facing()
	move_and_slide()


func _process_movement_ai(player: Node2D) -> void:
	if player != null and not player.get("is_dead"):
		var dx := player.global_position.x - global_position.x
		var dy := absf(player.global_position.y - global_position.y)
		var dist := absf(dx)
		if dist <= aggro_range and dy <= 110.0:
			if is_boss and not boss_announced:
				boss_announced = true
				GameState.boss_started.emit(display_title, max_hp)

			facing = 1 if dx >= 0.0 else -1
			if dist <= attack_range and attack_cooldown <= 0.0:
				state = State.WINDUP
				state_timer = 0.28 if is_boss else 0.36
				anim.play(&"attack")
				return
			elif dist > attack_range * 0.75 and _can_step_forward():
				velocity.x = facing * move_speed
				if anim.animation != &"walk":
					anim.play(&"walk")
			else:
				velocity.x = 0.0
				if anim.animation != &"idle":
					anim.play(&"idle")
			return

	# Patrol behavior
	var offset_x := global_position.x - spawn_x
	if absf(offset_x) > patrol_distance or not _can_step_forward() or is_on_wall():
		if offset_x > patrol_distance:
			facing = -1
		elif offset_x < -patrol_distance:
			facing = 1
		else:
			facing *= -1
	velocity.x = facing * move_speed * 0.6
	if anim.animation != &"walk":
		anim.play(&"walk")


func _can_step_forward() -> bool:
	floor_check.position.x = float(facing) * 18.0
	floor_check.force_raycast_update()
	return floor_check.is_colliding()


func _enter_strike() -> void:
	state = State.STRIKE
	state_timer = 0.22
	attack_cooldown = 0.85 if is_boss else 1.25
	struck_this_swing = false
	attack_shape.disabled = false
	velocity.x = facing * (185.0 if is_boss else 115.0)
	_spawn_vfx(attack_vfx, global_position + Vector2(facing * 26.0, -24.0), facing, 0.26, Vector2(0.85, 0.85))


func _apply_facing() -> void:
	anim.flip_h = facing < 0
	attack_hitbox.scale.x = 1.0
	attack_shape.position.x = _attack_shape_base_x * float(facing)


func _on_attack_body_entered(body: Node2D) -> void:
	if struck_this_swing or state != State.STRIKE:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		struck_this_swing = true
		body.take_damage(damage, facing)


func take_damage(amount: float, hit_dir: int, knockback: float = 150.0) -> void:
	if state == State.DEAD or not active_combat:
		return
	hp = maxf(0.0, hp - amount)
	attack_shape.set_deferred("disabled", true)

	if is_boss:
		if not boss_announced:
			boss_announced = true
			GameState.boss_started.emit(display_title, max_hp)
		GameState.boss_hp_changed.emit(hp, max_hp)
	else:
		hp_bar_bg.visible = true
		hp_bar_fill.size.x = 36.0 * (hp / max_hp)

	GameState.floating_text_requested.emit(global_position + Vector2(0.0, -48.0), "-%d" % int(round(amount)), Color(1.0, 0.9, 0.35))

	if hp <= 0.0:
		_die()
		return

	state = State.HURT
	state_timer = 0.22
	velocity.x = float(hit_dir) * knockback * (0.45 if is_boss else 1.0)
	velocity.y = -110.0 if not is_boss else -45.0
	anim.play(&"hurt")


func _die() -> void:
	state = State.DEAD
	attack_shape.set_deferred("disabled", true)
	body_shape.set_deferred("disabled", true)
	hp_bar_bg.visible = false
	if is_boss and boss_announced:
		GameState.boss_ended.emit()

	var is_demon_kill := not (enemy_kind == "giyu_boss" or enemy_kind == "sabito_boss")
	GameState.add_rewards(exp_reward, gold_reward, is_demon_kill)
	GameState.floating_text_requested.emit(
		global_position + Vector2(0.0, -64.0),
		"+%d EXP  +%dG" % [exp_reward, gold_reward],
		Color(0.45, 0.95, 1.0)
	)
	_spawn_vfx("explosion", global_position + Vector2(0.0, -24.0), 1, 0.34, Vector2(1.1, 1.1))
	defeated.emit(self)

	var tween := create_tween()
	tween.tween_property(anim, "modulate:a", 0.0, 0.28)
	tween.tween_callback(queue_free)


func _get_player() -> Node2D:
	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node2D
	return _player_ref


func _spawn_vfx(effect_name: String, world_pos: Vector2, dir: int, duration: float, vfx_scale: Vector2) -> void:
	VFXEffect.spawn(get_tree().current_scene, effect_name, world_pos, dir, duration, vfx_scale)
