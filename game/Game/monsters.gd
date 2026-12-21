extends Node2D

# Speed at which monsters run away (player runs at 400)
@export var monster_speed: float = 230
# A calm monster gets spooked when the player comes closer than this.
# Keep it below the hook max_distance (550): the gap between the two is the "sneak window"
# where a standing player can still hit a calm monster.
@export var flee_radius: float = 400.0
# A spooked monster keeps running until the player is farther than this, then calms down.
# Set above the hook reach so a spooked monster ends up out of range and must be stalked again.
@export var calm_radius: float = 650.0
# Wander speed while calm (moves back and forth, no net drift)
@export var wander_speed: float = 70.0
# Chance (0-1) that a monster on the ground hops over an incoming hook
@export var dodge_chance: float = 0.35
# How hard the dodge hop is (pixels per second upwards)
@export var dodge_jump_speed: float = 600.0
# The hop starts when the hook is this close (pixels, horizontally)
@export var dodge_trigger_distance: float = 320.0
# Seconds before monsters start moving (lets the START splash finish)
@export var start_delay: float = 1.5

# DRAG YOUR BOUNDARY SPRITES HERE IN THE INSPECTOR!
@export var left_boundary_sprite: Node2D  # Drag the left edge sprite here
@export var right_boundary_sprite: Node2D  # Drag the right edge sprite here

# Optional: Distance buffer from sprite center (0 = exact position)
@export var boundary_buffer: float = 50.0

# Reference to the player
var player: CharacterBody2D

# Get all monster children
var monsters: Array[CharacterBody2D] = []

var _time: float = 0.0

# Boundary positions
var left_boundary_x: float = 0.0
var right_boundary_x: float = 0.0

func _ready():
	print("🔧 Monster Node2D script started (DRAGGABLE BOUNDARIES)")
	
	# Automatically find all CharacterBody2D children (the monsters)
	for child in get_children():
		if child is CharacterBody2D:
			monsters.append(child)
			print("✅ Found monster: ", child.name, " at X: ", child.global_position.x)
	
	print("📊 Total monsters found: ", monsters.size())
	_apply_zone_and_traits()
	
	# Find the player
	player = find_player()
	
	if player:
		print("✅ Player found: ", player.name, " at X: ", player.global_position.x)
	else:
		print("❌ Player NOT found!")
	
	# Set up boundaries from exported sprites
	_setup_boundaries()

# Each monster gets its own speed, flee radius and dodge chance from the zone and its type.
func _apply_zone_and_traits() -> void:
	var z: Dictionary = HuntRules.zone(Globals.hunt_zone)
	for monster in monsters:
		var t: Dictionary = HuntRules.monster_trait(GlobalInventory.monster_type_from_node_name(monster.name))
		monster.set_meta("run_speed", monster_speed * z.speed * t.speed)
		monster.set_meta("flee_radius", flee_radius * z.flee * t.flee)
		monster.set_meta("calm_radius", calm_radius * z.flee * t.flee)
		monster.set_meta("dodge_chance", clampf(dodge_chance * z.dodge * t.dodge, 0.0, 0.9))

func _setup_boundaries():
	if left_boundary_sprite:
		left_boundary_x = left_boundary_sprite.global_position.x
		print("✅ Left boundary set at X: ", left_boundary_x, " (from ", left_boundary_sprite.name, ")")
	else:
		print("⚠️ WARNING: Left boundary sprite not assigned!")
		print("   → Select Monsters node → Inspector → Drag left boundary sprite to 'Left Boundary Sprite' field")
	
	if right_boundary_sprite:
		right_boundary_x = right_boundary_sprite.global_position.x
		print("✅ Right boundary set at X: ", right_boundary_x, " (from ", right_boundary_sprite.name, ")")
	else:
		print("⚠️ WARNING: Right boundary sprite not assigned!")
		print("   → Select Monsters node → Inspector → Drag right boundary sprite to 'Right Boundary Sprite' field")
	
	if left_boundary_sprite and right_boundary_sprite:
		var distance = right_boundary_x - left_boundary_x
		print("🚪 Boundaries configured!")
		print("   Left: ", left_boundary_x)
		print("   Right: ", right_boundary_x)
		print("   Play area width: ", distance, " pixels")
		print("   Buffer: ", boundary_buffer, " pixels")
	else:
		print("❌ BOUNDARIES NOT SET! Monsters won't escape.")

