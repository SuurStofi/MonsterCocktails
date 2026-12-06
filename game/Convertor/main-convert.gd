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
	
	# Optional: Create UI buttons for testing
	_create_ui()
	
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

# Create simple UI for testing
func _create_ui():
	var ui_container = VBoxContainer.new()
	ui_container.position = Vector2(10, 10)
	add_child(ui_container)
	
	# Title
	var title = Label.new()
	title.text = "=== MONSTER CHAMBER ==="
	title.add_theme_font_size_override("font_size", 16)
	ui_container.add_child(title)
	
	# Process button
	var process_btn = Button.new()
	process_btn.text = "Process Monsters"
	process_btn.pressed.connect(_on_process_button_pressed)
	ui_container.add_child(process_btn)
	
	# Clear chamber button
	var clear_btn = Button.new()
	clear_btn.text = "Clear Chamber"
	clear_btn.pressed.connect(_on_clear_button_pressed)
	ui_container.add_child(clear_btn)
	
	# Spacer
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	ui_container.add_child(spacer)
	
	# Status label
	status_label = Label.new()
	status_label.name = "StatusLabel"
	status_label.text = "Chamber: 0/3"
	ui_container.add_child(status_label)
	
	# Instructions
	var instructions = Label.new()
	instructions.text = "\n📋 Instructions:\n• Drag monsters TO chamber\n• Drag monsters FROM chamber\n  (drag away >100px to remove)"
	instructions.add_theme_font_size_override("font_size", 12)
	ui_container.add_child(instructions)
	
	# Update status continuously
	var timer = Timer.new()
	timer.wait_time = 0.1
	timer.timeout.connect(_update_status)
	timer.autostart = true
	add_child(timer)

func _update_status():
	# Keep a direct reference: the code-created VBoxContainer gets an auto name, so a node path lookup never found it
	var label = status_label
	if label and chamber:
		var count = chamber.get_zombie_count()
		var types = chamber.get_zombie_types()
		
		label.text = "Chamber: " + str(count) + "/" + str(chamber.max_zombies)
		
		if count > 0:
			label.text += "\nContains: " + ", ".join(types)
		else:
			label.text += "\n(empty)"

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
