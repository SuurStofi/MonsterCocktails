extends Node

var loading_screen = preload("res://Loading-Dependencies/loading.tscn")

var next_scene : String = "res://Menu-Dependencies/menu.tscn"
# Zone picked by the drone on the search screen (see Game/hunt_rules.gd)
var hunt_zone: String = "canyon"

# --- pausing -------------------------------------------------------------
# Several things pause the game: the pause menu, hints, the settings, the "turn your phone"
# cover. Each one holds its own pause, so closing one never undoes or restores another's.
var _pause_holders := {}

func hold_pause(holder: Object) -> void:
	_pause_holders[holder.get_instance_id()] = true
	get_tree().paused = true

func release_pause(holder: Object) -> void:
	_pause_holders.erase(holder.get_instance_id())
	if is_inside_tree():  # false while the game is closing
		get_tree().paused = not _pause_holders.is_empty()

func paused_by_other(holder: Object) -> bool:
	return _pause_holders.keys().any(func(id): return id != holder.get_instance_id())
