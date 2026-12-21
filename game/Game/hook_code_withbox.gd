extends RigidBody2D

# References
var player: CharacterBody2D = null
var caught_body: Node2D = null
var detection_area: Area2D = null

# State
enum HookState { SHOOTING, ATTACHED, RETRACTING }
var state: HookState = HookState.SHOOTING

# Physics settings
const SHOOT_SPEED: float = 800.0
const RETRACT_SPEED: float = 600.0
# Set in _ready from shop upgrades (GlobalInventory)
var shoot_speed: float = SHOOT_SPEED
var retract_speed: float = RETRACT_SPEED
# How far the hook flies before it comes back (was 400)
@export var max_distance: float = 550.0
# The hook cannot grab anything during the first part of its flight, so running up to a
# monster and firing point-blank does not work. Monsters further away get a chance to hop.
@export var min_grab_distance: float = 180.0
var start_position: Vector2 = Vector2.ZERO
var has_start_position: bool = false
var armed: bool = false

# Box drop settings
@export var box_fall_duration: float = 2.0  # Time in seconds for box to fall

# Capture tracking to prevent duplicates
var is_capturing: bool = false

# Visual feedback
var sprite: Sprite2D

func _ready() -> void:
	max_distance *= GlobalInventory.hook_range_multiplier()
	shoot_speed = SHOOT_SPEED * GlobalInventory.hook_speed_multiplier()
	retract_speed = RETRACT_SPEED * GlobalInventory.hook_speed_multiplier()
	# Disable gravity
	gravity_scale = 0.0
	lock_rotation = true
	
	# Get sprite
	sprite = get_node_or_null("Sprite2D")
	
	# Set collision: Hook = Layer 2, collides with Monsters (3) + Ground (4)
	collision_layer = 2
	# Ground only until armed, so an unarmed hook passes through monsters (see _update_armed)
	collision_mask = 8
	
	# Connect RigidBody2D collision (for ground)
	body_entered.connect(_on_body_entered)
	
	# Setup Area2D detection for monsters
	_setup_detection_area()
	
	print("🪝 Hook ready - Layer:", collision_layer, " Mask:", collision_mask)

func _setup_detection_area() -> void:
	# Check if Area2D already exists
	detection_area = get_node_or_null("DetectionArea")
	
	if detection_area == null:
		# Create Area2D programmatically
		detection_area = Area2D.new()
		detection_area.name = "DetectionArea"
		add_child(detection_area)
		
		# Copy collision shape from the hook
		var hook_collision = get_node_or_null("CollisionShape2D")
		if hook_collision:
			var area_collision = CollisionShape2D.new()
			area_collision.shape = hook_collision.shape
			detection_area.add_child(area_collision)
	
	# Set Area2D to detect monsters (layer 3)
	detection_area.collision_layer = 0
	detection_area.collision_mask = 4  # Layer 3 (monsters)
	
	# Connect signal
	detection_area.body_entered.connect(_on_monster_detected)
	
	print("🎯 Detection area setup complete")

func _on_monster_detected(body: Node2D) -> void:
	if state != HookState.SHOOTING or not armed:
		return
	
	print("🎯 Area detected: ", body.name, " | Group check: ", body.is_in_group("monsters"))
	
	if body.is_in_group("monsters"):
		linear_velocity = Vector2.ZERO
		print("✅ Monster detected via Area2D! Attaching...")
		_attach_to_monster(body)

