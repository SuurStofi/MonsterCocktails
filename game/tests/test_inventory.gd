extends TestCase
# GlobalInventory: monster names, counts, saving and loading.

func before_each() -> void:
	GlobalInventory.clear_inventory()

func test_monster_type_from_node_name() -> void:
	check_eq(GlobalInventory.monster_type_from_node_name("Monster-1"), "Blue Monster")
	check_eq(GlobalInventory.monster_type_from_node_name("monster_3"), "Violet Monster")
	check_eq(GlobalInventory.monster_type_from_node_name("Monster 4"), "Orange Monster")
	check_eq(GlobalInventory.monster_type_from_node_name("Monster-12"), "", "unknown number")
	check_eq(GlobalInventory.monster_type_from_node_name("Rock2"), "", "not a monster")

func test_add_and_remove_monsters() -> void:
	GlobalInventory.add_monster("Purple Monster")
	GlobalInventory.add_monster("Purple Monster")
	check_eq(GlobalInventory.get_monster_count("Purple Monster"), 2)
	check(GlobalInventory.remove_monster("Purple Monster"), "remove returns true")
	check_eq(GlobalInventory.get_monster_count("Purple Monster"), 1)
	GlobalInventory.remove_monster("Purple Monster")
	check(not GlobalInventory.remove_monster("Purple Monster"), "cannot go below zero")
	check_eq(GlobalInventory.get_monster_count("Purple Monster"), 0)

func test_save_and_load_round_trip() -> void:
	GlobalInventory.add_monster("Orange Monster")
	GlobalInventory.add_coins(25)
	GlobalInventory.mark_hint_seen("hunt")
	GlobalInventory.save_to_file()
	GlobalInventory.clear_inventory()
	check_eq(GlobalInventory.coins, 0, "cleared")
	GlobalInventory.load_from_file()
	check_eq(GlobalInventory.get_monster_count("Orange Monster"), 1, "monsters restored")
	check_eq(GlobalInventory.coins, 25, "coins restored")
	check(GlobalInventory.has_seen_hint("hunt"), "hints restored")
	check(GlobalInventory.save_path != GlobalInventory.SAVE_PATH, "tests use a scratch save")

func test_corrupt_save_starts_fresh() -> void:
	var file := FileAccess.open(GlobalInventory.save_path, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	GlobalInventory.load_from_file()
	check_eq(GlobalInventory.coins, 0)
	check_eq(GlobalInventory.get_monster_count("Blue Monster"), 0)

func test_save_values_are_clamped() -> void:
	var file := FileAccess.open(GlobalInventory.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"monsters": {"Blue Monster": -5, "Fake Monster": 99}, "coins": -10}))
	file.close()
	GlobalInventory.load_from_file()
	check_eq(GlobalInventory.get_monster_count("Blue Monster"), 0, "negative clamped")
	check(not GlobalInventory.monsters.has("Fake Monster"), "unknown keys ignored")
	check_eq(GlobalInventory.coins, 0, "negative coins clamped")
