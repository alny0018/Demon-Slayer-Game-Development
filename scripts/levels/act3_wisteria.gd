extends "res://scripts/levels/level_base.gd"

const HAND_ARENA_X := 2360.0

@onready var twins_npc: Node2D = $NPCs/TwinsNpc
@onready var zenitsu_npc: Node2D = $NPCs/ZenitsuNpc
@onready var kanao_npc: Node2D = $NPCs/KanaoNpc
@onready var genya_npc: Node2D = $NPCs/GenyaNpc
@onready var shop_npc: Node2D = $NPCs/SupplyNpc
@onready var nezuko_reunion: Node2D = $NPCs/NezukoReunionNpc

@onready var hand_demon: CharacterBody2D = $Enemies/HandDemon
@onready var hand_trigger: Area2D = $Triggers/HandDemonTrigger

var boss_started: bool = false


func _on_act_ready() -> void:
	GameState.current_act = 3
	_setup_act3_pacing()
	nezuko_reunion.set_interactable_enabled(false)

	twins_npc.dialogue_lines = [
		{"speaker": "Kiriya & Kanata", "text": "Welcome to Mount Fujikasane. Beyond the wisteria border, captured demons roam freely."},
		{"speaker": "Kiriya & Kanata", "text": "Survive for seven nights and defeat the demons within to join the Demon Slayer Corps."},
	]
	zenitsu_npc.dialogue_lines = [
		{"speaker": "Zenitsu Agatsuma", "text": "We're all going to die in here! Why did I even agree to come to Final Selection?!"},
	]
	kanao_npc.dialogue_lines = [
		{"speaker": "Kanao Tsuyuri", "text": "... (Kanao smiles quietly and flips a coin before nodding toward the forest.)"},
	]
	genya_npc.dialogue_lines = [
		{"speaker": "Genya Shinazugawa", "text": "Don't get in my way! I'm the one who's passing this test and becoming a Demon Slayer!"},
	]
	shop_npc.dialogue_lines = [
		{"speaker": "Supply Keeper", "text": "Prepare your blade and healing rice balls before stepping into the demon territory ahead."},
	]
	nezuko_reunion.dialogue_lines = [
		{"speaker": "Nezuko Kamado", "text": "Mmmph! (Nezuko runs forward and hugs Tanjiro tightly!)"},
	]

	if GameState.get_flag("act3_hand_demon_defeated", false):
		boss_started = true
		hand_trigger.monitoring = false
		hand_demon.queue_free()
		nezuko_reunion.set_interactable_enabled(true)
		if GameState.is_loading_save:
			GameState.set_objective(GameState.current_objective)
		else:
			GameState.set_objective("Final Selection Complete!")
		return

	hand_demon.set_combat_active(false)
	hand_demon.defeated.connect(_on_hand_demon_defeated)
	hand_trigger.body_entered.connect(_on_hand_trigger_entered)

	if GameState.is_loading_save:
		GameState.set_objective(GameState.current_objective)
		if player != null and player.global_position.x >= hand_trigger.global_position.x - 20.0:
			boss_started = true
			hand_trigger.monitoring = false
			if GameState.get_flag("act3_nights_cleared", false):
				hand_demon.set_combat_active(true)
			else:
				_start_seven_nights_survival()
		return

	GameState.set_objective("Speak with the Final Selection candidates, then hunt the demons in the Wisteria Forest.")
	GameState.start_dialogue([
		{"speaker": "Narrator", "text": "Final Selection — Mount Fujikasane. Wisteria blossoms trap demons inside while candidates face their ultimate test."},
		{"speaker": "Tanjiro Kamado", "text": "My Water Breathing is ready. I'll survive these seven nights and defeat every demon in my path!"},
	])


func _on_hand_trigger_entered(body: Node2D) -> void:
	if boss_started or not body.is_in_group("player"):
		return
	boss_started = true
	hand_trigger.set_deferred("monitoring", false)
	if GameState.get_flag("act3_nights_cleared", false):
		_start_hand_demon_boss()
		return

	GameState.dialogue_finished.connect(_start_seven_nights_survival, CONNECT_ONE_SHOT)
	GameState.start_dialogue([
		{"speaker": "Narrator", "text": "The sun sets over Mount Fujikasane. Seven nights of survival begin now!"},
		{"speaker": "Tanjiro Kamado", "text": "Demons are closing in from every direction! I'll survive all seven nights!"},
	])