func _physics_process(delta: float) -> void:
	if player == null:
		queue_free()
		return
	
	var distance = global_position.distance_to(player.global_position)
	
	match state:
		HookState.SHOOTING:
			if not armed:
				_update_armed()
			# Force straight trajectory
			if has_meta("shoot_direction"):
				var dir = get_meta("shoot_direction")
				linear_velocity = Vector2(shoot_speed * dir, 0)
			
			if distance > max_distance:
				print("🪝 Hook: Max distance reached, retracting")
				Sfx.play("miss")
				_start_retract()
		
		HookState.ATTACHED:
			if caught_body != null and is_instance_valid(caught_body):
				# Freeze the monster in place immediately
				if caught_body is CharacterBody2D:
					caught_body.velocity = Vector2.ZERO
					caught_body.set_physics_process(false)
				
				# Keep hook at the monster's position
				global_position = caught_body.global_position
				linear_velocity = Vector2.ZERO
				
				# Capture immediately (no need to wait for distance check)
				if not is_capturing:
					print("🪝 Hook: Monster caught, capturing at current position!")
					is_capturing = true
					_capture_monster()
		
		HookState.RETRACTING:
			var direction = (player.global_position - global_position).normalized()
			linear_velocity = direction * retract_speed
			
			if distance < 50.0:
				_return_to_player()

# Arm the hook once it has flown min_grab_distance. A monster it is already inside at that
# moment is grabbed then (Area2D only reports bodies when they enter).
func _update_armed() -> void:
	if not has_start_position:
		start_position = global_position
		has_start_position = true
	if global_position.distance_to(start_position) < min_grab_distance:
		return
	armed = true
	collision_mask = 12  # Monsters (layer 3 = 4) + Ground (layer 4 = 8)
	for body in detection_area.get_overlapping_bodies():
		if body.is_in_group("monsters") and state == HookState.SHOOTING:
			linear_velocity = Vector2.ZERO
			_attach_to_monster(body)
			return

func _integrate_forces(physics_state: PhysicsDirectBodyState2D) -> void:
	if state == HookState.SHOOTING and has_meta("shoot_direction"):
		var dir = get_meta("shoot_direction")
		physics_state.linear_velocity = Vector2(shoot_speed * dir, 0)
		physics_state.angular_velocity = 0.0

func _on_body_entered(body: Node) -> void:
	if state != HookState.SHOOTING:
		return
	
	print("🪝 Hook hit (ground): ", body.name)
	
	# This is for ground/walls - monsters are detected by Area2D
	if not body.is_in_group("monsters"):
		linear_velocity = Vector2.ZERO
		print("❌ Hit ground, retracting")
		_start_retract()

func _attach_to_monster(monster: Node2D) -> void:
	state = HookState.ATTACHED
	caught_body = monster
	
	if player:
		player.on_monster_hooked(monster)
	
	print("🪝 Attached to monster:", monster.name)

func _capture_monster() -> void:
	Sfx.play("catch")
	if caught_body == null or not is_instance_valid(caught_body):
		_return_to_player()
		return
	
	var monster_name = caught_body.name
	var monster_type = _determine_monster_type(monster_name)
	
	print("👾 Capturing monster: ", monster_name, " → Type: ", monster_type)
	
	# Add to GlobalInventory
	if has_node("/root/GlobalInventory"):
		var inventory = get_node("/root/GlobalInventory")
		if inventory.has_method("add_monster"):
			inventory.add_monster(monster_type)
			print("✅ Added to inventory!")
		else:
			print("⚠️ GlobalInventory.add_monster() not found!")
	else:
		print("⚠️ GlobalInventory autoload not found!")
	
	if player:
		player.on_monster_captured(caught_body)
	
	# Drop StaticBox on monster before disappearing
	_drop_static_box_on_monster()
	
	# Don't free the monster immediately, let the box animation handle it
	# caught_body.queue_free()
	# _return_to_player()

func _determine_monster_type(node_name: String) -> String:
	# An explicit "monster_type" meta on the monster node wins
	if caught_body and caught_body.has_meta("monster_type"):
		return caught_body.get_meta("monster_type")
	var inventory = get_node_or_null("/root/GlobalInventory")
	if inventory and inventory.has_method("monster_type_from_node_name"):
		var t: String = inventory.monster_type_from_node_name(node_name)
		if t != "":
			return t
	push_warning("Unknown monster node name: " + node_name + ", counting it as Blue Monster")
	return "Blue Monster"

