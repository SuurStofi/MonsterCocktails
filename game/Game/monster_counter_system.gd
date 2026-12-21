# monster_counter_system.gd
# Counts caught / escaped monsters and ends the round.
# The round ends when every monster is either caught or escaped:
#   caught >= goal -> CongratsPanel, then back to the café after congrats_delay
#   otherwise      -> LostPanel with "Try again" and "Back to café" buttons
# Caught monsters are already in GlobalInventory, so they are kept either way.
# When the player is logged in, the hunt is also reported to the server: caught monsters
# become credits there, and minting a cocktail token spends them.
extends Node

# UI References
@export var counter_label: Label
@export var congrats_panel: Control
@export var lost_panel: Control

# Scene to return to
@export var return_scene_path: String = "res://selling-spot/selling-spot.tscn"
@export var congrats_delay: float = 7.0
# Monsters needed to win. 0 = all monsters in the level.
@export var catch_goal: int = 0

var monsters_caught: int = 0
var monsters_escaped: int = 0
var total_monsters: int = 0
var round_over: bool = false
var hunt_id: String = ""

# {instance_id: {captured: bool, exists: bool, name: String}}
var tracked_monsters: Dictionary = {}

var monsters_node: Node

func _ready():
	if congrats_panel:
		congrats_panel.visible = false
	if lost_panel:
		lost_panel.visible = false
		_add_lost_panel_buttons()

	var inventory = get_node_or_null("/root/GlobalInventory")
	if inventory and inventory.has_signal("monster_added"):
		inventory.monster_added.connect(_on_monster_caught)
	else:
		push_warning("GlobalInventory.monster_added not found, catches will not be counted")

	# Search this level (the scene that owns this node), not whatever scene is current
	var level: Node = owner if owner else get_tree().current_scene
	monsters_node = level.find_child("Monsters", true, false)
	if monsters_node:
		for child in monsters_node.get_children():
			if child is CharacterBody2D:
				tracked_monsters[child.get_instance_id()] = {"captured": false, "exists": true, "name": child.name}
		total_monsters = tracked_monsters.size()
	else:
		push_warning("Monsters node not found")

	_update_counter()
	_start_server_hunt()
	HintOverlay.show_once(self, "hunt", PackedStringArray([
		"Catch the monsters! Press the attack button to fire your hook straight ahead.",
		"Monsters run when you come close, and can hop over the hook. Point-blank shots miss, so keep some distance.",
		"Catch them all before they escape. Caught monsters go to your bag; turn them into cocktails in the converter.",
	]))

func _start_server_hunt():
	if not UserManager.is_user_authenticated():
		return
	var response = await ApiManager.start_hunt(UserManager.get_auth_token())
	hunt_id = str(response.get("huntId", ""))
	if hunt_id == "":
		push_warning("Hunt not registered on the server: " + str(response.get("error", "")))

func _finish_server_hunt():
	if hunt_id == "" or not UserManager.is_user_authenticated():
		return
	var id := hunt_id
	hunt_id = ""
	var response = await ApiManager.finish_hunt(UserManager.get_auth_token(), id, monsters_caught)
	if response.has("monsterCredits"):
		print("🎟️ Server monster credits: ", response["monsterCredits"])
	else:
		push_warning("Hunt result not accepted by the server: " + str(response.get("error", "")))

func _goal() -> int:
	if catch_goal <= 0:
		return total_monsters
	return mini(catch_goal, total_monsters)

func _physics_process(_delta):
	if round_over or monsters_node == null:
		return
	_check_monster_status()

func _check_monster_status():
	var current_ids := {}
	for child in monsters_node.get_children():
		if not child is CharacterBody2D:
			continue
		var id = child.get_instance_id()
		current_ids[id] = true
		# The hook sets this meta when the box starts dropping on the monster
		if child.get_meta("is_being_captured", false) and tracked_monsters.has(id):
			tracked_monsters[id]["captured"] = true

	for id in tracked_monsters.keys():
		var data = tracked_monsters[id]
		if data["exists"] and not current_ids.has(id):
			data["exists"] = false
			if not data["captured"]:
				monsters_escaped += 1
				print("🏃 Monster escaped: ", data["name"])
				_update_counter()
				_check_round_end()

func _on_monster_caught(_monster_name: String, _count: int):
	if round_over:
		return
	monsters_caught += 1
	_update_counter()
	_check_round_end()

func _update_counter():
	if counter_label:
		counter_label.text = str(monsters_caught) + "/" + str(_goal())

func _check_round_end():
	if round_over or total_monsters == 0:
		return
	if monsters_caught >= _goal():
		round_over = true
		_finish_server_hunt()
		Sfx.play("win", 0.0)
		_show_congrats_panel()
	elif monsters_caught + monsters_escaped >= total_monsters:
		round_over = true
		_finish_server_hunt()
		Sfx.play("lose", 0.0)
		_show_lost_panel()

func _show_congrats_panel():
	print("🎉 Round won: ", monsters_caught, "/", total_monsters)
	var reward := GlobalInventory.record_win(Globals.hunt_zone)
	if congrats_panel:
		congrats_panel.visible = true
		_show_reward(reward)
	await get_tree().create_timer(congrats_delay).timeout
	_return_to_scene()

# Coins won on the congrats panel: zone bonus, plus the streak bonus for the first win of the day
func _show_reward(reward: Dictionary) -> void:
	var label := Label.new()
	var zone_name: String = HuntRules.zone(Globals.hunt_zone).name
	var lines := ["%s bonus: +%d coins" % [zone_name, reward.zone_bonus]]
	if reward.streak_bonus > 0:
		lines.append("Day %d streak: +%d coins" % [reward.streak, reward.streak_bonus])
	label.text = "\n".join(lines)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_label(label, 40)
	label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.position = Vector2(-300, -260)
	label.custom_minimum_size = Vector2(600, 0)
	congrats_panel.add_child(label)

func _show_lost_panel():
	print("😢 Round lost: caught ", monsters_caught, " of ", total_monsters)
	if lost_panel == null:
		return
	var subtitle: Label = lost_panel.get_node_or_null("Label2")
	if subtitle and monsters_caught > 0:
		subtitle.text = "You caught %d of %d. They are in your bag, try to catch them all next time!" % [monsters_caught, total_monsters]
	lost_panel.visible = true

func _add_lost_panel_buttons():
	var box := HBoxContainer.new()
	box.name = "Buttons"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 40)
	box.anchor_left = 0.0
	box.anchor_right = 1.0
	box.anchor_top = 0.68
	box.anchor_bottom = 0.68
	box.offset_top = -40
	box.offset_bottom = 40
	box.z_index = 16
	lost_panel.add_child(box)

	for entry in [["Try again", restart_game], ["Back to café", _return_to_scene]]:
		var btn := Button.new()
		btn.text = entry[0]
		btn.custom_minimum_size = Vector2(300, 90)
		UiStyle.style_button(btn, entry[0] == "Try again", 34)
		btn.pressed.connect(entry[1])
		box.add_child(btn)

func _return_to_scene():
	Globals.next_scene = return_scene_path
	SceneTransition.change_scene_to_packed(Globals.loading_screen, 0.2)

func restart_game():
	get_tree().reload_current_scene()
