extends TestCase
# Pausing: menus, hints and the "turn your phone" cover must not undo each other's pause.

func after_each() -> void:
	Globals._pause_holders.clear()
	get_tree().paused = false
	SceneTransition.is_transitioning = false

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func test_win_screen_waits_while_paused() -> void:
	GlobalInventory.clear_inventory()
	GlobalInventory.mark_hint_seen("hunt")
	var old_scene := Globals.next_scene
	SceneTransition.is_transitioning = true  # block the real scene change, it would end the tests
	var level: Node = load("res://Game/Gameplay.tscn").instantiate()
	level.get_node("UfoHat").play_intro = false
	var counter: Node = level.get_node("MonsterCounterSystem")
	counter.congrats_delay = 0.1
	add_child(level)
	await frames(2)
	Globals.next_scene = ""
	counter.round_over = true
	counter._show_congrats_panel()
	get_tree().paused = true
	await _wait(0.3)
	check_eq(Globals.next_scene, "", "stays on the win screen while paused")
	get_tree().paused = false
	await _wait(0.3)
	check_eq(Globals.next_scene, counter.return_scene_path, "goes back to the café after unpausing")
	Globals.next_scene = old_scene
	level.queue_free()
	await frames(1)

func _hint() -> HintOverlay:
	var hint := HintOverlay.new()
	hint.pages = ["Only page"]
	hint.hint_id = "test"
	return hint

func _pause_key() -> InputEventAction:
	var key := InputEventAction.new()
	key.action = "pause"
	key.pressed = true
	return key

func _hunt() -> Node:
	GlobalInventory.clear_inventory()
	GlobalInventory.mark_hint_seen("hunt")
	var level: Node = load("res://Game/Gameplay.tscn").instantiate()
	level.get_node("UfoHat").play_intro = false
	return level

func _pause_menu(level: Node) -> Control:
	for node in level.find_children("*", "Control", true, false):
		if node.get_script() == load("res://pause_ui.gd"):
			return node
	return null

func test_pause_key_opens_and_closes_the_menu() -> void:
	var level := _hunt()
	add_child(level)
	await frames(2)
	var menu := _pause_menu(level)
	check(menu != null, "pause menu found")
	menu._unhandled_input(_pause_key())
	check(menu.visible and get_tree().paused, "opens in play")
	menu._unhandled_input(_pause_key())
	check(not menu.visible and not get_tree().paused, "closes again")
	level.queue_free()
	await frames(1)

func test_pause_key_does_nothing_under_a_hint() -> void:
	var level := _hunt()
	add_child(level)
	await frames(2)
	var menu := _pause_menu(level)
	var hint := _hint()
	get_tree().root.add_child(hint)
	menu._unhandled_input(_pause_key())
	check(get_tree().paused and not menu.visible, "still paused under the hint, no menu")
	hint._next_page()
	check(not get_tree().paused, "closing the hint starts the hunt")
	level.queue_free()
	await frames(1)

func test_a_hint_over_the_pause_menu_cannot_freeze_the_hunt() -> void:
	var level := _hunt()
	add_child(level)
	await frames(2)
	var menu := _pause_menu(level)
	menu._unhandled_input(_pause_key())
	var hint := _hint()
	get_tree().root.add_child(hint)
	menu._unhandled_input(_pause_key())
	check(menu.visible and get_tree().paused, "the key does not close the menu under the hint")
	hint._next_page()
	check(menu.visible and get_tree().paused, "the menu is still there to continue from")
	menu.close()
	check(not get_tree().paused, "and continues the hunt")
	level.queue_free()
	await frames(1)

func test_pause_key_does_nothing_while_the_scene_changes() -> void:
	var level := _hunt()
	add_child(level)
	await frames(2)
	SceneTransition.is_transitioning = true
	_pause_menu(level)._unhandled_input(_pause_key())
	check(not get_tree().paused, "the next scene must not start paused")
	level.queue_free()
	await frames(1)

func test_leaving_the_hunt_releases_its_pause() -> void:
	var level := _hunt()
	add_child(level)
	await frames(2)
	_pause_menu(level).open()
	check(get_tree().paused, "paused")
	level.queue_free()
	await frames(2)
	check(not get_tree().paused, "not paused once the hunt is gone")

func test_turning_the_phone_and_hints_do_not_mix_up_their_pauses() -> void:
	Settings._set_portrait(true)
	check(get_tree().paused, "paused while upright")
	var hint := _hint()
	get_tree().root.add_child(hint)
	Settings._set_portrait(false)
	check(get_tree().paused, "the hint still pauses after turning back")
	Settings._set_portrait(true)
	hint._next_page()
	check(get_tree().paused, "still upright")
	Settings._set_portrait(false)
	check(not get_tree().paused, "play goes on")
	await frames(1)
