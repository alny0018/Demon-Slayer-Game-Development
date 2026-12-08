extends "res://scripts/levels/level_base.gd"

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
	nezuko_reunion.visible = false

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
		nezuko_reunion.visible = true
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
	GameState.dialogue_finished.connect(func() -> void:
		GameState.set_objective("Defeat the Hand Demon with Water Breathing!")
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
	nezuko_reunion.visible = true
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
