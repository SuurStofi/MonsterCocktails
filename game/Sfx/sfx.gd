# sfx.gd
# Autoload "Sfx": plays short sound effects. Sfx.play("catch")
# The sounds in Sfx/sounds/ are synthesized placeholders (tools/make_sfx.py); replace the
# WAV files with designed sounds of the same name to upgrade them.
extends Node

const SOUNDS := {
	"hook_fire": preload("res://Sfx/sounds/hook_fire.wav"),
	"catch": preload("res://Sfx/sounds/catch.wav"),
	"box_drop": preload("res://Sfx/sounds/box_drop.wav"),
	"dodge": preload("res://Sfx/sounds/dodge.wav"),
	"miss": preload("res://Sfx/sounds/miss.wav"),
	"converter_done": preload("res://Sfx/sounds/converter_done.wav"),
	"coins": preload("res://Sfx/sounds/coins.wav"),
	"win": preload("res://Sfx/sounds/win.wav"),
	"lose": preload("res://Sfx/sounds/lose.wav"),
	"click": preload("res://Sfx/sounds/click.wav"),
}
const VOICES := 8

## Volume for all effects, in dB
@export var volume_db: float = -4.0
var enabled: bool = true

var _players: Array[AudioStreamPlayer] = []
var _next := 0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS  # also plays while the game is paused
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"  # bus made by the Settings autoload; falls back to Master
		add_child(player)
		_players.append(player)

## Plays a sound by name. pitch_jitter adds a small random pitch change so repeats sound less flat.
func play(sound_name: String, pitch_jitter: float = 0.05) -> void:
	if not enabled or not SOUNDS.has(sound_name):
		return
	var player := _players[_next]
	_next = (_next + 1) % VOICES
	player.stream = SOUNDS[sound_name]
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.play()
