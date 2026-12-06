extends Camera2D

@export var player_path: NodePath
@onready var player: CharacterBody2D = get_node(player_path)

# --- Follow / smoothing ---
@export var follow_smooth: float = 6.0
@export var vertical_smooth: float = 6.0

# --- Horizontal look-ahead ---
@export var lookahead_distance: float = 140.0
@export var lookahead_smooth: float = 10.0
@export var estimated_player_max_speed: float = 400.0

# --- Vertical lead (low-gravity feel) ---
@export var jump_look_up: float = 60.0
@export var fall_look_down: float = 90.0
@export var vertical_neutral: float = 10.0

# --- Soft deadzone around the camera center (world units) ---
@export var deadzone_half_size: Vector2 = Vector2(70, 40)

# --- Optional level bounds ---
@export var use_limits: bool = false
@export var level_rect: Rect2 = Rect2(0, 0, 5550, 1100)  # Adjust to fit your full level size

var _lookahead_x_current: float = 0.0

func _ready() -> void:
	position_smoothing_enabled = false
	rotation_smoothing_enabled = false

func _physics_process(delta: float) -> void:
	if player == null:
		return

	# --- 1) Desired anchor near the player (with deadzone) ---
	var cam_pos: Vector2 = global_position
	var target: Vector2 = player.global_position

	var zone: Rect2 = Rect2(cam_pos - deadzone_half_size, deadzone_half_size * 2.0)
	if not zone.has_point(target):
		target.x = clamp(target.x, zone.position.x, zone.position.x + zone.size.x)
		target.y = clamp(target.y, zone.position.y, zone.position.y + zone.size.y)
	else:
		target = cam_pos

	# --- 2) Horizontal look-ahead based on player velocity.x ---
	var vx: float = player.velocity.x
	var speed_ratio: float = clamp(abs(vx) / max(1.0, estimated_player_max_speed), 0.0, 1.0)
	var dir: float = 1.0 if vx > 0.0 else -1.0 if vx < 0.0 else 0.0
	# var dir: float = signf(vx)  # if your build has signf()
	var lookahead_target: float = dir * lookahead_distance * speed_ratio
	_lookahead_x_current = lerp(_lookahead_x_current, lookahead_target, clamp(lookahead_smooth * delta, 0.0, 1.0))

	# --- 3) Vertical lead: bias up when rising, down when falling ---
	var vy: float = player.velocity.y
	var y_offset: float = vertical_neutral
	if not player.is_on_floor():
		if vy < 0.0:
			var r: float = clamp(-vy / 400.0, 0.0, 1.0)
			y_offset = -jump_look_up * r
		else:
			var r2: float = clamp(vy / 500.0, 0.0, 1.0)
			y_offset = fall_look_down * r2

	# Combine
	var desired: Vector2 = Vector2(target.x + _lookahead_x_current, target.y + y_offset)

	# --- 4) Level bounds ---
	if use_limits:
		desired = _clamp_to_level(desired)

	# --- 5) Smooth move toward desired ---
	var horiz_t: float = clamp(follow_smooth * delta, 0.0, 1.0)
	var vert_t: float  = clamp(vertical_smooth * delta, 0.0, 1.0)
	global_position.x = lerp(global_position.x, desired.x, horiz_t)
	global_position.y = lerp(global_position.y, desired.y, vert_t)

func _clamp_to_level(p: Vector2) -> Vector2:
	var half_view: Vector2 = (get_viewport_rect().size * 0.5) / zoom
	var min_x: float = level_rect.position.x + half_view.x
	var max_x: float = level_rect.position.x + level_rect.size.x - half_view.x
	var min_y: float = level_rect.position.y + half_view.y
	var max_y: float = level_rect.position.y + level_rect.size.y - half_view.y
	return Vector2(
		clamp(p.x, min_x, max_x),
		clamp(p.y, min_y, max_y)
	)
