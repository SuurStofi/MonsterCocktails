extends TestCase
# The converter: slots show inventory counts, cocktails depend on how many monsters go in.

var level: Node

func before_each() -> void:
	GlobalInventory.clear_inventory()
	GlobalInventory.mark_hint_seen("converter")
	GlobalInventory.add_monster("Blue Monster")
	GlobalInventory.add_monster("Blue Monster")
	GlobalInventory.add_monster("Orange Monster")
	level = load("res://Convertor/Convert.tscn").instantiate()
	add_child(level)
	await frames(2)

func after_each() -> void:
	level.queue_free()
	await frames(1)

func test_slots_show_inventory_counts() -> void:
	var counts := {}
	for node in level.find_children("*", "Node2D", true, false):
		if "zombie_type" in node and "available_count" in node:
			counts[node.zombie_type] = node.available_count
	check_eq(counts.get("Blue Monster"), 2, "blue")
	check_eq(counts.get("Orange Monster"), 1, "orange")
	check_eq(counts.get("Purple Monster"), 0, "purple slot exists and is empty")
	check_eq(counts.size(), 4, "four monster slots")

func test_cocktail_depends_on_monster_count() -> void:
	var chamber = level.get_node("Chamber")
	var expected := {1: "Basic Juice", 2: "Double Mix", 3: "Triple Blast"}
	for n in expected:
		chamber.zombies_inside = []
		for i in n:
			chamber.zombies_inside.append({"type": "Blue Monster", "slot_node": null})
		check_eq(chamber._determine_cocktail()["name"], expected[n], "%d monsters" % n)
	chamber.zombies_inside = []

func test_sell_menu_covers_the_screen() -> void:
	var menu: Control = null
	for node in get_tree().root.find_children("*", "Control", true, false):
		if node.get_script() == load("res://cocktail_menu.gd"):
			menu = node
	check(menu != null, "sell menu found")
	menu.show_menu("Basic Juice")
	await frames(2)
	var screen := menu.get_viewport_rect().size
	check_eq(menu.size, screen, "menu fills the screen, so nothing behind it can be clicked")
	check(menu.panel.get_global_rect().get_center().distance_to(screen / 2) < 2.0, "panel is centered")
	check(menu.get_canvas_layer_node() != null and menu.get_canvas_layer_node().layer > 5, "above the chamber panel")
