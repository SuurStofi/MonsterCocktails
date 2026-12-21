extends Area2D

@export var zombie_count := 5
var active := false

func _ready():
	add_to_group("zones")  # важно! теперь дрон "увидит" зону
	set_active(false)

func set_active(state: bool):
	active = state
