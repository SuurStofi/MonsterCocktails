extends Node

# --- Music Player ---
var player: AudioStreamPlayer = null

# --- Music Files ---
@export var main_theme: AudioStream = preload("res://MusicManager/Music/Game_1_OST.mp3")
@export var exploration_theme: AudioStream = preload("res://MusicManager/Music/Menu_OST.mp3")

# --- Volumes ---
@export var main_theme_volume_db: float = 0.0  ## The tracks are mastered quiet; players turn music down in Settings
@export var exploration_volume_db: float = 0.0

# --- Music Length Settings (in seconds, 0 = play full track) ---
@export_group("Track Length Settings")
@export var main_theme_start_time: float = 0.0  ## Start position in seconds
@export var main_theme_length: float = 0.0  ## Length to play (0 = full track)
@export var main_theme_loop: bool = true  ## Loop this track

@export var exploration_theme_start_time: float = 0.0  ## Start position in seconds
@export var exploration_theme_length: float = 83.1  ## Length to play (0 = full track)
@export var exploration_theme_loop: bool = true  ## Loop this track

# --- Scene paths ---
@export_group("Scene Settings")
@export var main_theme_scenes: Array[String] = [
	"res://Menu-Dependencies/menu.tscn",
	"res://Game/Gameplay.tscn"
]

@export var exploration_scenes: Array[String] = [
	"res://SearchGame/search_game.tscn",
	"res://SearchGame/drones.tscn",
	"res://selling-spot/selling-spot.tscn",
	"res://Convertor/Convert.tscn",
	"res://selling-spot/shop/shop.tscn"
]

# --- Debug Settings ---
@export_group("Debug")
@export var enable_debug_logs: bool = false  ## Enable debug print statements

# Track the current scene and music settings
var current_scene_path: String = ""
var current_music_length: float = 0.0
var current_start_time: float = 0.0
var current_should_loop: bool = true
var music_timer: Timer = null

func _ready():
	if enable_debug_logs:
		print("=== MusicManager _ready() called ===")
	
	# Create the AudioStreamPlayer if it doesn't exist
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep playing while the game is paused
	player = AudioStreamPlayer.new()
	add_child(player)
	player.name = "Player"
	player.autoplay = false
	player.bus = "Music"  # bus made by the Settings autoload; falls back to Master
	
	if enable_debug_logs:
		print("AudioStreamPlayer created")
	
	# Create a timer for custom length control
	music_timer = Timer.new()
	add_child(music_timer)
	music_timer.name = "MusicTimer"
	music_timer.one_shot = true
	music_timer.timeout.connect(_on_music_length_timeout)
	
	# Connect to AudioStreamPlayer finished signal for looping
	player.finished.connect(_on_music_finished)
	
	# Connect to scene tree changes
	get_tree().root.child_entered_tree.connect(_on_scene_loaded)
	
	if enable_debug_logs:
		print("Exploration scenes list: ", exploration_scenes)
		print("Main theme scenes list: ", main_theme_scenes)
	
	# Check current scene on startup
	call_deferred("_check_initial_scene")

func _check_initial_scene():
	if enable_debug_logs:
		print("=== Checking initial scene ===")
	
	var root = get_tree().root
	if root.get_child_count() > 0:
		var current_scene = root.get_child(root.get_child_count() - 1)
		if enable_debug_logs:
			print("Initial scene path: ", current_scene.scene_file_path)
		
		if current_scene.scene_file_path != "":
			_play_music_for_scene(current_scene.scene_file_path)

func _on_scene_loaded(node: Node):
	if enable_debug_logs:
		print("=== Scene loaded signal ===")
		print("Node: ", node.name)
		print("Parent: ", node.get_parent())
	
	# Check if this is a new scene being loaded
	if node.get_parent() == get_tree().root:
		if enable_debug_logs:
			print("Node is a root child, waiting for scene to load...")
		
		# Small delay to ensure scene is fully loaded
		await get_tree().create_timer(0.1).timeout
		# The node may already be gone (for example a popup freed within 0.1 s)
		if not is_instance_valid(node):
			return
		
		if enable_debug_logs:
			print("Scene file path: ", node.scene_file_path)
			print("Current scene path: ", current_scene_path)
		
		if node.scene_file_path != "" and node.scene_file_path != current_scene_path:
			_play_music_for_scene(node.scene_file_path)

