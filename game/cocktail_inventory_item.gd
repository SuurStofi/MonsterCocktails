# cocktail_inventory_item.gd
# Attach to CocktailInventoryItem (HBoxContainer)
extends HBoxContainer

signal cocktail_clicked(cocktail_name)

var cocktail_name: String = ""
var current_count: int = 0

var sprite: TextureRect
var count_label: Label

# Queue setup data until _ready is called
var queued_name: String = ""
var queued_texture: Texture2D = null
var queued_count: int = 0

# Button for clicking
var click_button: Button

func _ready():
	# Get node references
	sprite = get_node("Sprite")
	count_label = get_node("CountLabel")
	
	# Set up text styling
	count_label.add_theme_font_size_override("font_size", 18)
	count_label.add_theme_color_override("font_color", Color.WHITE)
	count_label.add_theme_color_override("font_outline_color", Color.BLACK)
	count_label.add_theme_constant_override("outline_size", 3)
	
	# Apply queued setup FIRST
	if queued_name != "":
		_apply_setup(queued_name, queued_texture, queued_count)
	else:
		update_display(0)
	
	# Create button AFTER everything else is set up
	# Use call_deferred to ensure all layout is done
	call_deferred("_create_click_button")

func _create_click_button():
	# Create visible button with "Interact" text
	click_button = Button.new()
	click_button.text = "Sell"
	click_button.custom_minimum_size = Vector2(130, 40)
	click_button.pressed.connect(_on_clicked)
	UiStyle.style_button(click_button, false, 20)
	click_button.disabled = current_count <= 0
	
	# Add to the END
	add_child(click_button)
	
	print("✅ Click button created for: ", cocktail_name)

func _on_clicked():
	if current_count > 0:
		cocktail_clicked.emit(cocktail_name)
		print("🖱️ Clicked cocktail: ", cocktail_name)
	else:
		print("⚠️ Can't click - no cocktails available")

# Setup the cocktail with name and texture
func setup(name: String, texture: Texture2D):
	queued_name = name
	queued_texture = texture
	queued_count = 0
	
	# If already ready, apply immediately
	if sprite:
		_apply_setup(name, texture, 0)

func _apply_setup(name: String, texture: Texture2D, count: int):
	cocktail_name = name
	if texture and sprite:
		sprite.texture = texture
	update_display(count)

# Update the visual display
func update_display(count: int):
	if click_button:
		click_button.disabled = count <= 0
	if not sprite or not count_label:
		return
	
	current_count = count
	count_label.text = "x" + str(count)
	
	# Brighten if count > 0, dim if count = 0
	if count > 0:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)  # Full brightness
		_pulse_effect()
	else:
		sprite.modulate = Color(0.3, 0.3, 0.3, 1.0)  # Dimmed

# Pulse animation when count increases
func _pulse_effect():
	if not sprite:
		return
	
	var tween = create_tween()
	tween.tween_property(sprite, "scale", Vector2(1.2, 1.2), 0.1)
	tween.tween_property(sprite, "scale", Vector2(1.0, 1.0), 0.1)

# Add one to count
func add_one():
	update_display(current_count + 1)

# Get current count
func get_count() -> int:
	return current_count
