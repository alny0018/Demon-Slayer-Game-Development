extends Node2D

signal interacted(npc: Node2D)

const CONFIGS := {
	"nezuko": {"tex": preload("res://Assets/Characters/nezuko_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 4.0, "scale": 1.0, "linear": false},
	"urokodaki": {"tex": preload("res://Assets/Characters/urokodaki_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 3.5, "scale": 1.0, "linear": false},
	"makomo": {"tex": preload("res://Assets/Characters/makomo_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 3.0, "scale": 1.0, "linear": false},
	"sabito": {"tex": preload("res://Assets/Characters/sabito_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 4.0, "scale": 1.0, "linear": false},
	"giyu": {"tex": preload("res://Assets/Characters/giyu_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 3.5, "scale": 1.0, "linear": false},
	"twins": {"tex": preload("res://Assets/Characters/twins_sheet.png"), "size": Vector2i(54, 52), "frames": 2, "fps": 2.5, "scale": 1.0, "linear": false},
	"zenitsu": {"tex": preload("res://Assets/Characters/zenitsu_sheet.png"), "size": Vector2i(256, 256), "frames": 4, "fps": 4.0, "scale": 0.24, "linear": true},
	"kanao": {"tex": preload("res://Assets/Characters/kanao_sheet.png"), "size": Vector2i(256, 256), "frames": 4, "fps": 4.0, "scale": 0.24, "linear": true},
	"genya": {"tex": preload("res://Assets/Characters/genya_sheet.png"), "size": Vector2i(92, 52), "frames": 4, "fps": 3.5, "scale": 1.0, "linear": false},
	"boulder": {"tex": preload("res://Assets/Effects/boulder_sheet.png"), "size": Vector2i(96, 80), "frames": 2, "fps": 0.0, "scale": 1.0, "linear": false},
}

@export var npc_kind: String = "urokodaki"
@export var prompt_text: String = "Talk"
@export var flip_sprite: bool = false
@export var open_shop_after_dialogue: bool = false
@export var target_act_portal: int = 0
@export var locked: bool = false

var dialogue_lines: Array = []

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var prompt_label: Label = $PromptLabel
@onready var portal_glow: ColorRect = $PortalGlow


func _ready() -> void:
	prompt_label.visible = false
	_setup_visuals()


func _setup_visuals() -> void:
	if npc_kind == "portal":
		anim.visible = false
		portal_glow.visible = true
		return

	portal_glow.visible = false
	anim.visible = true
	var cfg: Dictionary = CONFIGS.get(npc_kind, CONFIGS["urokodaki"])
	var tex: Texture2D = cfg["tex"]
	var frame_size: Vector2i = cfg["size"]
	var count: int = cfg["frames"]
	var fps: float = cfg["fps"]
	var sprite_scale: float = float(cfg.get("scale", 1.0))
	var use_linear: bool = bool(cfg.get("linear", false))

	var sf := SpriteFrames.new()
	sf.add_animation("idle")
	sf.set_animation_speed("idle", fps)
	sf.set_animation_loop("idle", fps > 0.0)
	var idle_count := 2 if (npc_kind != "boulder" and count >= 2) else count
	for i in range(idle_count):
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * frame_size.x, 0, frame_size.x, frame_size.y)
		sf.add_frame("idle", atlas)

	if npc_kind == "boulder":
		sf.add_animation("sliced")
		sf.set_animation_loop("sliced", false)
		var atlas2 := AtlasTexture.new()
		atlas2.atlas = tex
		atlas2.region = Rect2(frame_size.x, 0, frame_size.x, frame_size.y)
		sf.add_frame("sliced", atlas2)

	anim.sprite_frames = sf
	anim.scale = Vector2(sprite_scale, sprite_scale)
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if use_linear else CanvasItem.TEXTURE_FILTER_NEAREST
	var y_offset := 3.0 if sprite_scale < 1.0 else 0.0
	anim.position = Vector2(0.0, -float(frame_size.y) * 0.5 * sprite_scale + y_offset)
	anim.flip_h = flip_sprite
	anim.play("idle")


func set_boulder_sliced() -> void:
	if npc_kind == "boulder" and anim.sprite_frames.has_animation("sliced"):
		anim.play("sliced")


func set_highlighted(enabled: bool) -> void:
	if locked:
		prompt_label.text = "[Locked]"
	else:
		prompt_label.text = "[E] %s" % prompt_text
	prompt_label.visible = enabled


func interact(_player: Node) -> void:
	if locked:
		GameState.start_dialogue([{"speaker": "Notice", "text": "Complete the current objective before proceeding."}])
		return

	interacted.emit(self)

	if target_act_portal > 0:
		GameState.go_to_act(target_act_portal)
		return

	if not dialogue_lines.is_empty():
		if open_shop_after_dialogue:
			GameState.dialogue_finished.connect(_on_dialogue_done_open_shop, CONNECT_ONE_SHOT)
		GameState.start_dialogue(dialogue_lines)
	elif open_shop_after_dialogue:
		GameState.shop_requested.emit()


func _on_dialogue_done_open_shop() -> void:
	GameState.shop_requested.emit()
