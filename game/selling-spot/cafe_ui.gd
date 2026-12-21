# cafe_ui.gd
# Café extras: a customer order board and the coin shop.
# - The robot from the unused art is the customer. It asks for a cocktail and pays more than
#   the normal sell price. Serving takes one from the bag; then the next customer comes.
# - The shop (coin-stack art) sells hook and converter upgrades (GlobalInventory.UPGRADES).
extends CanvasLayer

const CUSTOMER_TEXTURE := preload("res://UI/art/robot_customer.png")
const SHOP_TEXTURE := preload("res://dependencies/world/monetki/monetke.png")
const COCKTAIL_TEXTURES := {
	"Basic Juice": preload("res://dependencies/Blue-Cocktail.png"),
	"Double Mix": preload("res://dependencies/Orange-Cocktail.png"),
	"Triple Blast": preload("res://dependencies/Purple-Cocktail.png"),
}
const ORDER_BONUS := 1.6  # customers pay 60% more than the converter's "Sell for coins"
# Cheaper cocktails are asked for more often
const ORDER_WEIGHTS := {"Basic Juice": 5, "Double Mix": 3, "Triple Blast": 2}

# The current order survives scene changes but not a restart (it is not saved).
static var current_order: String = ""

var _order_icon: TextureRect
var _order_text: Label
var _order_have: Label
var _serve_button: Button
var _shop_root: Control
var _shop_rows: VBoxContainer
var _shop_coins: Label

func _ready() -> void:
	layer = 20
	if current_order == "":
		current_order = _pick_order()
	_build_order_board()
	_build_shop_button()
	_build_shop()
	GlobalInventory.cocktail_added.connect(_refresh_order.unbind(2))
	GlobalInventory.cocktail_removed.connect(_refresh_order.unbind(2))
	GlobalInventory.coins_changed.connect(_refresh_shop.unbind(1))
	_refresh_order()

static func _pick_order() -> String:
	var total := 0
	for w in ORDER_WEIGHTS.values():
		total += w
	var roll := randi() % total
	for name in ORDER_WEIGHTS:
		roll -= ORDER_WEIGHTS[name]
		if roll < 0:
			return name
	return "Basic Juice"

static func order_price(cocktail_name: String) -> int:
	return int(round(GlobalInventory.cocktail_prices.get(cocktail_name, 10) * ORDER_BONUS))

# --- Order board ---------------------------------------------------------

func _build_order_board() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box())
	panel.position = Vector2(1430, 250)
	panel.custom_minimum_size = Vector2(440, 0)
	add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Customer order"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_label(title, 34)
	box.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var customer := TextureRect.new()
	customer.texture = CUSTOMER_TEXTURE
	customer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	customer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	customer.custom_minimum_size = Vector2(170, 130)
	row.add_child(customer)
	_order_icon = TextureRect.new()
	_order_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_order_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_order_icon.custom_minimum_size = Vector2(110, 130)
	row.add_child(_order_icon)

	_order_text = Label.new()
	_order_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_label(_order_text, 28)
	box.add_child(_order_text)

	_order_have = Label.new()
	_order_have.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_label(_order_have, 22)
	box.add_child(_order_have)

	_serve_button = Button.new()
	_serve_button.custom_minimum_size = Vector2(0, 72)
	UiStyle.style_button(_serve_button, true, 30)
	_serve_button.pressed.connect(_serve)
	box.add_child(_serve_button)

func _refresh_order() -> void:
	var have: int = GlobalInventory.cocktails.get(current_order, 0)
	_order_icon.texture = COCKTAIL_TEXTURES.get(current_order)
	_order_text.text = "Wants: %s\nPays %d coins" % [current_order, order_price(current_order)]
	_order_have.text = "In your bag: %d" % have if have > 0 else "Make one in the converter"
	_serve_button.text = "Serve"
	_serve_button.disabled = have <= 0

func _serve() -> void:
	if not GlobalInventory.remove_cocktail(current_order):
		return
	GlobalInventory.add_coins(order_price(current_order))
	current_order = _pick_order()
	_refresh_order()

# --- Shop ----------------------------------------------------------------

func _build_shop_button() -> void:
	var button := TextureButton.new()
	button.texture_normal = SHOP_TEXTURE
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.position = Vector2(40, 250)
	button.size = Vector2(170, 130)
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = "Shop"
	button.pressed.connect(_open_shop)
	add_child(button)
	var label := Label.new()
	label.text = "Shop"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(40, 380)
	label.size = Vector2(170, 50)
	UiStyle.style_label(label, 34)
	add_child(label)

func _build_shop() -> void:
	_shop_root = Control.new()
	_shop_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop_root.visible = false
	add_child(_shop_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_shop_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop_root.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box())
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Shop"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_label(title, 52)
	box.add_child(title)

	_shop_coins = Label.new()
	_shop_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_label(_shop_coins, 30)
	_shop_coins.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	box.add_child(_shop_coins)

	_shop_rows = VBoxContainer.new()
	_shop_rows.add_theme_constant_override("separation", 16)
	box.add_child(_shop_rows)

	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(0, 76)
	UiStyle.style_button(close, false, 32)
	close.pressed.connect(func(): _shop_root.visible = false)
	box.add_child(close)

func _open_shop() -> void:
	_refresh_shop()
	_shop_root.visible = true

func _refresh_shop() -> void:
	if _shop_rows == null:
		return
	_shop_coins.text = "You have %d coins" % GlobalInventory.coins
	for child in _shop_rows.get_children():
		child.queue_free()
	for key in GlobalInventory.UPGRADE_KEYS:
		var info: Dictionary = GlobalInventory.UPGRADES[key]
		var level := GlobalInventory.upgrade_level(key)
		var price := GlobalInventory.upgrade_price(key)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		var text := Label.new()
		text.text = "%s  (level %d / %d)\n%s" % [info.name, level, GlobalInventory.MAX_UPGRADE_LEVEL, info.about]
		text.custom_minimum_size = Vector2(620, 0)
		UiStyle.style_label(text, 26)
		row.add_child(text)
		var buy := Button.new()
		buy.custom_minimum_size = Vector2(240, 76)
		UiStyle.style_button(buy, true, 28)
		if price < 0:
			buy.text = "Max"
			buy.disabled = true
		else:
			buy.text = "Buy %d" % price
			buy.disabled = GlobalInventory.coins < price
		buy.pressed.connect(func():
			if GlobalInventory.buy_upgrade(key):
				_refresh_shop())
		row.add_child(buy)
		_shop_rows.add_child(row)
