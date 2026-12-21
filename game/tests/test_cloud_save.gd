extends TestCase
# Save dictionary, timestamps and the cloud prompt summary (no network: not logged in).

func before_each() -> void:
	GlobalInventory.clear_inventory()

func test_apply_round_trip_and_unknown_keys() -> void:
	GlobalInventory.add_monster("Blue Monster")
	GlobalInventory.add_coins(40)
	GlobalInventory.mark_hint_seen("hunt")
	var data := GlobalInventory.to_save_dict()
	GlobalInventory.clear_inventory()
	data["monsters"]["Fake Monster"] = 9
	data["hacker"] = true
	GlobalInventory.apply_save_dict(data)
	check_eq(GlobalInventory.get_monster_count("Blue Monster"), 1)
	check_eq(GlobalInventory.coins, 40)
	check(GlobalInventory.has_seen_hint("hunt"), "hints restored")
	check(not GlobalInventory.monsters.has("Fake Monster"), "unknown monster ignored")

func test_apply_does_not_touch_saved_at() -> void:
	await get_tree().process_frame  # let the save queued by before_each run first
	GlobalInventory.saved_at = 1000.0
	GlobalInventory.apply_save_dict({"coins": 5})
	await get_tree().process_frame
	await get_tree().process_frame
	check_eq(GlobalInventory.saved_at, 1000.0, "applying a save is not a new change")

func test_save_timestamps() -> void:
	GlobalInventory.saved_at = 1000.0
	GlobalInventory.save_to_file(false)
	check_eq(GlobalInventory.saved_at, 1000.0, "save without touch keeps the time")
	GlobalInventory.save_to_file()
	check(GlobalInventory.saved_at > 1000.0, "a real save updates the time")
	GlobalInventory.saved_at = 0.0
	GlobalInventory.load_from_file()
	check(GlobalInventory.saved_at > 1000.0, "time is loaded from the file")

func test_summary() -> void:
	var text := GlobalInventory.summarize({"coins": 25, "monsters": {"Blue Monster": 2, "Orange Monster": 1}, "cocktails": {"Double Mix": 1}})
	check_eq(text, "25 coins, 3 monsters, 1 cocktails")

func test_sync_needs_login() -> void:
	check(not GlobalInventory._cloud_ready(), "not logged in during tests")
	await GlobalInventory.sync_with_cloud()  # returns at once without network
	check(true, "sync returned")
