extends Node

var loading_screen = preload("res://Loading-Dependencies/loading.tscn")

var next_scene : String = "res://Menu-Dependencies/menu.tscn"
# Zone picked by the drone on the search screen (see Game/hunt_rules.gd)
var hunt_zone: String = "canyon"
