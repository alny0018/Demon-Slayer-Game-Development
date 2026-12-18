extends "res://scripts/levels/level_base.gd"

@onready var temple_sprite: Sprite2D = $ParallaxBackground/ParallaxLayer/TempleSprite
@onready var mountain_sprite: Sprite2D = $ParallaxBackground/ParallaxLayer/MountainSprite

@onready var temple_demon: CharacterBody2D = $Enemies/TempleDemon
@onready var temple_trigger: Area2D = $Triggers/TempleTrigger
@onready var sabito_boss: CharacterBody2D = $Enemies/SabitoBoss
@onready var sabito_trigger: Area2D = $Triggers/SabitoTrigger

@onready var urokodaki_npc: Node2D = $NPCs/UrokodakiNpc
@onready var makomo_npc: Node2D = $NPCs/MakomoNpc
@onready var boulder_npc: Node2D = $NPCs/BoulderNpc
@onready var next_portal: Node2D = $NPCs/NextActPortal

var temple_started: bool = false
var sabito_started: bool = false
var boulder_cut: bool = false
var in_mountain_zone: bool = false
var _bg_tween: Tween = null


func _on_act_ready() -> void:
	GameState.current_act = 2
	_setup_act2_pacing()
	in_mountain_zone = player != null and player.global_position.x > 840.0
	mountain_sprite.modulate.a = 1.0 if in_mountain_zone else 0.0

	urokodaki_npc.dialogue_lines = [
		{"speaker": "Sakonji Urokodaki", "text": "Your sense of smell will reveal hidden traps on Mount Sagiri. Prepare yourself before ascending."},
		{"speaker": "Sakonji Urokodaki", "text": "Use the Gold you earned from demons to sharpen your blade, stock Onigiri, or strengthen your Breathing."},
	]
	makomo_npc.dialogue_lines = [
		{"speaker": "Makomo", "text": "Sabito is fast, Tanjiro. Watch his stance, dash through openings, and focus on the Opening Thread!"},
	]
	boulder_npc.dialogue_lines = []
	boulder_npc.interacted.connect(_on_boulder_interacted)

	if GameState.get_flag("act2_temple_defeated", false):
		temple_started = true
		temple_trigger.monitoring = false
		temple_demon.queue_free()
	else:
		temple_demon.set_combat_active(false)
		temple_demon.defeated.connect(_on_temple_demon_defeated)
		temple_trigger.body_entered.connect(_on_temple_trigger_entered)

	if GameState.get_flag("act2_sabito_defeated", false):
		sabito_started = true
		sabito_trigger.monitoring = false
		sabito_boss.queue_free()
		boulder_npc.locked = false
	else:
		sabito_boss.set_combat_active(false)
		sabito_boss.defeated.connect(_on_sabito_defeated)
		sabito_trigger.body_entered.connect(_on_sabito_trigger_entered)

	if GameState.get_flag("act2_boulder_cut", false):
		boulder_cut = true
		boulder_npc.locked = false
		boulder_npc.set_boulder_sliced()
		next_portal.locked = false

	if GameState.is_loading_save:
		GameState.set_objective(GameState.current_objective)
		if player != null and not temple_started and player.global_position.x >= temple_trigger.global_position.x - 20.0:
			temple_started = true
			temple_trigger.monitoring = false
			temple_demon.set_combat_active(true)
		if player != null and not sabito_started and player.global_position.x >= sabito_trigger.global_position.x - 20.0:
			sabito_started = true
			sabito_trigger.monitoring = false
			sabito_boss.set_combat_active(true)
		return

	GameState.set_objective("Investigate the glowing temple ahead and defeat the Temple Demon.")
	GameState.start_dialogue([
		{"speaker": "Narrator", "text": "On the road to Mount Sagiri, Tanjiro buys a basket for Nezuko—then spots a temple glowing in the dark."},
		{"speaker": "Tanjiro Kamado", "text": "The scent of blood is coming from inside! Hang on, I'm coming!"},
	])


func _process(_delta: float) -> void:
	if player == null:
		return
	var should_be_mountain := player.global_position.x > 840.0
	if should_be_mountain != in_mountain_zone:
		in_mountain_zone = should_be_mountain
		if _bg_tween != null and _bg_tween.is_valid():
			_bg_tween.kill()
		_bg_tween = create_tween()
		_bg_tween.tween_property(mountain_sprite, "modulate:a", 1.0 if in_mountain_zone else 0.0, 0.7)


func _on_temple_trigger_entered(body: Node2D) -> void:
	if temple_started or not body.is_in_group("player"):
		return
	temple_started = true
	temple_trigger.set_deferred("monitoring", false)
	GameState.dialogue_finished.connect(func() -> void:
		if is_instance_valid(temple_demon):
			temple_demon.set_combat_active(true)
	, CONNECT_ONE_SHOT)
	GameState.start_dialogue([
		{"speaker": "Temple Demon", "text": "Fresh prey walking straight into my temple?! You smell delicious!"},
		{"speaker": "Tanjiro Kamado", "text": "Nezuko, stay focused! Let's stop this demon together!"},
	])


