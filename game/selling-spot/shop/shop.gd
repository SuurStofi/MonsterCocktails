# shop.gd
# The shop scene (opened from the café). Layout, art and text are in shop.tscn;
# each upgrade row is a shop_item.tscn instance.
extends Control

## Scene the Back button returns to.
@export_file("*.tscn") var return_scene: String = "res://selling-spot/selling-spot.tscn"

@onready var _coins: Label = %Coins

func _ready() -> void:
	%Back.pressed.connect(_on_back)
	GlobalInventory.coins_changed.connect(_update_coins.unbind(1))
	_update_coins()

func _update_coins() -> void:
	_coins.text = "You have %d coins" % GlobalInventory.coins

func _on_back() -> void:
	Sfx.play("click")
	SceneTransition.change_scene(return_scene, 0.3)
