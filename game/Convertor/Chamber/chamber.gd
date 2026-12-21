# chamber.gd
# Attach this to your Chamber Node2D
extends Node2D

signal zombie_added(zombie_type)
signal zombie_removed(zombie_type)
signal chamber_full
signal processing_started
signal cocktail_ready(cocktail_name, sell_price)

@export var max_zombies: int = 3
@export var processing_time: float = 10.0  # Changed to 10 seconds
@export var zombie_slot_spacing: float = 40.0  # Distance between zombie display slots
@export var piston_speed: float = 1.5  # How fast the piston moves (cycles per second) - decreased from 2.0

# References to child nodes
@onready var sprite = $ChamberSprite
@onready var drop_area = $DropArea

# Chamber state
var zombies_inside: Array = []  # Array of {type: String, slot_node: Node2D}
var is_processing: bool = false
var process_timer: float = 0.0

# Visual feedback
var original_modulate: Color
var original_sprite_scale: Vector2
var highlight_color: Color = Color(1.2, 1.2, 1.2, 1.0)

# Container for zombie slots
var zombie_slots_container: Node2D

# Capacity display label
var capacity_label: Label

# Timer display label
var timer_label: Label

func _ready():
	processing_time *= GlobalInventory.chamber_time_multiplier()
	original_modulate = sprite.modulate
	original_sprite_scale = sprite.scale
	
	# Add drop area to group so zombies can find it
	drop_area.add_to_group("chamber_drop_area")
	
	# Connect area signals for drag-and-drop
	drop_area.mouse_entered.connect(_on_mouse_entered)
	drop_area.mouse_exited.connect(_on_mouse_exited)
	
	# Create container for displaying zombies inside
	zombie_slots_container = Node2D.new()
	zombie_slots_container.name = "ZombieSlots"
	zombie_slots_container.position = Vector2(-50, 20)  # Adjust based on your chamber size
	add_child(zombie_slots_container)
	
	# Create capacity label
	_create_capacity_label()
	
	# Create timer label
	_create_timer_label()
	
	print("Chamber ready at position: ", global_position)

func _process(delta):
	if is_processing:
		process_timer += delta
		
		# Update timer display
		_update_timer_display()
		
		# Piston animation - squeeze and stretch zombies
		_animate_piston(delta)
		
		# Visual feedback during processing (pulse effect on chamber)
		var pulse = abs(sin(process_timer * 3.0))
		sprite.modulate = original_modulate.lerp(Color.YELLOW, pulse * 0.3)
		
		if process_timer >= processing_time:
			_finish_processing()

# Call this when a zombie is added to the chamber
func add_zombie(zombie_type: String) -> bool:
	if is_processing:
		print("Chamber is processing, can't add zombies!")
		return false
	
	if zombies_inside.size() >= max_zombies:
		print("Chamber is full!")
		chamber_full.emit()
		return false
	
	# Create visual slot for this zombie
	var slot = _create_zombie_slot(zombie_type, zombies_inside.size())
	
	zombies_inside.append({
		"type": zombie_type,
		"slot_node": slot
	})
	
	zombie_added.emit(zombie_type)
	print("Added zombie to chamber: ", zombie_type, " (", zombies_inside.size(), "/", max_zombies, ")")
	
	# Update capacity display
	_update_capacity_label()
	
	# Visual feedback
	_show_add_feedback()
	
	return true

