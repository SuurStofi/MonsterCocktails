# currency_display.gd
# Shows coins in top-right corner
extends CanvasLayer  # Changed from Control to CanvasLayer so it overlays everything

var coin_label: Label
var coin_icon: TextureRect
var panel: PanelContainer
var container: Control

# Optional: Set coin icon texture in inspector
@export var coin_texture: Texture2D

func _ready():
	print("🔍 CurrencyDisplay _ready() called")
	
	# Connect to scene changes
	get_tree().node_added.connect(_on_scene_changed)
	
	# Initial setup
	_check_and_update_visibility()

func _on_scene_changed(_node):
	# Check visibility whenever scene changes
	_check_and_update_visibility()

func _check_and_update_visibility():
	var current_scene = get_tree().current_scene
	if current_scene:
		print("🔍 Current scene: ", current_scene.name)
	
	# Check if should hide
	if _should_hide():
		print("⚠️ Hiding currency display on this scene")
		visible = false
		return
	
	# Show if not hidden
	if not visible:
		print("✅ Showing currency display")
		visible = true
	
	# Create UI if not created yet
	if not container:
		print("✅ Creating currency UI")
		_create_ui_elements()
		_update_display()
		
		# Connect to global inventory
		if not GlobalInventory.coins_changed.is_connected(_on_coins_changed):
			GlobalInventory.coins_changed.connect(_on_coins_changed)
		
		print("💰 Currency display created. Coins: ", GlobalInventory.coins)

func _create_ui_elements():
	# Create a Control container for positioning
	container = Control.new()
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE  # Let clicks pass through
	
	# Position in top-right, more to the left and down
	var viewport_size = get_viewport().get_visible_rect().size
	container.offset_left = viewport_size.x - 400  # Changed from -350 to -400 (50px more left)
	container.offset_top = 20  # Changed from 10 to 70 (60px down)
	container.offset_right = viewport_size.x
	container.offset_bottom = 150
	print("📍 Currency display position: ", viewport_size.x - 400, ", 70")
	
	add_child(container)
	_create_ui()

func _is_menu_scene() -> bool:
	# Check if current scene is specifically the main menu
	var current_scene = get_tree().current_scene
	if not current_scene:
		return false
	
	var scene_name = current_scene.name.to_lower()
	# Only hide in main menu, not in other scenes
	return scene_name == "menu" or scene_name == "mainmenu" or scene_name == "main_menu"

func _should_hide() -> bool:
	# Hide on specific scenes
	var current_scene = get_tree().current_scene
	if not current_scene:
		return false
	
	# Get the actual scene file path
	var scene_path = current_scene.scene_file_path
	
	# List of scene paths where currency should be hidden
	var hide_scenes = [
		"res://Loading-Dependencies/loading.tscn",
		"res://Menu-Dependencies/menu.tscn"
	]
	
	for hide_scene in hide_scenes:
		if scene_path == hide_scene:
			print("🚫 Hiding currency on: ", scene_path)
			return true
	
	return false

func _create_ui():
	# Create panel background with transparent style
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(120, 50)
	
	# Make background transparent/semi-transparent
	var style_box = StyleBoxFlat.new()
	style_box.bg_color = Color(0, 0, 0, 0.3)  # Semi-transparent dark background
	style_box.set_corner_radius_all(8)  # Rounded corners
	style_box.set_border_width_all(2)
	style_box.border_color = Color(1, 0.84, 0, 0.5)  # Gold border, semi-transparent
	panel.add_theme_stylebox_override("panel", style_box)
	
	container.add_child(panel)
	
	# Container for icon + label
	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(hbox)
	
	# Coin icon
	coin_icon = TextureRect.new()
	coin_icon.custom_minimum_size = Vector2(32, 32)
	coin_icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	
	# Try to load coin texture
	if coin_texture:
		coin_icon.texture = coin_texture
	else:
		# Try to load default coin texture from common paths
		var possible_paths = [
			"res://assets/coin.png",
			"res://assets/ui/coin.png",
			"res://textures/coin.png",
			"res://sprites/coin.png",
			"res://coin.png"
		]
		
		var texture_loaded = false
		for path in possible_paths:
			if ResourceLoader.exists(path):
				coin_icon.texture = load(path)
				texture_loaded = true
				print("✅ Loaded coin texture from: ", path)
				break
		
		if not texture_loaded:
			print("⚠️ No coin texture found. Add coin.png to your project or set coin_texture in inspector")
			# Create a simple fallback yellow circle
			var circle = ColorRect.new()
			circle.color = Color.GOLD
			circle.custom_minimum_size = Vector2(28, 28)
			coin_icon.add_child(circle)
	
	hbox.add_child(coin_icon)
	
	# Spacer
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(8, 0)
	hbox.add_child(spacer)
	
	# Coin amount label
	coin_label = Label.new()
	coin_label.text = "0"
	coin_label.add_theme_font_size_override("font_size", 20)
	coin_label.add_theme_color_override("font_color", Color.GOLD)
	coin_label.add_theme_color_override("font_outline_color", Color.BLACK)
	coin_label.add_theme_constant_override("outline_size", 3)
	coin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hbox.add_child(coin_label)

func _update_display():
	if coin_label:
		coin_label.text = str(GlobalInventory.coins)

func _on_coins_changed(new_amount: int):
	_update_display()
	_play_coin_animation()
	print("💰 Coins updated: ", new_amount)

func _play_coin_animation():
	# Quick scale pulse when coins change
	if not panel:
		return
	
	var tween = create_tween()
	tween.tween_property(panel, "scale", Vector2(1.2, 1.2), 0.15)
	tween.tween_property(panel, "scale", Vector2(1.0, 1.0), 0.15)
