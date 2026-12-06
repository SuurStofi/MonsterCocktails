extends CharacterBody2D

# Movement
@export var move_speed: float = 400.0
@export var jump_force: float = 400.0
@export var min_jump_force: float = 280.0  # Quick tap (30-60ms)
@export var max_jump_force: float = 520.0  # Long hold (200ms+)
@export var short_press_threshold: float = 0.08  # 80ms - quick tap
@export var long_press_threshold: float = 0.2  # 200ms - long hold
@export var gravity: float = 300.0
@export var air_control: float = 0.7
@export var max_fall_speed: float = 400.0

# References
@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

# UI button paths
@export var left_button_path: NodePath
@export var right_button_path: NodePath
@export var jump_button_path: NodePath
@export var attack_button_path: NodePath
@export var stop_button_path: NodePath

# Blink state
var _idle_time: float = 0.0
var _blink_playing: bool = false
var _blink_timer: Timer

# Hook/Harpoon mechanics
var trail: Line2D
var current_hook: RigidBody2D = null
var hooked_monster: Node2D = null
const HOOK_SCENE: PackedScene = preload("res://Game/hook.tscn")
const GUN_OFFSET_RIGHT = Vector2(30, -20)
const GUN_OFFSET_LEFT = Vector2(-30, -20)

# Hook state tracking
var can_shoot: bool = true
var is_hook_active: bool = false

# Jump state tracking
var jump_button_press_time: float = 0.0  # When button was pressed
var jump_button_is_pressed: bool = false  # Is button currently down
var is_jumping: bool = false  # Is player currently in air from jump

func _ready() -> void:
	# Blink timer setup
	_blink_timer = Timer.new()
	_blink_timer.one_shot = true
	_blink_timer.wait_time = 0.5
	add_child(_blink_timer)
	_blink_timer.timeout.connect(_on_blink_timeout)

	# Bind UI buttons to actions
	_bind_button_to_action(left_button_path, "move_left")
	_bind_button_to_action(right_button_path, "move_right")
	_bind_button_to_action(jump_button_path, "move_jump")
	_bind_button_to_action(attack_button_path, "attack")

	# Set button focus to none
	_set_button_focus_none(left_button_path)
	_set_button_focus_none(right_button_path)
	_set_button_focus_none(jump_button_path)
	_set_button_focus_none(attack_button_path)
	_set_button_focus_none(stop_button_path)

	# Trail (rope) setup
	trail = Line2D.new()
	add_child(trail)
	trail.width = 3.0
	trail.default_color = Color(0.6, 0.5, 0.4)  # Brown/tan rope color
	trail.z_index = -1  # Draw behind player

func _bind_button_to_action(path: NodePath, action: String) -> void:
	if path == NodePath():
		return
	var btn := get_node_or_null(path)
	if btn == null:
		return

	if btn is BaseButton:
		btn.toggle_mode = false
		btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		btn.keep_pressed_outside = true
		# Enable multi-touch for mobile
		if btn is TextureButton:
			btn.ignore_texture_size = true

	if btn.has_signal("button_down"):
		btn.button_down.connect(_on_action_down.bind(action))
	if btn.has_signal("button_up"):
		btn.button_up.connect(_on_action_up.bind(action))

func _set_button_focus_none(path: NodePath) -> void:
	if path == NodePath():
		return
	var c := get_node_or_null(path)
	if c and c is Control:
		c.focus_mode = Control.FOCUS_NONE

func _on_action_down(action: String) -> void:
	Input.action_press(action)

	# Track jump button press time
	if action == "move_jump" and not jump_button_is_pressed:
		jump_button_press_time = Time.get_ticks_msec() / 1000.0  # Convert to seconds
		jump_button_is_pressed = true

func _on_action_up(action: String) -> void:
	Input.action_release(action)

	# Handle jump button release - calculate press duration and jump
	if action == "move_jump" and jump_button_is_pressed:
		jump_button_is_pressed = false

		# Calculate how long the button was pressed
		var current_time = Time.get_ticks_msec() / 1000.0
		var press_duration = current_time - jump_button_press_time

		# Only jump if on floor
		if is_on_floor():
			_perform_adaptive_jump(press_duration)

