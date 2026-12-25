extends TestCase
# Pausing: menus, hints and the "turn your phone" cover must not undo each other's pause.

func after_each() -> void:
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

func test_pause_key_leaves_a_hint_paused() -> void:
	GlobalInventory.clear_inventory()
	GlobalInventory.mark_hint_seen("hunt")
	var level: Node = load("res://Game/Gameplay.tscn").instantiate()
	level.get_node("UfoHat").play_intro = false
	add_child(level)
	await frames(2)
	var menu: Control = null
	for node in level.find_children("*", "Control", true, false):
		if node.get_script() == load("res://pause_ui.gd"):
			menu = node
	check(menu != null, "pause menu found")
	var key := InputEventAction.new()
	key.action = "pause"
	key.pressed = true
	get_tree().paused = true  # as a hint does
	menu._unhandled_input(key)
	check(get_tree().paused, "still paused under the hint")
	check(not menu.visible, "pause menu does not open under a hint")
	get_tree().paused = false
	menu._unhandled_input(key)
	check(menu.visible and get_tree().paused, "opens in play")
	menu._unhandled_input(key)
	check(not menu.visible and not get_tree().paused, "closes again")
	level.queue_free()
	await frames(1)

func test_turning_the_phone_keeps_an_earlier_pause() -> void:
	get_tree().paused = true  # a hint or the pause menu is open
	Settings._set_portrait(true)
	Settings._set_portrait(false)
	check(get_tree().paused, "still paused after turning back")
	get_tree().paused = false
	Settings._set_portrait(true)
	check(get_tree().paused, "paused while upright")
	Settings._set_portrait(false)
	check(not get_tree().paused, "play goes on after turning back")
