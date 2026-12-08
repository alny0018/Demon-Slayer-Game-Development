extends Node2D

const TEXTURES := {
	"water_slash": preload("res://Assets/Effects/water_slash.png"),
	"water_wheel": preload("res://Assets/Effects/water_second_form.png"),
	"blood_slash": preload("res://Assets/Effects/blood_slash.png"),
	"dash": preload("res://Assets/Effects/dash.png"),
	"hit": preload("res://Assets/Effects/hit.png"),
	"explosion": preload("res://Assets/Effects/explosion.png"),
}

@onready var sprite: Sprite2D = $Sprite2D


func play_effect(
	effect_name: String,
	facing: int = 1,
	duration: float = 0.28,
	target_scale: Vector2 = Vector2.ONE,
	spin_rad: float = 0.0
) -> void:
	if TEXTURES.has(effect_name):
		sprite.texture = TEXTURES[effect_name]
	sprite.flip_h = facing < 0
	scale = target_scale * 0.72
	modulate = Color(1.0, 1.0, 1.0, 1.0)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", target_scale * 1.15, duration * 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, duration).set_delay(duration * 0.3)
	if spin_rad != 0.0:
		tween.tween_property(sprite, "rotation", spin_rad * facing, duration)
	tween.chain().tween_callback(queue_free)
