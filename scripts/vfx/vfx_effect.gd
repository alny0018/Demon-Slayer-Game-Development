class_name VFXEffect
extends Node2D

const VFX_SCENE := preload("res://scenes/vfx/vfx_effect.tscn")
const MAX_POOL_SIZE := 24

const TEXTURES := {
	"water_slash": preload("res://Assets/Effects/water_slash.png"),
	"water_wheel": preload("res://Assets/Effects/water_second_form.png"),
	"blood_slash": preload("res://Assets/Effects/blood_slash.png"),
	"dash": preload("res://Assets/Effects/dash.png"),
	"hit": preload("res://Assets/Effects/hit.png"),
	"explosion": preload("res://Assets/Effects/explosion.png"),
}

static var _pool: Array[VFXEffect] = []

@onready var sprite: Sprite2D = $Sprite2D

var _active_tween: Tween = null


static func spawn(
	parent: Node,
	effect_name: String,
	world_pos: Vector2,
	facing: int = 1,
	duration: float = 0.28,
	target_scale: Vector2 = Vector2.ONE,
	spin_rad: float = 0.0
) -> void:
	if parent == null:
		return
	var vfx: VFXEffect = null
	while not _pool.is_empty():
		var candidate = _pool.pop_back()
		if is_instance_valid(candidate):
			vfx = candidate
			break
	if vfx == null:
		vfx = VFX_SCENE.instantiate() as VFXEffect
	if vfx.get_parent() != parent:
		if vfx.get_parent() != null:
			vfx.get_parent().remove_child(vfx)
		parent.add_child(vfx)
	vfx.global_position = world_pos
	vfx.visible = true
	vfx.play_effect(effect_name, facing, duration, target_scale, spin_rad)


static func clear_pool() -> void:
	for vfx: VFXEffect in _pool:
		if is_instance_valid(vfx):
			if vfx._active_tween != null and vfx._active_tween.is_valid():
				vfx._active_tween.kill()
			vfx._active_tween = null
			vfx.queue_free()
	_pool.clear()


func play_effect(
	effect_name: String,
	facing: int = 1,
	duration: float = 0.28,
	target_scale: Vector2 = Vector2.ONE,
	spin_rad: float = 0.0
) -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	if TEXTURES.has(effect_name):
		sprite.texture = TEXTURES[effect_name]
	sprite.flip_h = facing < 0
	sprite.rotation = 0.0
	scale = target_scale * 0.72
	modulate = Color(1.0, 1.0, 1.0, 1.0)

	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.tween_property(self, "scale", target_scale * 1.15, duration * 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(self, "modulate:a", 0.0, duration).set_delay(duration * 0.3)
	if spin_rad != 0.0:
		_active_tween.tween_property(sprite, "rotation", spin_rad * facing, duration)
	_active_tween.chain().tween_callback(_recycle)


func _recycle() -> void:
	_active_tween = null
	visible = false
	if _pool.size() < MAX_POOL_SIZE:
		_pool.append(self)
	else:
		queue_free()
