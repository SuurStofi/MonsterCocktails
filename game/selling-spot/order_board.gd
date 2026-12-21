# order_board.gd
# Customer order board in the café. Layout and art are in order_board.tscn.
# The customer asks for a cocktail and pays order_bonus x the normal "Sell for coins" price.
extends PanelContainer

## Customers pay this much times the converter's normal price.
@export var order_bonus: float = 1.6
## How often each cocktail is asked for (higher = more often).
@export var order_weights: Dictionary = {"Basic Juice": 5, "Double Mix": 3, "Triple Blast": 2}
## Picture shown for each cocktail.
@export var cocktail_textures: Dictionary = {}

# The current order survives scene changes but not a restart (it is not saved).
static var current_order: String = ""

@onready var _icon: TextureRect = %CocktailIcon
@onready var _wants: Label = %Wants
@onready var _have: Label = %Have
@onready var _serve: Button = %Serve

func _ready() -> void:
	if current_order == "" or not order_weights.has(current_order):
		current_order = pick_order()
	_serve.pressed.connect(_on_serve)
	GlobalInventory.cocktail_added.connect(refresh.unbind(2))
	GlobalInventory.cocktail_removed.connect(refresh.unbind(2))
	refresh()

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
	return int(round(GlobalInventory.cocktail_prices.get(cocktail_name, 10) * order_bonus))

func refresh() -> void:
	var have: int = GlobalInventory.cocktails.get(current_order, 0)
	_icon.texture = cocktail_textures.get(current_order)
	_wants.text = "Wants: %s\nPays %d coins" % [current_order, order_price(current_order)]
	_have.text = "In your bag: %d" % have if have > 0 else "Make one in the converter"
	_serve.disabled = have <= 0

func _on_serve() -> void:
	if not GlobalInventory.remove_cocktail(current_order):
		return
	GlobalInventory.add_coins(order_price(current_order))
	current_order = pick_order()
	refresh()
