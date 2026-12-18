extends "res://scripts/levels/level_base.gd"

@onready var nezuko_npc: Node2D = $NPCs/NezukoNpc
@onready var giyu_boss: CharacterBody2D = $Enemies/GiyuBoss
@onready var giyu_trigger: Area2D = $Triggers/GiyuBossTrigger
@onready var next_portal: Node2D = $NPCs/NextActPortal

var giyu_started: bool = false


func _on_act_ready() -> void:
	GameState.current_act = 1
	_setup_act1_pacing()

	nezuko_npc.dialogue_lines = [
		{"speaker": "Nezuko Kamado", "text": "Mmmph...! (Nezuko grips your haori tightly.)"},
		{"speaker": "Tanjiro Kamado", "text": "Hold on, Nezuko! I'll find a way to turn you back into a human!"},
	]

	if GameState.get_flag("act1_giyu_defeated", false):
		giyu_started = true
		giyu_trigger.monitoring = false
		giyu_boss.queue_free()
		next_portal.locked = false
		if GameState.is_loading_save:
			GameState.set_objective(GameState.current_objective)
		else:
			GameState.set_objective("Enter the Mount Sagiri Trail portal [E] to begin Act II!")
		return

	giyu_boss.set_combat_active(false)
	giyu_boss.defeated.connect(_on_giyu_defeated)
	giyu_trigger.body_entered.connect(_on_giyu_trigger_entered)

	if GameState.is_loading_save:
		GameState.set_objective(GameState.current_objective)
		if player != null and player.global_position.x >= giyu_trigger.global_position.x - 20.0:
			giyu_started = true
			giyu_trigger.monitoring = false
			giyu_boss.set_combat_active(true)
		return

	GameState.set_objective("Reach Giyu at the snowy bridge. (Move: A/D, Drop: S, Jump: Space, Slash: J, Water Slash: K)")
	GameState.start_dialogue([
		{"speaker": "Narrator", "text": "Taishō Era — Mount Kumotori. After spending the night away, Tanjiro returned home to the scent of blood."},
		{"speaker": "Tanjiro Kamado", "text": "Only Nezuko survived... Suddenly she attacked, and now a Demon Slayer is blocking our path!"},
		{"speaker": "Tutorial", "text": "Defeat the prowling demons with [J] Sword Slash, [K] Water Surface Slash, and [Shift] Dash, then confront Giyu ahead."},
	])


func _on_giyu_trigger_entered(body: Node2D) -> void:
	if giyu_started or not body.is_in_group("player"):
		return
	giyu_started = true
	giyu_trigger.set_deferred("monitoring", false)
	GameState.dialogue_finished.connect(_start_giyu_fight, CONNECT_ONE_SHOT)
	GameState.start_dialogue([
		{"speaker": "Giyu Tomioka", "text": "Your sister has become a demon. Before she kills anyone, I must end her."},
		{"speaker": "Tanjiro Kamado", "text": "No! Nezuko still recognizes me—I won't let you hurt her!"},
		{"speaker": "Giyu Tomioka", "text": "Then show me your resolve! Let your blade speak!"},
	])


func _start_giyu_fight() -> void:
	if not is_instance_valid(giyu_boss):
		return
	GameState.set_objective("Spar with Giyu Tomioka and prove your resolve!")
	giyu_boss.set_combat_active(true)


func _on_giyu_defeated(_enemy: Node2D) -> void:
	GameState.set_flag("act1_giyu_defeated", true)
	next_portal.locked = false
	GameState.set_objective("Enter the Mount Sagiri Trail portal [E] to begin Act II!")
	GameState.start_dialogue([
		{"speaker": "Narrator", "text": "Even after Tanjiro falls exhausted, Nezuko steps in front of him—protecting her brother instead of attacking."},
		{"speaker": "Giyu Tomioka", "text": "...She protected a human. Perhaps you two truly are different."},
		{"speaker": "Giyu Tomioka", "text": "Head toward Mount Sagiri and seek out an old man named Sakonji Urokodaki. Tell him Giyu sent you."},
	])


func _setup_act1_pacing() -> void:
	register_checkpoint(620.0, 300.0, "Snowy Trail")
	register_checkpoint(1380.0, 300.0, "Frozen Bridge Approach")

	add_ambush_encounter(420.0, "act1_wave_1", [
		{"kind": "purple_demon", "pos": Vector2(560.0, 290.0), "patrol": 110.0},
		{"kind": "purple_demon", "pos": Vector2(680.0, 290.0), "patrol": 120.0},
		{"kind": "purple_demon", "pos": Vector2(780.0, 290.0), "patrol": 130.0},
	], "Clear the prowling demons on the Snowy Trail!")
	add_ambush_encounter(880.0, "act1_wave_2", [
		{"kind": "purple_demon", "pos": Vector2(1000.0, 290.0), "patrol": 120.0},
		{"kind": "red_demon", "pos": Vector2(1110.0, 290.0), "patrol": 130.0},
		{"kind": "purple_demon", "pos": Vector2(1200.0, 290.0), "patrol": 130.0},
	], "Defeat the Crimson Demon ambush!")
	add_ambush_encounter(1380.0, "act1_wave_3", [
		{"kind": "red_demon", "pos": Vector2(1500.0, 290.0), "patrol": 140.0},
		{"kind": "red_demon", "pos": Vector2(1610.0, 290.0), "patrol": 140.0},
		{"kind": "blood_demon", "pos": Vector2(1700.0, 290.0), "patrol": 110.0},
	], "Survive the Frozen Bridge demon pack before facing Giyu!")
