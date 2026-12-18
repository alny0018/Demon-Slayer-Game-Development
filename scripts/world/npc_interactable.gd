class_name NpcInteractable
extends Node2D

signal interacted(npc: Node2D)

const CONFIGS := {
	"nezuko": {"tex": preload("res://Assets/Characters/nezuko_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 4.0, "scale": 1.0, "linear": false},
	"urokodaki": {"tex": preload("res://Assets/Characters/urokodaki_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 3.5, "scale": 1.0, "linear": false},
	"makomo": {"tex": preload("res://Assets/Characters/makomo_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 3.0, "scale": 1.0, "linear": false},
	"sabito": {"tex": preload("res://Assets/Characters/sabito_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 4.0, "scale": 1.0, "linear": false},
	"giyu": {"tex": preload("res://Assets/Characters/giyu_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 3.5, "scale": 1.0, "linear": false},
	"twins": {"tex": preload("res://Assets/Characters/twins_sheet.png"), "size": Vector2i(54, 52), "frames": 2, "fps": 2.5, "scale": 1.0, "linear": false},
	"zenitsu": {"tex": preload("res://Assets/Characters/zenitsu_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 4.0, "scale": 1.0},
	"kanao": {"tex": preload("res://Assets/Characters/kanao_sheet.png"), "size": Vector2i(54, 52), "frames": 4, "fps": 4.0, "scale": 1.0},
	"genya": {"tex": preload("res://Assets/Characters/genya_npc_idle.png"), "size": Vector2i(54, 52), "frames": 1, "fps": 0.0, "scale": 1.0},
	"boulder": {"tex": preload("res://Assets/Effects/boulder_sheet.png"), "size": Vector2i(96, 80), "frames": 2, "fps": 0.0, "scale": 1.0},
}

@export var npc_kind: String = "urokodaki"
@export var prompt_text: String = "Talk"
@export var flip_sprite: bool = false
@export var open_shop_after_dialogue: bool = false
@export var target_act_portal: int = 0
@export var locked: bool = false:
	set(value):
		locked = value
		if is_node_ready() and _highlighted:
			_refresh_prompt_text()

var dialogue_lines: Array = []
var _highlighted: bool = false
var _interactable_enabled: bool = true

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var interact_area: Area2D = $InteractArea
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
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim.position = Vector2(0.0, -float(frame_size.y) * 0.5 * sprite_scale)
	anim.flip_h = flip_sprite
	anim.play("idle")


func set_boulder_sliced() -> void:
	if npc_kind == "boulder" and anim.sprite_frames.has_animation("sliced"):
		anim.play("sliced")


func set_interactable_enabled(enabled: bool) -> void:
	_interactable_enabled = enabled
	visible = enabled
	interact_area.set_deferred("monitoring", enabled)
	interact_area.set_deferred("monitorable", enabled)
	if not enabled:
		_highlighted = false
		prompt_label.visible = false


func is_interactable_enabled() -> bool:
	return _interactable_enabled and visible


func set_highlighted(enabled: bool) -> void:
	_highlighted = enabled and _interactable_enabled
	if _highlighted:
		_refresh_prompt_text()
	prompt_label.visible = _highlighted


func _refresh_prompt_text() -> void:
	if locked:
		prompt_label.text = "[Locked]"
	else:
		prompt_label.text = "[E] %s" % prompt_text


func interact(_player: Node) -> void:
	if not _interactable_enabled:
		return
	if locked:
		GameState.start_dialogue([{"speaker": "Notice", "text": "Complete the current objective before proceeding."}])
		return

	interacted.emit(self)

	if target_act_portal > 0:
		GameManager.go_to_act(target_act_portal)
		return

	if not dialogue_lines.is_empty():
		if open_shop_after_dialogue:
			GameState.dialogue_finished.connect(_on_dialogue_done_open_shop, CONNECT_ONE_SHOT)
		GameState.start_dialogue(dialogue_lines)
	elif open_shop_after_dialogue:
		GameState.shop_requested.emit()


func _on_dialogue_done_open_shop() -> void:
	GameState.shop_requested.emit()
