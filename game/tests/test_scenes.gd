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

func _make_spawner() -> CustomerSpawner:
	var cafe: Node = load("res://selling-spot/selling-spot.tscn").instantiate()
	var spawner: CustomerSpawner = cafe.get_node("CustomerLayer/CustomerSpawner")
	spawner.get_parent().remove_child(spawner)
	cafe.free()
	spawner.first_customer_delay = 9999.0  # tests spawn by hand
	add_child(spawner)
	return spawner

func test_customer_walks_up_and_buys() -> void:
	var spawner := _make_spawner()
	await frames(1)
	var c := spawner.spawn_customer()
	c.walk_speed = 100000.0
	await idle_frames(4)
	check_eq(c.state, CafeCustomer.State.WAIT, "waiting at the counter")
	check_eq(c.position.x, spawner.get_node("Counter").position.x, "first in the queue stands at the counter")
	check(not c.try_serve(), "no cocktail, no sale")
	GlobalInventory.add_cocktail(c.order)
	var price := c.price
	GlobalInventory.add_cocktail(c.order)
	check(c.try_serve(), "sold")
	check(not c.try_serve(), "a second tap does not sell again")
	check_eq(GlobalInventory.cocktails[c.order], 1, "only one cocktail handed over")
	check_eq(GlobalInventory.coins, price, "paid")
	check_eq(price, spawner.order_price(c.order), "price includes the bonus")
	spawner.queue_free()
	await frames(1)

func test_queue_moves_up() -> void:
	var spawner := _make_spawner()
	await frames(1)
	var a := spawner.spawn_customer()
	var b := spawner.spawn_customer()
	for c in [a, b]:
		c.walk_speed = 100000.0
	await idle_frames(4)
	check(b.position.x > a.position.x, "second customer queues behind")
	a.patience = 0.01
	a._wait_left = 0.0
	await idle_frames(4)
	check_eq(spawner.queue.size(), 1, "tired customer left the queue")
	check_eq(b.position.x, spawner.get_node("Counter").position.x, "next customer moved up")
	spawner.queue_free()
	await frames(1)

func test_drawn_styles_load() -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		check(UiStyle.button_box("orange", state).texture != null, "orange " + state)
		check(UiStyle.button_box("purple", state).texture != null, "purple " + state)
	check(UiStyle.panel_box().texture != null, "panel")
	check(UiStyle.small_panel_box().texture != null, "chip")