func find_player() -> CharacterBody2D:
	# Method 1: Look for player in parent's children
	var parent = get_parent()
	if parent:
		for child in parent.get_children():
			if child.name == "Player" and child is CharacterBody2D:
				return child
	
	# Method 2: Search entire scene tree
	var root = get_tree().root
	return find_player_recursive(root)

func find_player_recursive(node: Node) -> CharacterBody2D:
	if node.name == "Player" and node is CharacterBody2D:
		return node
	
	for child in node.get_children():
		var result = find_player_recursive(child)
		if result:
			return result
	
	return null

func _physics_process(delta):
	if player == null:
		return
	_time += delta
	var started := _time >= start_delay
	
	# Move each monster away from the player
	for monster in monsters:
		if monster == null or not is_instance_valid(monster):
			continue
		
		# Skip monsters that are being captured (frozen for box drop)
		if monster.has_meta("is_being_captured") and monster.get_meta("is_being_captured"):
			continue
		
		# Check if monster reached world end BEFORE moving
		if check_boundaries(monster):
			continue  # Skip this monster if it escaped
		
		# Calculate direction ONLY on X-axis (horizontal)
		var direction_x = monster.global_position.x - player.global_position.x
		
		# Spooked state: starts inside flee_radius, ends outside calm_radius
		var dist := absf(direction_x)
		var spooked: bool = monster.get_meta("spooked", false)
		if dist < monster.get_meta("flee_radius", flee_radius):
			spooked = true
		elif dist > monster.get_meta("calm_radius", calm_radius):
			spooked = false
		monster.set_meta("spooked", spooked)

		# Dodging works even during start_delay, so the opening seconds are not a free catch
		_try_dodge(monster)

		if not started:
			monster.velocity.x = 0.0
		elif spooked:
			# Run away horizontally
			var run_speed: float = monster.get_meta("run_speed", monster_speed)
			monster.velocity.x = run_speed if direction_x > 0 else -run_speed
		else:
			# Player is far: wander back and forth around the current spot
			var phase := float(monster.get_instance_id() % 628) / 100.0
			monster.velocity.x = sin(_time * 1.5 + phase) * wander_speed
		
		# Apply gravity (important for platformers!)
		if not monster.is_on_floor():
			monster.velocity.y += 980 * delta  # Gravity
		
		# Move the monster
		monster.move_and_slide()

# Maybe hop over the player's hook as it comes in. Each hook gets one roll per monster.
func _try_dodge(monster: CharacterBody2D) -> void:
	var chance: float = monster.get_meta("dodge_chance", dodge_chance)
	if chance <= 0.0 or not monster.is_on_floor():
		return
	var hook = player.get("current_hook")
	if hook == null or not is_instance_valid(hook):
		return
	if hook.get("state") != 0:  # 0 = SHOOTING
		return
	var dx: float = monster.global_position.x - hook.global_position.x
	var moving_toward: bool = signf(dx) == signf(hook.linear_velocity.x)
	if not moving_toward or absf(dx) > dodge_trigger_distance:
		return
	var hook_id: int = hook.get_instance_id()
	if monster.get_meta("dodge_roll_hook", 0) == hook_id:
		return
	monster.set_meta("dodge_roll_hook", hook_id)
	if randf() < chance:
		monster.velocity.y = -dodge_jump_speed
		Sfx.play("dodge")

func check_boundaries(monster: CharacterBody2D) -> bool:
	if monster == null or not is_instance_valid(monster):
		return false
	
	var monster_x = monster.global_position.x
	
	# Check left boundary
	if left_boundary_sprite:
		var escape_point = left_boundary_x + boundary_buffer
		if monster_x <= escape_point:
			monster_escaped(monster)
			return true
	
	# Check right boundary
	if right_boundary_sprite:
		var escape_point = right_boundary_x - boundary_buffer
		if monster_x >= escape_point:
			monster_escaped(monster)
			return true
	
	return false

func monster_escaped(monster: CharacterBody2D):
	if monster == null or not is_instance_valid(monster):
		return
	
	print("🏃 Monster escaped and removed: ", monster.name)
	monsters.erase(monster)
	monster.queue_free()  # Remove from scene
