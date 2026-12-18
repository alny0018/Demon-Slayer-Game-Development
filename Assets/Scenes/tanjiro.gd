extends CharacterBody2D

const JUMP_VELOCITY := -390.0
const GRAVITY := 980.0
const COYOTE_DURATION := 0.11
const JUMP_BUFFER_DURATION := 0.12
const DASH_SPEED := 520.0
const DASH_DURATION := 0.16
const DROP_THROUGH_DURATION := 0.24

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var sword_hitbox: Area2D = $SwordHitbox
@onready var sword_shape: CollisionShape2D = $SwordHitbox/CollisionShape2D
@onready var wheel_hitbox: Area2D = $WheelHitbox
@onready var wheel_shape: CollisionShape2D = $WheelHitbox/CollisionShape2D
@onready var interact_detector: Area2D = $InteractDetector
@onready var camera: Camera2D = $Camera2D

var facing: int = 1
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var invuln_timer: float = 0.0
var attack_timer: float = 0.0
var attack_lunge_timer: float = 0.0
var hurt_timer: float = 0.0
var drop_through_timer: float = 0.0
var current_attack_damage: float = 20.0
var current_attack_knockback: float = 180.0
var hit_targets_this_swing: Array[Node] = []
var is_dead: bool = false
var active_interactable: Node = null

var _overlapping_interactables: Array[Node] = []
var _sword_shape_base_x: float = 28.0
var _click_attack_queued: bool = false


func _ready() -> void:
	add_to_group("player")
	_sword_shape_base_x = absf(sword_shape.position.x)
	sword_shape.disabled = true
	wheel_shape.disabled = true
	sword_hitbox.area_entered.connect(_on_attack_area_entered)
	sword_hitbox.body_entered.connect(_on_attack_body_entered)
	wheel_hitbox.area_entered.connect(_on_attack_area_entered)
	wheel_hitbox.body_entered.connect(_on_attack_body_entered)
	interact_detector.area_entered.connect(_on_interact_area_entered)
	interact_detector.area_exited.connect(_on_interact_area_exited)
	GameState.player_died.connect(_on_player_died)
	GameState.dialogue_requested.connect(_on_dialogue_started)


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or GameState.dialogue_active or GameManager.is_paused():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_click_attack_queued = true


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		if not is_on_floor():
			velocity.y += GRAVITY * delta
		move_and_slide()
		return

	if GameState.dialogue_active or GameManager.is_paused():
		_click_attack_queued = false
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		if not is_on_floor():
			velocity.y += GRAVITY * delta
		move_and_slide()
		_update_animation()
		return

	var queued_click := _click_attack_queued
	_click_attack_queued = false

	# Timers & passive breathing recovery
	if is_on_floor():
		coyote_timer = COYOTE_DURATION
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)

	jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
	dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)
	attack_lunge_timer = maxf(0.0, attack_lunge_timer - delta)
	hurt_timer = maxf(0.0, hurt_timer - delta)
	if drop_through_timer > 0.0:
		drop_through_timer = maxf(0.0, drop_through_timer - delta)
		if drop_through_timer <= 0.0:
			set_collision_mask_value(7, true)
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
		anim.modulate.a = 0.55 if int(invuln_timer * 20.0) % 2 == 0 else 1.0
	else:
		anim.modulate.a = 1.0

	if attack_timer > 0.0:
		attack_timer = maxf(0.0, attack_timer - delta)
		if attack_timer <= 0.0:
			sword_shape.disabled = true
			wheel_shape.disabled = true
	else:
		GameState.regen_breath(delta)

	# Keep closest valid interactable active
	_refresh_active_interactable()

	# Interactions & healing
	if Input.is_action_just_pressed("interact") and active_interactable != null and Time.get_ticks_msec() - GameState.last_dialogue_end_msec > 300:
		if active_interactable.has_method("interact"):
			active_interactable.interact(self)
			return

	if Input.is_action_just_pressed("heal"):
		if GameState.use_onigiri():
			_spawn_floating_text("+50 HP", Color(0.45, 1.0, 0.55))

	# Drop down through one-way upper platforms (Down or Down + Jump)
	var drop_requested := Input.is_action_just_pressed("move_down") or (Input.is_action_pressed("move_down") and Input.is_action_just_pressed("jump"))
	if is_on_floor() and drop_requested and _is_standing_on_one_way():
		drop_through_timer = DROP_THROUGH_DURATION
		set_collision_mask_value(7, false)
		global_position.y += 2.0
		velocity.y = maxf(velocity.y, 40.0)
		coyote_timer = 0.0
		jump_buffer_timer = 0.0
	elif Input.is_action_just_pressed("jump"):
		jump_buffer_timer = JUMP_BUFFER_DURATION

	# Dash
	if Input.is_action_just_pressed("dash") and dash_cooldown_timer <= 0.0 and dash_timer <= 0.0 and hurt_timer <= 0.0:
		_start_dash()

	# Attacks (Water Breathing & Basic Sword Slash)
	if attack_timer <= 0.0 and dash_timer <= 0.0 and hurt_timer <= 0.0:
		if Input.is_action_just_pressed("skill_water_wheel") and GameState.water_wheel_unlocked:
			_perform_water_wheel()
		elif Input.is_action_just_pressed("skill_water_slash"):
			_perform_water_slash()
		elif Input.is_action_just_pressed("attack_basic") or queued_click:
			_perform_basic_attack()

	# Horizontal movement
	var direction := Input.get_axis("move_left", "move_right")
	if dash_timer > 0.0:
		dash_timer -= delta
		velocity.x = facing * DASH_SPEED
		velocity.y = 0.0
	else:
		if not is_on_floor():
			velocity.y = minf(velocity.y + GRAVITY * delta, 780.0)

		if hurt_timer > 0.0:
			velocity.x = move_toward(velocity.x, 0.0, 360.0 * delta)
		elif attack_lunge_timer > 0.0:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		else:
			if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
				velocity.y = JUMP_VELOCITY
				jump_buffer_timer = 0.0
				coyote_timer = 0.0
				GameManager.play_sfx("jump")

			var move_speed := GameState.get_move_speed()
			if attack_timer > 0.0:
				move_speed *= 0.45

			if direction != 0.0:
				facing = 1 if direction > 0.0 else -1
				velocity.x = direction * move_speed
			else:
				velocity.x = move_toward(velocity.x, 0.0, move_speed * 10.0 * delta)

	_apply_facing()
	move_and_slide()
	_update_animation()