# Create a draggable visual slot for zombie in chamber
func _create_zombie_slot(zombie_type: String, slot_index: int) -> Area2D:
	var slot = Area2D.new()
	slot.name = "ZombieSlot_" + str(slot_index)
	
	# Create visual sprite (showing the actual zombie)
	var visual = Sprite2D.new()
	
	# Try to find the zombie node to copy its texture
	var zombie_info = _get_zombie_info(zombie_type)
	if zombie_info.texture:
		visual.texture = zombie_info.texture
		
		# Calculate scale to make it a fixed size (e.g., 80x80 pixels)
		var texture_size = zombie_info.texture.get_size()
		var desired_size = 80.0  # Target size in pixels - adjust this to make bigger/smaller
		var scale_factor = desired_size / max(texture_size.x, texture_size.y)
		
		# Apply the calculated scale
		visual.scale = Vector2(scale_factor, scale_factor)
		visual.position = Vector2.ZERO
		
		print("Chamber zombie visual - Texture size: ", texture_size, " Scale: ", visual.scale)
	else:
		# Fallback to colored rectangle if texture not found
		var fallback = ColorRect.new()
		fallback.size = Vector2(30, 30)
		fallback.position = Vector2(-15, -15)
		
		match zombie_type:
			"Blue Monster":
				fallback.color = Color.BLUE
			"Purple Monster":
				fallback.color = Color.PURPLE
			"Violet Monster":
				fallback.color = Color.VIOLET
			"Orange Monster":
				fallback.color = Color.ORANGE
			_:
				fallback.color = Color.WHITE
		
		slot.add_child(fallback)
		visual.queue_free()
		visual = null
	
	if visual:
		# Store the visual scale so we can reference it later
		visual.set_meta("original_scale", visual.scale)
		slot.add_child(visual)
		slot.set_meta("visual_node", visual)
	
	# Add collision for dragging
	var collision = CollisionShape2D.new()
	var shape = CircleShape2D.new()
	shape.radius = 20
	collision.shape = shape
	slot.add_child(collision)
	
	# Position the slot
	slot.position = Vector2(slot_index * zombie_slot_spacing, 0)
	
	# Make it draggable
	slot.input_pickable = true
	slot.set_meta("zombie_type", zombie_type)
	slot.set_meta("slot_index", slot_index)
	
	# Visual feedback for hover
	slot.mouse_entered.connect(func(): 
		if not is_processing:
			var vis = slot.get_meta("visual_node", null)
			if vis:
				var orig_scale = vis.get_meta("original_scale", Vector2(0.5, 0.5))
				vis.scale = orig_scale * 1.1
	)
	slot.mouse_exited.connect(func(): 
		var vis = slot.get_meta("visual_node", null)
		if vis:
			var orig_scale = vis.get_meta("original_scale", Vector2(0.5, 0.5))
			vis.scale = orig_scale
	)
	
	# Connect drag signals
	slot.input_event.connect(_on_slot_input_event.bind(slot))
	
	zombie_slots_container.add_child(slot)
	return slot

# Helper to get zombie info from scene
func _get_zombie_info(zombie_type: String) -> Dictionary:
	var result = {"texture": null, "original_scale": Vector2.ONE}
	
	# Look for zombie nodes in parent's children
	var parent = get_parent()
	if not parent:
		return result
	
	for child in parent.get_children():
		if child.has_method("add_zombie_back"):  # It's a zombie node
			if child.zombie_type == zombie_type:
				# Get the sprite texture
				var sprite = child.get_node_or_null("ZombieSprite")
				if sprite and sprite.texture:
					result.texture = sprite.texture
					result.original_scale = sprite.scale
					return result
	
	return result

# Handle dragging zombies OUT of the chamber
var dragging_slot: Area2D = null
var drag_offset: Vector2 = Vector2.ZERO

func _on_slot_input_event(_viewport, event, _shape_idx, slot: Area2D):
	if is_processing:
		return
	
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging_slot = slot
			drag_offset = slot.global_position - get_global_mouse_position()
			slot.z_index = 100
		else:
			if dragging_slot:
				_end_slot_drag()

func _input(event):
	if dragging_slot and event is InputEventMouseMotion:
		dragging_slot.global_position = get_global_mouse_position() + drag_offset