func _physics_process(delta: float) -> void:
	# Apply gravity
	if not is_on_floor():
		velocity.y += gravity * delta
		if velocity.y > max_fall_speed:
			velocity.y = max_fall_speed
	elif velocity.y > 0.0:
		velocity.y = 0.0

	# Horizontal movement
	var direction: float = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var accel: float = 1.0 if is_on_floor() else air_control
	velocity.x = lerp(velocity.x, direction * move_speed, accel)

	# Handle keyboard/gamepad jump input (button press tracking)
	if Input.is_action_just_pressed("move_jump") and not jump_button_is_pressed:
		jump_button_press_time = Time.get_ticks_msec() / 1000.0
		jump_button_is_pressed = true

	if Input.is_action_just_released("move_jump") and jump_button_is_pressed:
		jump_button_is_pressed = false
		var current_time = Time.get_ticks_msec() / 1000.0
		var press_duration = current_time - jump_button_press_time

		if is_on_floor():
			_perform_adaptive_jump(press_duration)

	# Reset jumping state when landing
	if is_on_floor():
		is_jumping = false

	move_and_slide()

	# Flip sprite based on movement direction
	if direction != 0.0:
		anim.flip_h = direction < 0.0

	# Hook shooting
	if Input.is_action_just_pressed("attack") and can_shoot and current_hook == null:
		_shoot_hook()

	# Update trail if hook is active
	if current_hook != null and is_instance_valid(current_hook):
		_update_trail()
	else:
		trail.clear_points()

	# Animation handling
	_update_animations(delta)

func _perform_adaptive_jump(press_duration: float) -> void:
	"""
	Perform jump with height based on button press duration
	- Quick tap (< 80ms): Short jump
	- Normal press (80-200ms): Medium jump (interpolated)
	- Long hold (> 200ms): Maximum jump
	"""
	var calculated_jump_force: float

	if press_duration < short_press_threshold:
		# Quick tap - minimum jump
		calculated_jump_force = min_jump_force
	elif press_duration > long_press_threshold:
		# Long hold - maximum jump
		calculated_jump_force = max_jump_force
	else:
		# Normal press - interpolate between min and max
		var ratio = (press_duration - short_press_threshold) / (long_press_threshold - short_press_threshold)
		calculated_jump_force = lerp(min_jump_force, max_jump_force, ratio)

	# Apply the jump
	velocity.y = -calculated_jump_force
	is_jumping = true


func _update_animations(delta: float) -> void:
	var moving_horizontally: bool = abs(velocity.x) > 5.0
	
	# If hook is active, use attack animations
	if is_hook_active:
		if moving_horizontally:
			_play_once("run_attack")
		else:
			_play_once("idle_attack")
	else:
		# Normal animations when hook is not active
		if moving_horizontally:
			_idle_time = 0.0
			_stop_blink_if_any()
			_play_once("run")
		else:
			# Idle animation with blinking
			if not _blink_playing:
				_play_once("idle")
			
			if is_on_floor():
				_idle_time += delta
				# Start blink after 10 seconds of idling
				if _idle_time >= 10.0 and not _blink_playing:
					_start_blink()
			else:
				_idle_time = 0.0

func _shoot_hook() -> void:
	if current_hook != null:
		return
	
	# Determine direction based on sprite flip
	var dir: float = 1.0 if not anim.flip_h else -1.0
	
	# Instantiate hook
	current_hook = HOOK_SCENE.instantiate()
	get_parent().add_child(current_hook)
	
	# Position hook at gun position
	var gun_offset = GUN_OFFSET_RIGHT if dir > 0 else GUN_OFFSET_LEFT
	current_hook.global_position = global_position + gun_offset
	
	# Set hook properties
	current_hook.player = self
	current_hook.set_direction(dir)
	Sfx.play("hook_fire")
	
	# Update state
	can_shoot = false
	is_hook_active = true

func _update_trail() -> void:
	if current_hook == null or not is_instance_valid(current_hook):
		trail.clear_points()
		return
	
	trail.clear_points()
	
	# Get gun offset based on direction
	var gun_offset = GUN_OFFSET_RIGHT if not anim.flip_h else GUN_OFFSET_LEFT
	
	# Add points from gun to hook
	trail.add_point(gun_offset)
	trail.add_point(to_local(current_hook.global_position))

# Called by hook when it attaches to a monster
func on_monster_hooked(monster: Node2D) -> void:
	hooked_monster = monster
	print("Monster hooked: ", monster.name)

# Called by hook when monster is captured
func on_monster_captured(monster: Node2D) -> void:
	print("Monster captured: ", monster.name)
	hooked_monster = null
	# Play capture sound/effect here if you want

# Called by hook when it returns to player
func on_hook_returned() -> void:
	current_hook = null
	hooked_monster = null
	can_shoot = true
	is_hook_active = false
	trail.clear_points()

# Blink animation functions
func _start_blink() -> void:
	_blink_playing = true
	_idle_time = 0.0
	anim.play("blink")
	_blink_timer.start()

func _stop_blink_if_any() -> void:
	if _blink_playing:
		_blink_timer.stop()
		_blink_playing = false

func _on_blink_timeout() -> void:
	_blink_playing = false
	if abs(velocity.x) > 5.0:
		_play_once("run")
	else:
		_play_once("idle")

func _play_once(anim_name: String) -> void:
	if anim.animation != anim_name:
		anim.play(anim_name)
