extends Control

func _on_pressed() -> void:
	
	Globals.next_scene = "res://selling-spot/selling-spot.tscn"
	SceneTransition.change_scene_to_packed(Globals.loading_screen, 0.2)  # 0.3 секунды
