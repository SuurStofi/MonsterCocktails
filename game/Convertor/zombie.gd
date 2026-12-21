# zombie.gd
# Attach this to your Zombie Area2D node
extends Area2D

signal zombie_used(zombie)
signal zombie_removed_from_chamber(zombie)

# Zombie properties
# Must match a GlobalInventory monster name: "Blue Monster", "Purple Monster", "Violet Monster", "Orange Monster"
@export var zombie_type: String = "Blue Monster"
@export var zombie_name: String = "Blue Monster"
# Size the sprite is scaled to, so every monster texture shows at the same size
@export var display_size: float = 140.0
# How many of this monster the player can still drop into the chamber.
# Set from GlobalInventory on _ready (caught monsters); only removed from the
# inventory when the chamber finishes processing.
var available_count: int = 0

# References
@onready var sprite = $ZombieSprite

# Dragging state
var is_dragging: bool = false
var drag_offset: Vector2 = Vector2.ZERO
var original_position: Vector2
var original_z_index: int
var has_been_dropped: bool = false  # Track if already dropped this drag

# Visual settings
var hover_scale: Vector2 = Vector2(1.1, 1.1)
var normal_scale: Vector2 = Vector2(1.0, 1.0)
var original_sprite_scale: Vector2  # Store the original sprite scale

# Optional: Label to show count
var count_label: Label = null

func _ready():
	original_position = global_position
	original_z_index = z_index
	
	# Normalise the sprite size so different monster textures look the same
	if sprite.texture and display_size > 0.0:
		var tex_size: Vector2 = sprite.texture.get_size()
		var f: float = display_size / max(tex_size.x, tex_size.y)
		sprite.scale = Vector2(f, f)
	# Store the sprite's original scale
	original_sprite_scale = sprite.scale

	# Count = monsters caught in gameplay
	var inventory = get_node_or_null("/root/GlobalInventory")
	if inventory:
		available_count = inventory.get_monster_count(zombie_type)
	
	# Enable input processing
	input_pickable = true
	
	# Connect mouse signals
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	
	# Create count label
	_create_count_label()
	_update_count_display()
	
	print("Converter slot ready: ", zombie_name, " - Count: ", available_count)

func _process(_delta):
	if is_dragging:
		# Follow mouse
		global_position = get_global_mouse_position() + drag_offset

func _input_event(_viewport, event, _shape_idx):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				# Only allow dragging if we have zombies available
				if available_count > 0:
					_start_drag()
				else:
					print("No more zombies available!")
			else:
				_end_drag()

func _start_drag():
	is_dragging = true
	has_been_dropped = false  # Reset for new drag
	drag_offset = global_position - get_global_mouse_position()
	
	# Visual feedback
	z_index = 100  # Bring to front
	sprite.scale = original_sprite_scale * hover_scale
	
	print("Started dragging: ", zombie_name)

func _end_drag():
	is_dragging = false
	sprite.scale = original_sprite_scale
	z_index = original_z_index
	
	# Check if dropped on a chamber
	var dropped_on_chamber = _check_chamber_drop()
	
	if dropped_on_chamber:
		print("Zombie dropped on chamber!")
		zombie_used.emit(self)
	
	# ALWAYS return to original position after drag
	# Even if successfully dropped, the visual zombie stays in place
	_return_to_start()

func _check_chamber_drop() -> bool:
	# Don't allow dropping multiple times in one drag
	if has_been_dropped:
		return false
	
	# Get all overlapping areas
	var overlapping = get_overlapping_areas()
	
	for area in overlapping:
		# Check if this is a chamber's drop area
		if area.is_in_group("chamber_drop_area"):
			var chamber = area.get_parent()
			
			# Try to add zombie to chamber
			if chamber.has_method("can_accept_zombie") and chamber.can_accept_zombie():
				if chamber.add_zombie(zombie_type):
					# Decrease available count
					available_count -= 1
					_update_count_display()
					has_been_dropped = true  # Mark as dropped
					print("Zombie added to chamber. Remaining: ", available_count)
					return true
	
	return false

func _return_to_start():
	# Smooth return animation
	var tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(self, "global_position", original_position, 0.3)

func _on_mouse_entered():
	if not is_dragging and available_count > 0:
		sprite.scale = original_sprite_scale * hover_scale
		# Optional: change cursor
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)

func _on_mouse_exited():
	if not is_dragging:
		sprite.scale = original_sprite_scale
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)

# Create visual count display
func _create_count_label():
	count_label = Label.new()
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	
	# Style the label
	count_label.add_theme_font_size_override("font_size", 24)
	count_label.add_theme_color_override("font_color", Color.WHITE)
	count_label.add_theme_color_override("font_outline_color", Color.BLACK)
	count_label.add_theme_constant_override("outline_size", 5)
	
	# Position in top-right corner of sprite
	# Adjust these values based on your sprite size
	count_label.position = Vector2(20, -40)  # Top-right
	count_label.size = Vector2(50, 40)
	
	add_child(count_label)

func _update_count_display():
	if count_label:
		count_label.text = "x" + str(available_count)
		
		# Gray out if no zombies available
		if available_count <= 0:
			sprite.modulate = Color(0.5, 0.5, 0.5, 1.0)
			input_pickable = false
		else:
			sprite.modulate = Color.WHITE
			input_pickable = true

# Public method to add zombies back (when removed from chamber)
func add_zombie_back():
	available_count += 1
	_update_count_display()
	print("Zombie returned. Available: ", available_count)

# Optional: Method to set zombie type dynamically
func setup(type: String, texture: Texture2D = null):
	zombie_type = type
	zombie_name = type
	
	if texture:
		sprite.texture = texture
