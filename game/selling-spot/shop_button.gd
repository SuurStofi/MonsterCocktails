# shop_button.gd: opens the shop scene.
extends TextureButton

@export_file("*.tscn") var shop_scene: String = "res://selling-spot/shop/shop.tscn"

func _ready() -> void:
	pressed.connect(func():
		Sfx.play("click")
		SceneTransition.change_scene(shop_scene, 0.3))