func _apply_facing() -> void:
	anim.flip_h = facing < 0
	sword_hitbox.scale.x = 1.0
	sword_shape.position.x = _sword_shape_base_x * float(facing)


func _update_animation() -> void:
	if attack_timer > 0.0:
		if anim.animation != &"Attack":
			anim.play(&"Attack")
		return
	if not is_on_floor():
		if anim.animation != &"Jump":
			anim.play(&"Jump")
		return
	if absf(velocity.x) > 15.0:
		if anim.animation != &"Run":
			anim.play(&"Run")
	else:
		if anim.animation != &"Idle":
			anim.play(&"Idle")


func _start_dash() -> void:
	dash_timer = DASH_DURATION
	dash_cooldown_timer = GameState.get_dash_cooldown()
	invuln_timer = maxf(invuln_timer, DASH_DURATION + 0.06)
	GameManager.play_sfx("dash")
	_spawn_vfx("dash", global_position + Vector2(-facing * 18.0, -22.0), facing, 0.24, Vector2(0.85, 0.85))


func _perform_basic_attack() -> void:
	hit_targets_this_swing.clear()
	attack_timer = 0.26
	attack_lunge_timer = 0.10
	current_attack_damage = GameState.get_attack_damage()
	current_attack_knockback = 160.0
	sword_shape.disabled = false
	anim.play(&"Attack")
	velocity.x = facing * 110.0
	GameManager.play_sfx("slash")


func _perform_water_slash() -> void:
	const COST := 25.0
	if not GameState.spend_breath(COST):
		_spawn_floating_text("Low Breath!", Color(0.55, 0.8, 1.0))
		return
	hit_targets_this_swing.clear()
	attack_timer = 0.34
	attack_lunge_timer = 0.16
	current_attack_damage = GameState.get_water_slash_damage()
	current_attack_knockback = 250.0
	sword_shape.disabled = false
	anim.play(&"Attack")
	velocity.x = facing * 210.0
	GameManager.play_sfx("water")
	_spawn_vfx("water_slash", global_position + Vector2(facing * 32.0, -26.0), facing, 0.32, Vector2(0.95, 0.95))


func _perform_water_wheel() -> void:
	const COST := 40.0
	if not GameState.spend_breath(COST):
		_spawn_floating_text("Low Breath!", Color(0.55, 0.8, 1.0))
		return
	hit_targets_this_swing.clear()
	attack_timer = 0.42
	attack_lunge_timer = 0.22
	current_attack_damage = GameState.get_water_wheel_damage()
	current_attack_knockback = 290.0
	wheel_shape.disabled = false
	anim.play(&"Attack")
	velocity.x = facing * 260.0
	velocity.y = minf(velocity.y, -130.0)
	GameManager.play_sfx("water")
	_spawn_vfx("water_wheel", global_position + Vector2(0.0, -26.0), facing, 0.42, Vector2(1.15, 1.15), TAU)