func _end_slot_drag():
	if not dragging_slot:
		return
	
	var slot_index = dragging_slot.get_meta("slot_index")
	var zombie_type = dragging_slot.get_meta("zombie_type")
	
	# Check if dragged far enough away from chamber
	var distance = dragging_slot.global_position.distance_to(global_position)
	
	if distance > 100:  # Threshold distance to remove
		# Remove from chamber
		remove_zombie_by_index(slot_index)
	else:
		# Return to position
		var tween = create_tween()
		tween.tween_property(dragging_slot, "position", Vector2(slot_index * zombie_slot_spacing, 0), 0.2)
	
	dragging_slot.z_index = 0
	dragging_slot = null

# Remove zombie by its slot index
func remove_zombie_by_index(index: int):
	if index < 0 or index >= zombies_inside.size():
		return
	
	var zombie_data = zombies_inside[index]
	var zombie_type = zombie_data.type
	var slot_node = zombie_data.slot_node
	
	# Remove from array
	zombies_inside.remove_at(index)
	
	# Remove visual
	slot_node.queue_free()
	
	# Reposition remaining slots
	_reposition_slots()
	
	zombie_removed.emit(zombie_type)
	print("Removed zombie from chamber: ", zombie_type, " (", zombies_inside.size(), "/", max_zombies, ")")
	
	# Update capacity display
	_update_capacity_label()

# Reposition all slots after removal
func _reposition_slots():
	for i in range(zombies_inside.size()):
		var slot_node = zombies_inside[i].slot_node
		slot_node.set_meta("slot_index", i)
		
		var tween = create_tween()
		tween.tween_property(slot_node, "position", Vector2(i * zombie_slot_spacing, 0), 0.2)

# Call this to start the conversion process
func start_processing():
	if zombies_inside.is_empty():
		print("No zombies to process!")
		return
	
	if is_processing:
		print("Already processing!")
		return
	
	is_processing = true
	process_timer = 0.0
	processing_started.emit()
	_update_timer_display()
	print("Started processing ", zombies_inside.size(), " zombies...")

# Animate the piston effect - squish and stretch zombies
func _animate_piston(delta):
	# Calculate squeeze amount using sine wave
	var cycle_time = process_timer * piston_speed
	var squeeze = sin(cycle_time * PI * 2)  # Oscillates between -1 and 1
	
	# Map squeeze to scale: -1 = squeezed (wider), 1 = stretched (taller)
	var scale_x = 1.0 + squeeze * 0.3  # Varies between 0.7 and 1.3
	var scale_y = 1.0 - squeeze * 0.3  # Inverse of scale_x
	
	# Apply to all zombie slots
	for zombie_data in zombies_inside:
		var slot_node = zombie_data.slot_node
		var visual = slot_node.get_meta("visual_node", null)
		if visual:
			var original_scale = visual.get_meta("original_scale", Vector2(0.5, 0.5))
			visual.scale = Vector2(original_scale.x * scale_x, original_scale.y * scale_y)

# Internal: finish the processing
func _finish_processing():
	var cocktail = _determine_cocktail()
	Sfx.play("converter_done", 0.0)
	
	print("Processing complete! Created: ", cocktail.name)

	# The monsters are used up only now, so leaving the scene mid-way loses nothing
	var inventory = get_node_or_null("/root/GlobalInventory")
	if inventory:
		for zombie_data in zombies_inside:
			inventory.remove_monster(zombie_data.type)

	cocktail_ready.emit(cocktail.name, cocktail.price)
	
	# Clear all zombie slots
	for zombie_data in zombies_inside:
		zombie_data.slot_node.queue_free()
	
	# Reset chamber
	zombies_inside.clear()
	is_processing = false
	process_timer = 0.0
	sprite.modulate = original_modulate
	sprite.scale = original_sprite_scale
	
	# Update displays
	_update_capacity_label()
	_update_timer_display()

