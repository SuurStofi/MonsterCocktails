extends Sprite2D

# Rotation speed in degrees per second
@export var rotation_speed: float = 360.0

func _process(delta: float) -> void:
	# Rotate the sprite by rotation_speed * delta degrees
	rotation_degrees += rotation_speed * delta
