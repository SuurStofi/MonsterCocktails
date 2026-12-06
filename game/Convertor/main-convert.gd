# main.gd
# Attach this to your main Node2D scene
extends Node2D

# References - adjust paths to match your scene structure
@onready var chamber = $Chamber
@onready var cocktail_inventory = $CocktailInventory  # Add the inventory scene to your main scene

# Store zombie nodes by type for returning counts
var zombie_nodes = {}

# Chamber status text in the top-left panel
var status_label: Label = null

func _ready():
	# Register all zombie nodes
	_register_zombies()
	
	# Connect chamber signals
	chamber.zombie_added.connect(_on_chamber_zombie_added)
	chamber.zombie_removed.connect(_on_chamber_zombie_removed)
	chamber.cocktail_ready.connect(_on_cocktail_ready)
	chamber.processing_started.connect(_on_processing_started)
	
	_create_ui()
	HintOverlay.show_once(self, "converter", PackedStringArray([
		"This is the converter. Drag monsters from the shelf into the chamber, up to 3.",
		"Then press \"Make cocktail\".\n1 monster: Basic Juice\n2 monsters: Double Mix\n3 monsters: Triple Blast",
		"Sell cocktails in the café for coins. Monsters are only used up when the cocktail is done.",
	]))
	
	print("Game ready!")

func _register_zombies():
	# Find all zombie nodes and register them by type
	for child in get_children():
		if child.has_method("add_zombie_back"):  # It's a zombie
			var zombie_type = child.zombie_type
			zombie_nodes[zombie_type] = child
			print("Registered zombie type: ", zombie_type, " with count: ", child.available_count)

func _on_chamber_zombie_added(zombie_type):
	print("✅ Chamber count +1: ", zombie_type)
	print("   Chamber now has: ", chamber.get_zombie_count(), " zombies")

func _on_chamber_zombie_removed(zombie_type):
	print("❌ Chamber count -1: ", zombie_type)
	
	# Return the zombie count back to the zombie node
	if zombie_nodes.has(zombie_type):
		zombie_nodes[zombie_type].add_zombie_back()
	
	print("   Chamber now has: ", chamber.get_zombie_count(), " zombies")

func _on_processing_started():
	print("⚗️ Processing started with ", chamber.get_zombie_count(), " zombies!")

func _on_cocktail_ready(cocktail_name, price):
	print("🍹 Cocktail ready: ", cocktail_name, " - Value: $", price)
	
	# Add cocktail to inventory
	if cocktail_inventory:
		cocktail_inventory.add_cocktail(cocktail_name)
		print("📦 Inventory updated for: ", cocktail_name)
	else:
		print("❌ ERROR: cocktail_inventory is null!")
		print("   Make sure CocktailInventory node exists in your scene")

const COCKTAIL_FOR_COUNT := ["", "Basic Juice", "Double Mix", "Triple Blast"]
var process_button: Button = null

# Chamber controls (top left): status, "Make cocktail" and "Empty chamber"
func _create_ui():
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(30, 220)  # below the monster shelf, above the café sign
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box())
	layer.add_child(panel)

	var ui_container := VBoxContainer.new()
	ui_container.add_theme_constant_override("separation", 18)
	panel.add_child(ui_container)

	var title := Label.new()
	title.text = "Monster Chamber"
	UiStyle.style_label(title, 40)
	ui_container.add_child(title)

	status_label = Label.new()
	status_label.name = "StatusLabel"
	status_label.custom_minimum_size = Vector2(360, 0)
	UiStyle.style_label(status_label, 26)
	ui_container.add_child(status_label)

	process_button = Button.new()
	process_button.text = "Make cocktail"
	process_button.custom_minimum_size = Vector2(360, 76)
	UiStyle.style_button(process_button, true, 30)
	process_button.pressed.connect(_on_process_button_pressed)
	ui_container.add_child(process_button)

	var clear_btn := Button.new()
	clear_btn.text = "Empty chamber"
	clear_btn.custom_minimum_size = Vector2(360, 64)
	UiStyle.style_button(clear_btn, false, 26)
	clear_btn.pressed.connect(_on_clear_button_pressed)
	ui_container.add_child(clear_btn)

	# Update status continuously
	var timer = Timer.new()
	timer.wait_time = 0.1
	timer.timeout.connect(_update_status)
	timer.autostart = true
	add_child(timer)
	_update_status()

func _update_status():
	if status_label == null or chamber == null:
		return
	var count: int = chamber.get_zombie_count()
	var text := "In chamber: %d / %d" % [count, chamber.max_zombies]
	if count > 0 and count < COCKTAIL_FOR_COUNT.size():
		text += "\nMakes: " + COCKTAIL_FOR_COUNT[count]
	else:
		text += "\nDrag monsters in"
	status_label.text = text
	if process_button:
		process_button.disabled = count == 0 or chamber.is_processing

func _on_process_button_pressed():
	chamber.start_processing()

func _on_clear_button_pressed():
	chamber.clear_chamber()

# Public function to sell a cocktail (you can use this later)
func sell_cocktail(cocktail_name: String) -> int:
	if not cocktail_inventory:
		return 0
	
	var count = cocktail_inventory.get_cocktail_count(cocktail_name)
	if count <= 0:
		print("❌ No ", cocktail_name, " to sell!")
		return 0
	
	cocktail_inventory.remove_cocktail(cocktail_name)
	
	# Return the price based on cocktail type
	var price = 0
	match cocktail_name:
		"Basic Juice":
			price = 10
		"Double Mix":
			price = 25
		"Triple Blast":
			price = 50
	
	print("💰 Sold ", cocktail_name, " for $", price)
	return price
