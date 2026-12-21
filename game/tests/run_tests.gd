# run_tests.gd
# Minimal test runner (no addons). Runs every tests/test_*.gd file, then quits with
# exit code 1 if anything failed.
#   godot --headless --path game res://tests/run_tests.tscn
extends Node

const TEST_DIR := "res://tests/"
const TEST_SAVE := "user://test_inventory_save.json"

func _ready() -> void:
	# Never touch the player's real save
	GlobalInventory.save_path = TEST_SAVE
	Sfx.enabled = false

	var total := 0
	var failed: Array[String] = []
	var files := DirAccess.get_files_at(TEST_DIR)
	files.sort()
	for file in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")) or file == "test_case.gd":
			continue
		var script: Script = load(TEST_DIR + file)
		var suite: TestCase = script.new()
		add_child(suite)
		for method in suite.get_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			total += 1
			suite.current_test = file.get_basename() + "." + name
			var before := suite.failures.size()
			suite.checks_made = 0
			await suite.before_each()
			await suite.call(name)
			await suite.after_each()
			if suite.checks_made == 0:
				suite.failures.append(suite.current_test + ": made no checks (did it crash? look for SCRIPT ERROR above)")
			var ok := suite.failures.size() == before
			print(("  ok   " if ok else "  FAIL ") + suite.current_test)
		failed.append_array(suite.failures)
		suite.queue_free()
		await get_tree().process_frame

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("\n%d tests, %d failures" % [total, failed.size()])
	for f in failed:
		print("  - " + f)
	get_tree().quit(1 if failed.size() > 0 else 0)