func _start_seven_nights_survival() -> void:
	var px := hand_demon.global_position.x if is_instance_valid(hand_demon) else HAND_ARENA_X
	var nights: Array = [
		{
			"title": "Night 1 of 7 — Wisteria Perimeter",
			"objective": "Survive Night 1: Defeat the prowling Lesser Demons!",
			"enemies": [
				{"kind": "purple_demon", "pos": Vector2(px - 220.0, 290.0), "patrol": 140.0},
				{"kind": "purple_demon", "pos": Vector2(px - 110.0, 290.0), "patrol": 140.0},
				{"kind": "red_demon", "pos": Vector2(px + 60.0, 290.0), "patrol": 150.0},
			],
		},
		{
			"title": "Night 2 of 7 — Blood Moon",
			"objective": "Survive Night 2: Defeat the Crimson Demon pack!",
			"enemies": [
				{"kind": "red_demon", "pos": Vector2(px - 240.0, 290.0), "patrol": 150.0},
				{"kind": "red_demon", "pos": Vector2(px - 100.0, 290.0), "patrol": 150.0},
				{"kind": "purple_demon", "pos": Vector2(px + 40.0, 290.0), "patrol": 140.0},
				{"kind": "red_demon", "pos": Vector2(px + 140.0, 290.0), "patrol": 150.0},
			],
		},
		{
			"title": "Night 3 of 7 — Deep Forest",
			"objective": "Survive Night 3: Defeat the Blood Demon and its pack!",
			"enemies": [
				{"kind": "blood_demon", "pos": Vector2(px - 180.0, 290.0), "patrol": 130.0},
				{"kind": "red_demon", "pos": Vector2(px - 60.0, 290.0), "patrol": 150.0},
				{"kind": "red_demon", "pos": Vector2(px + 90.0, 290.0), "patrol": 150.0},
			],
		},
		{
			"title": "Night 4 of 7 — Relentless Hunt",
			"objective": "Survive Night 4: Hold out against the demon surge!",
			"enemies": [
				{"kind": "red_demon", "pos": Vector2(px - 250.0, 290.0), "patrol": 160.0},
				{"kind": "blood_demon", "pos": Vector2(px - 120.0, 290.0), "patrol": 140.0},
				{"kind": "blood_demon", "pos": Vector2(px + 50.0, 290.0), "patrol": 140.0},
				{"kind": "red_demon", "pos": Vector2(px + 160.0, 290.0), "patrol": 160.0},
			],
		},
		{
			"title": "Night 5 of 7 — Howling Shadows",
			"objective": "Survive Night 5: Defeat the elite Blood Demons!",
			"enemies": [
				{"kind": "blood_demon", "pos": Vector2(px - 240.0, 290.0), "patrol": 150.0},
				{"kind": "blood_demon", "pos": Vector2(px - 90.0, 290.0), "patrol": 150.0},
				{"kind": "red_demon", "pos": Vector2(px + 30.0, 290.0), "patrol": 160.0},
				{"kind": "blood_demon", "pos": Vector2(px + 140.0, 290.0), "patrol": 150.0},
			],
		},
		{
			"title": "Night 6 of 7 — Eve of Dawn",
			"objective": "Survive Night 6: One last wave before the final night!",
			"enemies": [
				{"kind": "blood_demon", "pos": Vector2(px - 260.0, 290.0), "patrol": 160.0},
				{"kind": "blood_demon", "pos": Vector2(px - 130.0, 290.0), "patrol": 160.0},
				{"kind": "blood_demon", "pos": Vector2(px + 20.0, 290.0), "patrol": 160.0},
				{"kind": "red_demon", "pos": Vector2(px + 130.0, 290.0), "patrol": 170.0},
				{"kind": "red_demon", "pos": Vector2(px + 200.0, 290.0), "patrol": 170.0},
			],
		},
	]
	start_wave_survival(nights, func() -> void:
		GameState.set_flag("act3_nights_cleared", true)
		GameState.add_rewards(150, 100, false)
		_start_hand_demon_boss()
	, "Night")


func _start_hand_demon_boss() -> void:
	GameState.dialogue_finished.connect(func() -> void:
		if is_instance_valid(hand_demon):
			GameState.set_objective("Night 7 of 7: Defeat the Hand Demon with Water Breathing!")
			hand_demon.set_combat_active(true)
	, CONNECT_ONE_SHOT)
	GameState.start_dialogue([
		{"speaker": "Hand Demon", "text": "Aha! Another fox mask from Urokodaki! I loved devouring Sabito and Makomo!"},
		{"speaker": "Tanjiro Kamado", "text": "You took Sabito and Makomo's lives?! Calm down, Tanjiro... Focus your breathing and avenge them!"},
	])


func _on_hand_demon_defeated(_enemy: Node2D) -> void:
	GameState.set_flag("act3_hand_demon_defeated", true)
	GameState.black_nichirin_unlocked = true
	GameState.stats_changed.emit()
	nezuko_reunion.set_interactable_enabled(true)
	GameState.set_objective("Final Selection Complete!")

	GameState.dialogue_finished.connect(func() -> void:
		if game_ui != null and game_ui.has_method("show_victory_screen"):
			game_ui.show_victory_screen()
	, CONNECT_ONE_SHOT)

	GameState.start_dialogue([
		{"speaker": "Tanjiro Kamado", "text": "May you be reborn in a gentler life... Rest peacefully."},
		{"speaker": "Kiriya & Kanata", "text": "Congratulations on surviving the seven nights! Choose your Nichirin ore and receive your Kasugai Crow."},
		{"speaker": "Narrator", "text": "Back at Urokodaki's home, Nezuko awakens and embraces Tanjiro. Hotaru Haganezuka delivers his Nichirin sword—turning a mysterious jet-black!"},
		{"speaker": "Tanjiro Kamado", "text": "With this Black Nichirin Sword and Nezuko by my side, my journey as an official Demon Slayer begins!"},
	])


func _setup_act3_pacing() -> void:
	register_checkpoint(600.0, 300.0, "Wisteria Gate")
	register_checkpoint(1260.0, 300.0, "Deep Forest Shrine")
	register_checkpoint(1820.0, 300.0, "Hand Demon Clearing")

	add_ambush_encounter(500.0, "act3_wave_1", [
		{"kind": "red_demon", "pos": Vector2(640.0, 290.0), "patrol": 120.0},
		{"kind": "red_demon", "pos": Vector2(760.0, 290.0), "patrol": 120.0},
	])
	add_ambush_encounter(1060.0, "act3_wave_2", [
		{"kind": "red_demon", "pos": Vector2(1200.0, 290.0), "patrol": 130.0},
		{"kind": "blood_demon", "pos": Vector2(1340.0, 290.0), "patrol": 110.0},
	])
	add_ambush_encounter(1580.0, "act3_wave_3", [
		{"kind": "red_demon", "pos": Vector2(1700.0, 290.0), "patrol": 130.0},
		{"kind": "blood_demon", "pos": Vector2(1820.0, 290.0), "patrol": 110.0},
	])
