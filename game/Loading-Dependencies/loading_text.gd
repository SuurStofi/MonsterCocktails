# LoadingDots.gd
extends Label

@export var base_text: String = "Loading"   # Text before the dots
@export var interval: float = 0.35          # Seconds between steps
@export_range(1, 10) var max_dots: int = 3  # How many dots before looping

var _accum := 0.0
var _dots := 0

func _ready() -> void:
	text = base_text

func _process(delta: float) -> void:
	_accum += delta
	if _accum >= interval:
		_accum = 0.0
		_dots = (_dots + 1) % (max_dots + 1)  # 0..max_dots
		if _dots == 0:
			text = base_text
		else:
			text = base_text + " " + ".".repeat(_dots)
