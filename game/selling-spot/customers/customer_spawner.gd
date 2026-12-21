# customer_spawner.gd
# Sends monster customers to the SOL café. Put it in the café scene with three Marker2D
# children: Entry (where customers appear, off screen), Counter (the spot in front of the
# booth) and Exit (where they walk off). Move the markers in the editor to change the path.
# The queue grows from Counter towards Entry, queue_gap pixels apart.
class_name CustomerSpawner
extends Node2D

@export var customer_scene: PackedScene = preload("res://selling-spot/customers/customer.tscn")
## Monster pictures customers are drawn from (one picked at random each time).
@export var monster_textures: Array[Texture2D] = []
## Picture shown in the bubble for each cocktail.
@export var cocktail_textures: Dictionary = {}
## How often each cocktail is asked for (higher = more often).
@export var order_weights: Dictionary = {"Basic Juice": 5, "Double Mix": 3, "Triple Blast": 2}
## Customers pay this many times the converter's normal "Sell for coins" price.
@export var price_bonus: float = 1.6
## Seconds between customers (a random time in this range).
@export var spawn_interval: Vector2 = Vector2(5.0, 10.0)
## Seconds before the first customer arrives.
@export var first_customer_delay: float = 1.5
@export var max_customers: int = 3
## Distance between customers standing in the queue.
@export var queue_gap: float = 240.0

@onready var entry: Marker2D = $Entry
@onready var counter: Marker2D = $Counter
@onready var exit_marker: Marker2D = $Exit

var queue: Array[CafeCustomer] = []
var _timer: float = 0.0

func _ready() -> void:
	_timer = first_customer_delay

func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = randf_range(spawn_interval.x, spawn_interval.y)
		if queue.size() < max_customers:
			spawn_customer()

func spawn_customer() -> CafeCustomer:
	var c: CafeCustomer = customer_scene.instantiate()
	var order := pick_order()
	var tex: Texture2D = monster_textures.pick_random() if not monster_textures.is_empty() else null
	c.setup(tex, order, order_price(order), cocktail_textures.get(order))
	c.position = entry.position
	c.target_x = _spot_x(queue.size())
	c.exit_x = exit_marker.position.x
	c.leaving.connect(_remove_from_queue)
	c.left_cafe.connect(_remove_from_queue)
	queue.append(c)
	add_child(c)
	return c

func pick_order() -> String:
	var total := 0
	for w in order_weights.values():
		total += int(w)
	var roll := randi() % maxi(total, 1)
	for name in order_weights:
		roll -= int(order_weights[name])
		if roll < 0:
			return name
	return order_weights.keys()[0]

func order_price(cocktail_name: String) -> int:
	return int(round(GlobalInventory.cocktail_prices.get(cocktail_name, 10) * price_bonus))

func _spot_x(index: int) -> float:
	var dir := signf(entry.position.x - counter.position.x)
	return counter.position.x + dir * queue_gap * index

func _remove_from_queue(c: CafeCustomer) -> void:
	if not queue.has(c):
		return
	queue.erase(c)
	for i in queue.size():
		queue[i].move_to(_spot_x(i))
