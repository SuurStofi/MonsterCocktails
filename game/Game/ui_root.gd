# UIRoot.gd
extends Control

func _ready() -> void:
	# Эквивалент "Full Rect" + нулевые отступы
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 0.0
	anchor_bottom = 0.0
	offset_left = 0
	offset_top = 0
	offset_right = 0
	offset_bottom = 0

	# Enable mouse filter to pass through to buttons
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Подгон под текущий размер окна
	_update_to_viewport()
	get_viewport().connect("size_changed", Callable(self, "_update_to_viewport"))

func _update_to_viewport() -> void:
	size = get_viewport_rect().size