func _on_attack_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	_try_hit_target(target)


func _on_attack_body_entered(body: Node2D) -> void:
	_try_hit_target(body)


func _try_hit_target(target: Node) -> void:
	if target == null or target == self or target in hit_targets_this_swing:
		return
	if target.has_method("take_damage"):
		var prev_hp: Variant = target.get("hp")
		hit_targets_this_swing.append(target)
		target.take_damage(current_attack_damage, facing, current_attack_knockback)
		if prev_hp == null or target.get("hp") != prev_hp:
			GameManager.play_sfx("hit")
			_spawn_vfx("hit", target.global_position + Vector2(0.0, -24.0), facing, 0.18, Vector2(0.75, 0.75))


func take_damage(amount: float, knockback_dir: int = 0) -> void:
	if is_dead or invuln_timer > 0.0:
		return
	invuln_timer = 0.85
	hurt_timer = 0.18
	velocity.x = float(knockback_dir) * 190.0
	velocity.y = -170.0
	GameManager.play_sfx("hurt")
	_spawn_vfx("hit", global_position + Vector2(0.0, -24.0), 1, 0.2, Vector2(0.85, 0.85))
	_spawn_floating_text("-%d" % int(round(amount)), Color(1.0, 0.35, 0.35))
	GameState.take_damage(amount)


func _is_standing_on_one_way() -> bool:
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		if col.get_normal().y < -0.5:
			var body := col.get_collider()
			if body is CollisionObject2D and (body as CollisionObject2D).get_collision_layer_value(7):
				return true
	return false


func _on_dialogue_started(_lines: Array) -> void:
	attack_timer = 0.0
	attack_lunge_timer = 0.0
	_click_attack_queued = false
	sword_shape.set_deferred("disabled", true)
	wheel_shape.set_deferred("disabled", true)


func _on_player_died() -> void:
	is_dead = true
	attack_timer = 0.0
	attack_lunge_timer = 0.0
	hurt_timer = 0.0
	_click_attack_queued = false
	sword_shape.set_deferred("disabled", true)
	wheel_shape.set_deferred("disabled", true)
	anim.modulate = Color(1.0, 0.4, 0.4, 0.85)


func _on_interact_area_entered(area: Area2D) -> void:
	var owner_node := area.get_parent()
	if owner_node != null and owner_node.has_method("interact"):
		if owner_node not in _overlapping_interactables:
			_overlapping_interactables.append(owner_node)
		_refresh_active_interactable()


func _on_interact_area_exited(area: Area2D) -> void:
	var owner_node := area.get_parent()
	if owner_node in _overlapping_interactables:
		_overlapping_interactables.erase(owner_node)
		if owner_node.has_method("set_highlighted"):
			owner_node.set_highlighted(false)
	_refresh_active_interactable()


func _refresh_active_interactable() -> void:
	var valid: Array[Node] = []
	for node: Node in _overlapping_interactables:
		if not is_instance_valid(node):
			continue
		if node.has_method("is_interactable_enabled") and not node.is_interactable_enabled():
			if node.has_method("set_highlighted"):
				node.set_highlighted(false)
			continue
		valid.append(node)
	_overlapping_interactables = valid

	var closest: Node = null
	var closest_dist := INF
	for node: Node in _overlapping_interactables:
		if node is Node2D:
			var d := global_position.distance_squared_to((node as Node2D).global_position)
			if d < closest_dist:
				closest_dist = d
				closest = node
		elif closest == null:
			closest = node

	active_interactable = closest
	for node: Node in _overlapping_interactables:
		if node.has_method("set_highlighted"):
			node.set_highlighted(node == active_interactable)


func set_camera_limits(left: int, top: int, right: int, bottom: int) -> void:
	camera.limit_left = left
	camera.limit_top = top
	camera.limit_right = right
	camera.limit_bottom = bottom


func _spawn_vfx(
	effect_name: String,
	world_pos: Vector2,
	dir: int,
	duration: float,
	vfx_scale: Vector2,
	spin_rad: float = 0.0
) -> void:
	VFXEffect.spawn(get_tree().current_scene, effect_name, world_pos, dir, duration, vfx_scale, spin_rad)


func _spawn_floating_text(text: String, color: Color) -> void:
	GameState.floating_text_requested.emit(global_position + Vector2(0.0, -48.0), text, color)
