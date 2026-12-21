# customer.gd
# A monster that walks up to the SOL café, asks for a cocktail and pays when you tap it.
# Look and feel are set in customer.tscn (Body sprite, Bubble) and in the Inspector here.
# The spawner (customer_spawner.gd) gives each customer its monster picture, order and queue spot.
class_name CafeCustomer
extends Node2D

signal left_cafe(customer: CafeCustomer)
## Emitted when the customer turns to walk away (served or tired of waiting).
signal leaving(customer: CafeCustomer)
signal served(customer: CafeCustomer, coins: int)

@export_group("Look")
## Height of the monster on screen, in pixels; the picture is scaled to fit.
@export var body_height: float = 190.0
## How high the monster hops while walking.
@export var bob_height: float = 14.0
## How much it rocks left and right while walking, in degrees.
@export var rock_degrees: float = 6.0
@export var steps_per_second: float = 3.2

@export_group("Behaviour")
@export var walk_speed: float = 230.0
## Seconds a customer waits at the café before giving up.
@export var patience: float = 30.0

enum State { WALK_IN, WAIT, LEAVE }
var state: State = State.WALK_IN
var order: String = ""
var price: int = 0
var target_x: float = 0.0
var exit_x: float = -200.0
var _wait_left: float = 0.0
var _step: float = 0.0
var _busy := false  # true while a little animation (hop, shake) runs
var _done := false  # served or gave up: no more selling to this customer

@onready var body: Sprite2D = $Body
@onready var bubble: Node2D = $Bubble
@onready var icon: Sprite2D = $Bubble/Icon
@onready var price_label: Label = $Bubble/Price
@onready var pick: Control = $Pick  # tap area; a Control so it wins over buttons behind it

## Called by the spawner before the customer is added to the scene tree.
func setup(monster_texture: Texture2D, order_name: String, order_price: int, order_icon: Texture2D) -> void:
	order = order_name
	price = order_price
	if is_node_ready():
		_apply(monster_texture, order_icon)
	else:
		ready.connect(_apply.bind(monster_texture, order_icon), CONNECT_ONE_SHOT)

func _apply(monster_texture: Texture2D, order_icon: Texture2D) -> void:
	body.texture = monster_texture
	if monster_texture:
		var s := body_height / monster_texture.get_height()
		body.scale = Vector2(s, s)
		body.position.y = -body_height / 2.0
	icon.texture = order_icon
	if order_icon:
		var s := 64.0 / maxf(order_icon.get_width(), order_icon.get_height())
		icon.scale = Vector2(s, s)
	price_label.text = "%d" % price
	bubble.visible = false
	_wait_left = patience
	pick.gui_input.connect(_on_pick_input)

func _process(delta: float) -> void:
	match state:
		State.WALK_IN, State.LEAVE:
			var goal := target_x if state == State.WALK_IN else exit_x
			var dir := signf(goal - position.x)
			position.x = move_toward(position.x, goal, walk_speed * delta)
			if dir != 0.0:
				body.flip_h = dir > 0.0  # monster art faces left
			_walk_anim(delta, absf(goal - position.x) > 1.0)
			if absf(goal - position.x) <= 1.0:
				if state == State.WALK_IN:
					state = State.WAIT
					_show_bubble()
				else:
					left_cafe.emit(self)
					queue_free()
		State.WAIT:
			_walk_anim(delta, false)
			_wait_left -= delta
			# The bubble turns red as patience runs out
			var t := clampf(_wait_left / patience, 0.0, 1.0)
			bubble.modulate = Color(1, 0.55 + 0.45 * t, 0.55 + 0.45 * t)
			if _wait_left <= 0.0:
				_give_up()

## Moves the customer to a new spot in the queue (when someone in front leaves).
func move_to(x: float) -> void:
	target_x = x
	if state == State.WAIT and absf(x - position.x) > 1.0:
		state = State.WALK_IN

func _walk_anim(delta: float, walking: bool) -> void:
	if _busy:
		return
	if walking:
		_step += delta * steps_per_second * TAU
		body.position.y = -body_height / 2.0 - absf(sin(_step)) * bob_height
		body.rotation = deg_to_rad(sin(_step) * rock_degrees)
	else:
		# Idle: breathe a little
		_step += delta * 2.0
		body.position.y = -body_height / 2.0
		body.rotation = 0.0
		var b := 1.0 + sin(_step) * 0.025
		body.scale.y = absf(body.scale.x) * b

func _show_bubble() -> void:
	bubble.visible = true
	bubble.scale = Vector2(0.2, 0.2)
	create_tween().tween_property(bubble, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_pick_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if pressed:
		try_serve()

## Sells the customer its cocktail if the player has one. Returns true if it was sold.
func try_serve() -> bool:
	if state != State.WAIT or _done:
		return false
	if not GlobalInventory.remove_cocktail(order):
		_shake_bubble()
		return false
	_done = true
	GlobalInventory.add_coins(price)
	Sfx.play("coins")
	served.emit(self, price)
	_float_text("+%d" % price)
	bubble.visible = false
	_hop_then_leave()
	return true

func _give_up() -> void:
	_done = true
	bubble.visible = false
	_float_text(":(")
	_leave()

func _leave() -> void:
	state = State.LEAVE
	leaving.emit(self)
	pick.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _hop_then_leave() -> void:
	_busy = true
	state = State.WAIT  # stand still for the hop
	_wait_left = INF
	var tween := create_tween()
	tween.tween_property(body, "position:y", -body_height / 2.0 - 60.0, 0.18).set_ease(Tween.EASE_OUT)
	tween.tween_property(body, "position:y", -body_height / 2.0, 0.18).set_ease(Tween.EASE_IN)
	await tween.finished
	_busy = false
	_leave()

func _shake_bubble() -> void:
	Sfx.play("miss", 0.1)
	var tween := create_tween()
	for x in [12.0, -12.0, 8.0, -8.0, 0.0]:
		tween.tween_property(bubble, "position:x", x, 0.05)
	_float_text("Make one in the converter", 26)

func _float_text(text: String, size: int = 44) -> void:
	var label := Label.new()
	label.text = text
	UiStyle.style_label(label, size)
	label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	label.position = Vector2(-200, -body_height - 150)
	label.size = Vector2(400, 60)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 70, 1.0)
	tween.tween_property(label, "modulate:a", 0.0, 1.0).set_delay(0.4)
	tween.chain().tween_callback(label.queue_free)