# Simple recipe system
func _determine_cocktail() -> Dictionary:
	var num_zombies = zombies_inside.size()
	
	match num_zombies:
		1:
			return {"name": "Basic Juice", "price": 10}
		2:
			return {"name": "Double Mix", "price": 25}
		3:
			return {"name": "Triple Blast", "price": 50}
		_:
			return {"name": "Mystery Drink", "price": 15}

# Visual feedback when zombie is added
func _show_add_feedback():
	var tween = create_tween()
	tween.tween_property(sprite, "scale", original_sprite_scale * 1.1, 0.1)
	tween.tween_property(sprite, "scale", original_sprite_scale, 0.1)
	tween.finished.connect(func(): sprite.scale = original_sprite_scale)

# Mouse hover effects
func _on_mouse_entered():
	if not is_processing:
		sprite.modulate = highlight_color

func _on_mouse_exited():
	if not is_processing:
		sprite.modulate = original_modulate

# Helper function to clear chamber manually
func clear_chamber():
	# Emit removed signal for each zombie
	for zombie_data in zombies_inside:
		zombie_removed.emit(zombie_data.type)
		zombie_data.slot_node.queue_free()
	
	zombies_inside.clear()
	is_processing = false
	process_timer = 0.0
	sprite.modulate = original_modulate
	sprite.scale = original_sprite_scale
	print("Chamber cleared")
	
	# Update displays
	_update_capacity_label()
	_update_timer_display()

# Check if chamber can accept more zombies
func can_accept_zombie() -> bool:
	return not is_processing and zombies_inside.size() < max_zombies

# Get current zombie count
func get_zombie_count() -> int:
	return zombies_inside.size()

# Get list of zombie types
func get_zombie_types() -> Array:
	var types = []
	for zombie_data in zombies_inside:
		types.append(zombie_data.type)
	return types

# Create capacity label under chamber
func _create_capacity_label():
	capacity_label = Label.new()
	capacity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	capacity_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	
	# Style the label
	capacity_label.add_theme_font_size_override("font_size", 20)
	capacity_label.add_theme_color_override("font_color", Color.WHITE)
	capacity_label.add_theme_color_override("font_outline_color", Color.BLACK)
	capacity_label.add_theme_constant_override("outline_size", 4)
	
	# Position below chamber sprite (adjust based on your sprite size)
	capacity_label.position = Vector2(-40, 60)  # Below chamber
	capacity_label.size = Vector2(80, 30)
	
	add_child(capacity_label)
	_update_capacity_label()

# Update the capacity display
func _update_capacity_label():
	if capacity_label:
		capacity_label.text = str(zombies_inside.size()) + "/" + str(max_zombies)
		
		# Change color based on fullness
		if zombies_inside.size() >= max_zombies:
			capacity_label.add_theme_color_override("font_color", Color.RED)
		elif zombies_inside.size() > 0:
			capacity_label.add_theme_color_override("font_color", Color.YELLOW)
		else:
			capacity_label.add_theme_color_override("font_color", Color.WHITE)

# Create timer label under capacity
func _create_timer_label():
	timer_label = Label.new()
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	
	# Style the label
	timer_label.add_theme_font_size_override("font_size", 18)
	timer_label.add_theme_color_override("font_color", Color.CYAN)
	timer_label.add_theme_color_override("font_outline_color", Color.BLACK)
	timer_label.add_theme_constant_override("outline_size", 4)
	
	# Position below capacity label
	timer_label.position = Vector2(-40, 90)  # Below chamber
	timer_label.size = Vector2(80, 30)
	timer_label.text = ""
	
	add_child(timer_label)

# Update timer display
func _update_timer_display():
	if not timer_label:
		return
	
	if is_processing:
		var time_remaining = processing_time - process_timer
		if time_remaining < 0:
			time_remaining = 0
		
		# Format as MM:SS
		var minutes = int(time_remaining) / 60
		var seconds = int(time_remaining) % 60
		timer_label.text = "%02d:%02d" % [minutes, seconds]
		timer_label.visible = true
	else:
		timer_label.text = ""
		timer_label.visible = false
