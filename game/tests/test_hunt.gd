extends TestCase
# The hunt level: hook reach rules and win / lose rules.

var level: Node

func before_each() -> void:
	GlobalInventory.clear_inventory()
	GlobalInventory.mark_hint_seen("hunt")  # no hint overlay pausing the game
	level = load("res://Game/Gameplay.tscn").instantiate()
	level.get_node("MonsterCounterSystem").congrats_delay = 9999.0  # stay in the level
	level.get_node("UfoHat").play_intro = false  # hunter starts on the ground
	add_child(level)
	await frames(2)

func after_each() -> void:
	level.queue_free()
	await frames(1)

func _monsters() -> Node:
	return level.find_child("Monsters", true, false)

# Keeps one standing, non-dodging monster and returns it.
func _single_target() -> CharacterBody2D:
	var monsters := _monsters()
	monsters.dodge_chance = 0.0
	var target: CharacterBody2D = null
	for c in monsters.get_children():
		if c is CharacterBody2D:
			if target == null:
				target = c
			else:
				c.free()
	target.set_meta("dodge_chance", 0.0)  # each monster keeps its own copy (zone x trait)
	target.set_physics_process(false)
	return target

func _fire_from(distance: float) -> bool:
	var target := _single_target()
	var player: CharacterBody2D = level.get_node("Player")
	player.global_position = Vector2(target.global_position.x - distance, target.global_position.y)
	player.get_node("AnimatedSprite2D").flip_h = false
	await frames(10)
	player._shoot_hook()
	for i in 120:
		await frames(1)
		if not is_instance_valid(target) or target.get_meta("is_being_captured", false):
			return true
	return false

func test_point_blank_shot_misses() -> void:
	check(not await _fire_from(80.0), "hook must not grab right next to the player")

func test_close_shot_misses() -> void:
	check(not await _fire_from(140.0), "hook must not grab inside min_grab_distance")

func test_normal_shot_catches() -> void:
	check(await _fire_from(300.0), "hook should catch a standing monster at 300 px")

func test_catch_all_wins() -> void:
	var counter = level.get_node("MonsterCounterSystem")
	var total: int = counter.total_monsters
	check_eq(total, 4, "monsters in the level")
	for i in total:
		counter._on_monster_caught("Blue Monster", i + 1)
	check(counter.round_over, "round over")
	check(counter.congrats_panel.visible, "win panel shown")
	check(not counter.lost_panel.visible, "lost panel hidden")

func test_escapes_lose() -> void:
	var counter = level.get_node("MonsterCounterSystem")
	counter._on_monster_caught("Blue Monster", 1)
	# The others leave the level without being captured
	var first := true
	for c in _monsters().get_children():
		if c is CharacterBody2D:
			if first:
				c.set_meta("is_being_captured", true)
				first = false
			c.queue_free()
	await frames(3)
	check(counter.round_over, "round over")
	check(counter.lost_panel.visible, "lost panel shown")
	check(counter.lost_panel.get_node_or_null("Buttons") != null, "try again / back buttons exist")

func test_zone_and_traits_change_monsters() -> void:
	var monsters := _monsters()
	var orange: CharacterBody2D = null
	for c in monsters.get_children():
		if c is CharacterBody2D and GlobalInventory.monster_type_from_node_name(c.name) == "Orange Monster":
			orange = c
	check(orange != null, "level has an Orange monster")
	var zone: Dictionary = HuntRules.zone(Globals.hunt_zone)
	var expected: float = monsters.monster_speed * zone.speed * HuntRules.monster_trait("Orange Monster").speed
	check_eq(orange.get_meta("run_speed"), expected, "orange run speed = base x zone x trait")

func test_win_pays_zone_bonus() -> void:
	Globals.hunt_zone = "bones"
	var counter = level.get_node("MonsterCounterSystem")
	var before := GlobalInventory.coins
	for i in counter.total_monsters:
		counter._on_monster_caught("Blue Monster", i + 1)
	check(GlobalInventory.coins >= before + HuntRules.zone("bones").win_bonus, "zone bonus paid")
	check_eq(GlobalInventory.total_wins, 1, "win counted")
	Globals.hunt_zone = "canyon"