func _play_music_for_scene(scene_path: String):
	if enable_debug_logs:
		print("\n=== _play_music_for_scene called ===")
		print("Scene path: ", scene_path)
		print("Current scene path: ", current_scene_path)
		print("Player playing: ", player.playing)
	
	# Don't restart if already playing the right music
	if scene_path == current_scene_path and player.playing:
		if enable_debug_logs:
			print("Already playing correct music, skipping")
		return
	
	current_scene_path = scene_path
	
	var new_stream: AudioStream = null
	var new_volume: float = 0.0
	var start_time: float = 0.0
	var length: float = 0.0
	var should_loop: bool = true
	
	# Check which music to play
	if scene_path in main_theme_scenes:
		if enable_debug_logs:
			print("✓ Scene matched MAIN THEME")
		new_stream = main_theme
		new_volume = main_theme_volume_db
		start_time = main_theme_start_time
		length = main_theme_length
		should_loop = main_theme_loop
	elif scene_path in exploration_scenes:
		if enable_debug_logs:
			print("✓ Scene matched EXPLORATION THEME")
		new_stream = exploration_theme
		new_volume = exploration_volume_db
		start_time = exploration_theme_start_time
		length = exploration_theme_length
		should_loop = exploration_theme_loop
	else:
		if enable_debug_logs:
			print("✗ Scene NOT in any music list!")
			print("Checking exact match...")
			for i in range(exploration_scenes.size()):
				print("  exploration_scenes[", i, "]: '", exploration_scenes[i], "'")
				print("  Match: ", exploration_scenes[i] == scene_path)
	
	# Play or switch music. The same track already playing carries on without restarting.
	if new_stream and new_stream == player.stream and player.playing:
		player.volume_db = new_volume
	elif new_stream:
		if enable_debug_logs:
			print("Playing music - Volume: ", new_volume, " Start: ", start_time, " Length: ", length, " Loop: ", should_loop)
		_play_music_with_settings(new_stream, new_volume, start_time, length, should_loop)
	elif not player.playing:
		# Scenes in neither list (the loading screen, popups) keep the current track.
		# Nothing is playing yet, so start the main theme rather than stay silent.
		_play_music_with_settings(main_theme, main_theme_volume_db, main_theme_start_time, main_theme_length, main_theme_loop)

func _play_music_with_settings(stream: AudioStream, volume_db: float, start_time: float, length: float, should_loop: bool):
	"""Play music with custom start time and length"""
	if enable_debug_logs:
		print("=== _play_music_with_settings ===")
		print("Stream: ", stream)
		print("Volume: ", volume_db)
		print("Start time: ", start_time)
		print("Length: ", length)
		print("Loop: ", should_loop)
	
	# Stop any existing timer
	if music_timer.time_left > 0:
		music_timer.stop()
	
	# Store current settings
	current_start_time = start_time
	current_music_length = length
	current_should_loop = should_loop
	
	# Set up the player
	if player.stream != stream:
		player.stream = stream
		if enable_debug_logs:
			print("Stream changed")
	
	player.volume_db = volume_db
	player.play(start_time)
	
	if enable_debug_logs:
		print("Player.play() called")
		print("Player is playing: ", player.playing)
		print("Playback position: ", player.get_playback_position())
	
	# If length is specified (not 0), set up timer to stop at that length
	if length > 0:
		music_timer.start(length)
		if enable_debug_logs:
			print("Timer started for ", length, " seconds")

func _on_music_length_timeout():
	"""Called when custom music length is reached"""
	if enable_debug_logs:
		print("=== Music length timeout ===")
	
	if current_should_loop:
		if enable_debug_logs:
			print("Looping from ", current_start_time)
		# Loop the music from the start time
		player.play(current_start_time)
		if current_music_length > 0:
			music_timer.start(current_music_length)
	else:
		if enable_debug_logs:
			print("Stopping (no loop)")
		# Stop the music
		player.stop()

func _on_music_finished():
	"""Called when the AudioStreamPlayer finishes naturally (no custom length)"""
	if enable_debug_logs:
		print("=== Music finished naturally ===")
	
	# Only handle this if we're not using custom length
	if current_music_length == 0 and current_should_loop:
		if enable_debug_logs:
			print("Looping from ", current_start_time)
		player.play(current_start_time)

# Optional: Functions to control music from other scripts
func play_music(music: AudioStream, volume_db: float = 0.0, start_time: float = 0.0, length: float = 0.0, should_loop: bool = true):
	"""Manually play a specific music track with custom settings"""
	current_scene_path = ""  # Reset tracking
	_play_music_with_settings(music, volume_db, start_time, length, should_loop)

func stop_music():
	"""Stop the current music"""
	if enable_debug_logs:
		print("=== stop_music() called ===")
	
	if music_timer.time_left > 0:
		music_timer.stop()
	player.stop()

func set_volume(volume_db: float):
	"""Change the volume of current music"""
	player.volume_db = volume_db

func fade_out(duration: float = 1.0):
	"""Fade out the current music"""
	var tween = create_tween()
	tween.tween_property(player, "volume_db", -80.0, duration)
	tween.tween_callback(stop_music)

func fade_in(duration: float = 1.0, target_volume: float = 0.0):
	"""Fade in the current music"""
	player.volume_db = -80.0
	if not player.playing:
		player.play(current_start_time)
		if current_music_length > 0:
			music_timer.start(current_music_length)
	var tween = create_tween()
	tween.tween_property(player, "volume_db", target_volume, duration)

func get_playback_position() -> float:
	"""Get current playback position in seconds"""
	return player.get_playback_position()

func seek_to(position: float):
	"""Seek to a specific position in the current track"""
	player.seek(position)