func _on_temple_demon_defeated(_enemy: Node2D) -> void:
	GameState.set_flag("act2_temple_defeated", true)
	GameState.set_objective("Meet Urokodaki [E] at camp, then survive the Mount Sagiri traps.")
	GameState.start_dialogue([
		{"speaker": "Narrator", "text": "As dawn breaks, sunlight reduces the Temple Demon to ash. A man in a red tengu mask approaches."},
		{"speaker": "Sakonji Urokodaki", "text": "You hesitated, yet you survived. I am Sakonji Urokodaki—Giyu told me to expect you."},
		{"speaker": "Sakonji Urokodaki", "text": "Meet me ahead at camp for gear & training, then overcome the mountain traps and slice the great boulder!"},
	])


func _on_sabito_trigger_entered(body: Node2D) -> void:
	if sabito_started or not body.is_in_group("player"):
		return
	sabito_started = true
	sabito_trigger.set_deferred("monitoring", false)
	GameState.dialogue_finished.connect(func() -> void:
		if is_instance_valid(sabito_boss):
			GameState.set_objective("Defeat Sabito in sparring to prove your Water Breathing!")
			sabito_boss.set_combat_active(true)
	, CONNECT_ONE_SHOT)
	GameState.start_dialogue([
		{"speaker": "Sabito", "text": "Slow, weak, and immature! How do you expect to cut a boulder with movements like that?"},
		{"speaker": "Tanjiro Kamado", "text": "I won't give up! Watch how far six months of training have brought me!"},
	])


func _setup_act2_pacing() -> void:
	register_checkpoint(560.0, 300.0, "Temple Courtyard")
	register_checkpoint(1120.0, 300.0, "Mt. Sagiri Base Camp")

	add_ambush_encounter(420.0, "act2_wave_1", [
		{"kind": "purple_demon", "pos": Vector2(560.0, 290.0), "patrol": 110.0},
		{"kind": "red_demon", "pos": Vector2(660.0, 290.0), "patrol": 120.0},
		{"kind": "red_demon", "pos": Vector2(760.0, 290.0), "patrol": 130.0},
	], "Clear the demons prowling the Temple Courtyard!")
	add_ambush_encounter(980.0, "act2_wave_2", [
		{"kind": "red_demon", "pos": Vector2(1100.0, 290.0), "patrol": 130.0},
		{"kind": "red_demon", "pos": Vector2(1220.0, 290.0), "patrol": 130.0},
		{"kind": "blood_demon", "pos": Vector2(1320.0, 290.0), "patrol": 120.0},
	], "Survive Urokodaki's Mountain Gauntlet!")
	add_ambush_encounter(1530.0, "act2_wave_3", [
		{"kind": "blood_demon", "pos": Vector2(1600.0, 290.0), "patrol": 120.0},
		{"kind": "red_demon", "pos": Vector2(1700.0, 290.0), "patrol": 140.0},
		{"kind": "red_demon", "pos": Vector2(1780.0, 290.0), "patrol": 140.0},
	], "Defeat the final mountain pack before Sabito's arena!")


func _on_sabito_defeated(_enemy: Node2D) -> void:
	GameState.set_flag("act2_sabito_defeated", true)
	GameState.water_wheel_unlocked = true
	GameState.stats_changed.emit()
	boulder_npc.locked = false
	GameState.set_objective("Approach the Giant Boulder and press [E] to slice it!")
	GameState.start_dialogue([
		{"speaker": "Sabito", "text": "...You spotted the Opening Thread first. Well done, Tanjiro."},
		{"speaker": "Unlock", "text": "Water Breathing Second Form: Water Wheel [L] is now unlocked!"},
		{"speaker": "Makomo", "text": "Don't forget us, Tanjiro. Now strike the boulder in front of you!"},
	])


func _on_boulder_interacted(_npc: Node2D) -> void:
	if boulder_cut:
		return
	boulder_cut = true
	GameState.set_flag("act2_boulder_cut", true)
	boulder_npc.set_boulder_sliced()
	VFXEffect.spawn(self, "water_slash", boulder_npc.global_position + Vector2(0.0, -38.0), 1, 0.4, Vector2(1.3, 1.3))

	GameState.add_rewards(100, 60, false)
	next_portal.locked = false
	GameState.set_objective("Enter the Mount Fujikasane portal [E] to begin Final Selection (Act III)!")
	GameState.start_dialogue([
		{"speaker": "Narrator", "text": "Tanjiro thought he had cut Sabito's mask—only to realize his blade had cleaved the giant boulder clean in two!"},
		{"speaker": "Sakonji Urokodaki", "text": "I never intended to send you to Final Selection... Yet you succeeded. Take this warding mask and return alive."},
	])