func _find_node_by_name(node: Node, target_name: String) -> Node:
	# Check if this node matches
	if node.name == target_name:
		return node
	
	# Search all children recursively
	for child in node.get_children():
		var result = _find_node_by_name(child, target_name)
		if result != null:
			return result
	
	return null

func _drop_static_box_on_monster() -> void:
	# Search for World node recursively
	print("🔍 Searching for World node...")
	var world = _find_node_by_name(get_tree().root, "World")
	
	if world == null:
		print("⚠️ Could not find World node anywhere, skipping box drop")
		print("🔍 Scene tree root: ", get_tree().root.name)
		caught_body.queue_free()
		_return_to_player()
		return
	
	print("✅ Found World node at: ", world.get_path())
	
	var static_box = world.get_node_or_null("StaticBox-1")
	if static_box == null:
		print("⚠️ StaticBox-1 not found, trying to find any StaticBox...")
		# Try to find any node with "StaticBox" in its name
		for child in world.get_children():
			if "StaticBox" in child.name or "staticbox" in child.name.to_lower():
				static_box = child
				break
	
	if static_box == null:
		print("⚠️ No StaticBox found, skipping box drop")
		caught_body.queue_free()
		_return_to_player()
		return
	
	# Store the original parent and position
	var original_parent = static_box.get_parent()
	var monster_pos = caught_body.global_position
	
	# Ensure metadata is set for monsters.gd to skip this monster
	caught_body.set_meta("is_being_captured", true)
	print("🧊 Monster frozen at capture position: ", monster_pos)
	
	# Create a duplicate of the box to drop
	var falling_box = static_box.duplicate()
	get_tree().root.add_child(falling_box)
	
	# Position box high above the monster
	var start_y = monster_pos.y - 400
	falling_box.global_position = Vector2(monster_pos.x, start_y)
	
	print("📦 Dropping box on monster at: ", monster_pos, " (Fall duration: ", box_fall_duration, "s)")
	
	# Create a Tween for smooth animation over exactly box_fall_duration seconds
	var tween = create_tween()
	tween.set_ease(Tween.EASE_IN)  # Accelerate as it falls (gravity effect)
	tween.set_trans(Tween.TRANS_QUAD)  # Quadratic easing for realistic fall
	
	# Animate the box falling to the monster position
	tween.tween_property(falling_box, "global_position:y", monster_pos.y, box_fall_duration)
	
	# When the tween completes, handle the impact
	tween.finished.connect(func():
		Sfx.play("box_drop")
		print("💥 Box hit the monster!")
		
		# The flying hat (Game/ufo) beams the box and monster up, if there is one in the level
		var ufo = get_tree().get_first_node_in_group("ufo_hat")
		if ufo and is_instance_valid(caught_body):
			ufo.pick_up(falling_box, caught_body)
			_return_to_player()
			return

		# Small delay before cleanup
		await get_tree().create_timer(0.3).timeout
		
		# Clean up
		if is_instance_valid(falling_box):
			falling_box.queue_free()
		if is_instance_valid(caught_body):
			caught_body.queue_free()
		_return_to_player()
	)

func _start_retract() -> void:
	state = HookState.RETRACTING
	linear_velocity = Vector2.ZERO
	caught_body = null
	is_capturing = false  # Reset capture flag
	print("🪝 Retracting...")

func _return_to_player() -> void:
	if player:
		player.on_hook_returned()
	queue_free()

func set_direction(dir: float) -> void:
	start_position = global_position
	has_start_position = true
	linear_velocity = Vector2(shoot_speed * dir, 0)
	set_meta("shoot_direction", dir)
	
	if sprite:
		sprite.flip_h = (dir < 0)
		rotation_degrees = 0 if dir > 0 else 180
	
	print("🪝 Shooting direction: ", "RIGHT" if dir > 0 else "LEFT")
