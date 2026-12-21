extends TestCase
# The hat UFO, the shop scene and the café order board.

func before_each() -> void:
	GlobalInventory.clear_inventory()
	GlobalInventory.mark_hint_seen("hunt")

func test_ufo_beams_up_box_and_monster() -> void:
	var level: Node = load("res://Game/Gameplay.tscn").instantiate()
	level.get_node("UfoHat").play_intro = false
	level.get_node("MonsterCounterSystem").congrats_delay = 9999.0
	add_child(level)
	await frames(2)
	var ufo: UfoHat = level.get_node("UfoHat")
	ufo.pickup_fly_speed = 100000.0
	ufo.beam_up_time = 0.1
	var box := Node2D.new()
	var monster := Node2D.new()
	level.add_child(box)
	level.add_child(monster)
	box.global_position = ufo.global_position + Vector2(50, 400)
	ufo.pick_up(box, monster)
	for i in 60:
		await frames(1)
		if not is_instance_valid(box):
			break
	check(not is_instance_valid(box), "box beamed up and freed")
	check(not is_instance_valid(monster), "monster beamed up and freed")
	check_eq(ufo.state, UfoHat.State.PATROL, "back to patrol")
	level.queue_free()
	await frames(1)

func test_intro_drops_hunter() -> void:
	var level: Node = load("res://Game/Gameplay.tscn").instantiate()
	var ufo: UfoHat = level.get_node("UfoHat")
	ufo.intro_fly_time = 0.05
	ufo.drop_pause = 0.05
	level.get_node("MonsterCounterSystem").congrats_delay = 9999.0
	add_child(level)
	var player: Node2D = level.get_node("Player")
	await frames(2)
	check(not player.visible, "hunter rides in the hat during the intro")
	await ufo.intro_finished
	check(player.visible, "hunter dropped")
	check(player.is_physics_processing(), "hunter can move")
	level.queue_free()
	await frames(1)

func test_shop_scene_buys() -> void:
	var shop: Control = load("res://selling-spot/shop/shop.tscn").instantiate()
	add_child(shop)
	await frames(1)
	var row = shop.find_child("HookRange", true, false)
	check(row != null, "hook range row")
	check(row.get_node("Buy").disabled, "cannot afford with 0 coins")
	GlobalInventory.add_coins(100)
	await frames(1)
	check(not row.get_node("Buy").disabled, "affordable now")
	row.get_node("Buy").pressed.emit()
	check_eq(GlobalInventory.upgrade_level("hook_range"), 1, "bought through the scene")
	shop.queue_free()
	await frames(1)

func test_order_board_serves() -> void:
	var board = load("res://selling-spot/order_board.tscn").instantiate()
	add_child(board)
	await frames(1)
	var wanted: String = board.current_order
	check(board.get_node("%Serve").disabled, "nothing to serve")
	GlobalInventory.add_cocktail(wanted)
	await frames(1)
	board.get_node("%Serve").pressed.emit()
	check_eq(GlobalInventory.cocktails[wanted], 0, "cocktail served")
	check_eq(GlobalInventory.coins, board.order_price(wanted), "paid the order price")
	board.queue_free()
	await frames(1)
