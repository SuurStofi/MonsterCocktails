# ufo_hat.gd
# The flying sombrero in the hunt. Everything it does can be tuned in the Inspector,
# and its look (idle / beam animations) is the SpriteFrames on the Sprite node.
#   1. Intro: flies in from the sky, comes down, and drops the hunter onto the ground.
#   2. Patrol: hovers above the level, drifting near the player.
#   3. Pick-up: when a box lands on a caught monster, it flies over and beams the box up.
class_name UfoHat
extends Node2D

signal intro_finished

@export_group("Intro")
## Play the intro (turn off to start the hunt with the hunter already on the ground).
@export var play_intro: bool = true
## Where the hat enters, relative to the hunter's start position.
@export var intro_start_offset: Vector2 = Vector2(-900, -700)
## How high above the hunter the hat stops to drop them.
@export var drop_height: float = 230.0
@export var intro_fly_time: float = 1.6
@export var drop_pause: float = 0.7

@export_group("Patrol")
## Height above the hunter's start position while patrolling.
@export var patrol_height: float = 300.0
## How far left/right of the player the hat drifts.
@export var patrol_range: float = 380.0
@export var patrol_speed: float = 260.0
@export var bob_amount: float = 14.0

@export_group("Pick-up")
## Height above a box where the hat hovers to beam it up.
@export var pickup_height: float = 200.0
@export var pickup_fly_speed: float = 900.0
@export var beam_up_time: float = 0.9

@export_group("Nodes")
@export var player_path: NodePath = ^"../Player"
@export var monsters_path: NodePath = ^"../Monsters"

@onready var sprite: AnimatedSprite2D = $Sprite

enum State { INTRO, PATROL, FLY_TO_BOX, BEAMING }
var state: State = State.PATROL
var _player: Node2D
var _ground_y: float = 0.0
var _time: float = 0.0
var _queue: Array = []  # [{box, monster}]

func _ready() -> void:
	add_to_group("ufo_hat")
	_player = get_node_or_null(player_path)
	if _player == null:
		return
	_ground_y = _player.global_position.y
	if play_intro:
		_play_intro()
	else:
		global_position = _player.global_position + Vector2(0, -patrol_height)
		state = State.PATROL
		intro_finished.emit.call_deferred()

# --- 1. Intro -------------------------------------------------------------

func _play_intro() -> void:
	state = State.INTRO
	var drop_point: Vector2 = _player.global_position + Vector2(0, -drop_height)
	global_position = _player.global_position + intro_start_offset
	# Hunter rides in the hat: hidden and frozen until dropped
	_player.visible = false
	_player.set_physics_process(false)
	_player.set_process_input(false)
	var monsters := get_node_or_null(monsters_path)
	if monsters:
		monsters.set_physics_process(false)

	sprite.play("idle")
	var tween := create_tween()
	tween.tween_property(self, "global_position", drop_point, intro_fly_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tween.finished
	sprite.play("beam_on")
	await get_tree().create_timer(drop_pause, false).timeout

	# Drop the hunter from the bottom of the hat; gravity does the rest
	_player.global_position = global_position + Vector2(0, 40)
	_player.visible = true
	_player.set("velocity", Vector2.ZERO)
	_player.set_physics_process(true)
	_player.set_process_input(true)
	Sfx.play("box_drop", 0.1)
	await get_tree().create_timer(0.4, false).timeout
	sprite.play("beam_off")

	# Rise to patrol height, then let the monsters start
	var rise := create_tween()
	rise.tween_property(self, "global_position:y", _ground_y - patrol_height, 0.8) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await rise.finished
	if monsters:
		monsters.set("_time", 0.0)  # restart their start_delay from now
		monsters.set_physics_process(true)
	state = State.PATROL
	intro_finished.emit()

# --- 2. Patrol and 3. Pick-up ---------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	match state:
		State.PATROL:
			if not _queue.is_empty():
				state = State.FLY_TO_BOX
				return
			if _player == null:
				return
			var target_x: float = _player.global_position.x + sin(_time * 0.5) * patrol_range
			var target := Vector2(target_x, _ground_y - patrol_height + sin(_time * 2.0) * bob_amount)
			global_position = global_position.move_toward(target, patrol_speed * delta)
		State.FLY_TO_BOX:
			var job: Dictionary = _queue[0]
			if not is_instance_valid(job.box):
				_finish_job()
				return
			var target: Vector2 = job.box.global_position + Vector2(0, -pickup_height)
			global_position = global_position.move_toward(target, pickup_fly_speed * delta)
			if global_position.distance_to(target) < 4.0:
				_beam_up(job)

## Called by the hook when its box has landed on a caught monster.
## The hat takes the box and the monster and frees them after beaming them up.
func pick_up(box: Node2D, monster: Node2D) -> void:
	_queue.append({"box": box, "monster": monster})

func _beam_up(job: Dictionary) -> void:
	state = State.BEAMING
	sprite.play("beam_on")
	Sfx.play("catch", 0.1)
	var tween := create_tween().set_parallel(true)
	for node in [job.box, job.monster]:
		if is_instance_valid(node):
			if node is CollisionObject2D:
				node.collision_layer = 0
				node.collision_mask = 0
			node.z_index = z_index + 1  # inside the beam, in front of it
			tween.tween_property(node, "global_position", global_position + Vector2(0, 20), beam_up_time) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_property(node, "scale", node.scale * 0.15, beam_up_time)
			tween.tween_property(node, "modulate:a", 0.0, beam_up_time).set_delay(beam_up_time * 0.6)
	await tween.finished
	for node in [job.box, job.monster]:
		if is_instance_valid(node):
			node.queue_free()
	sprite.play("beam_off")
	_finish_job()

func _finish_job() -> void:
	if not _queue.is_empty():
		_queue.pop_front()
	state = State.PATROL
