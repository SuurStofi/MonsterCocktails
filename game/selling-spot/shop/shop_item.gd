# shop_item.gd
# One upgrade row in the shop. Set upgrade_key and icon in the Inspector; name, description
# and prices come from GlobalInventory.UPGRADES so the shop and the game always agree.
extends HBoxContainer

## One of GlobalInventory.UPGRADE_KEYS: hook_range, hook_speed, chamber_speed
@export var upgrade_key: String = "hook_range"
@export var icon: Texture2D:
	set(value):
		icon = value
		if is_node_ready():
			$Icon.texture = value

@onready var _name: Label = $Text/Name
@onready var _about: Label = $Text/About
@onready var _buy: Button = $Buy

func _ready() -> void:
	$Icon.texture = icon
	if Engine.is_editor_hint():
		return
	_buy.pressed.connect(_on_buy)
	GlobalInventory.coins_changed.connect(refresh.unbind(1))
	GlobalInventory.upgrades_changed.connect(refresh)
	refresh()

func refresh() -> void:
	var info: Dictionary = GlobalInventory.UPGRADES.get(upgrade_key, {})
	if info.is_empty():
		_name.text = "Unknown upgrade: " + upgrade_key
		_buy.disabled = true
		return
	var level := GlobalInventory.upgrade_level(upgrade_key)
	var price := GlobalInventory.upgrade_price(upgrade_key)
	_name.text = "%s  (level %d / %d)" % [info.name, level, GlobalInventory.MAX_UPGRADE_LEVEL]
	_about.text = info.about
	if price < 0:
		_buy.text = "Max"
		_buy.disabled = true
	else:
		_buy.text = "Buy %d" % price
		_buy.disabled = GlobalInventory.coins < price

func _on_buy() -> void:
	if GlobalInventory.buy_upgrade(upgrade_key):
		Sfx.play("coins")
