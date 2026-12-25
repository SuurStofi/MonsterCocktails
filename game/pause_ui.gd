extends Control

@export_file("*.tscn") var main_menu_scene: String = ""      # set your main menu scene
@export var stop_button_path: NodePath                        # drag MainUI/UIRoot/Stop_Button here

@onready var panel: Control           = $Panel
@onready var continue_btn: BaseButton = $Panel/Continue_Button
@onready var reset_btn: BaseButton    = $Panel/Reset_Button
@onready var mainmenu_btn: BaseButton = $Panel/MainMenu_Button
@onready var stop_btn: BaseButton     = get_node_or_null(stop_button_path)

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS  # Always process to detect inputs when unpaused
	
	# Block gameplay clicks behind the pause menu
	mouse_filter = Control.MOUSE_FILTER_STOP
	if panel:
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
	
	# Buttons: connect and prevent keyboard (Space/Enter) auto-activation
	if continue_btn:
		continue_btn.pressed.connect(_on_continue)
		continue_btn.focus_mode = Control.FOCUS_NONE
	
	if reset_btn:
		reset_btn.pressed.connect(_on_reset)
		reset_btn.focus_mode = Control.FOCUS_NONE
	
	if mainmenu_btn:
		mainmenu_btn.pressed.connect(_on_main_menu)
		mainmenu_btn.focus_mode = Control.FOCUS_NONE
	
	# Stop button opens the menu
	if stop_btn:
		if stop_btn is Control:
			stop_btn.focus_mode = Control.FOCUS_NONE
		stop_btn.pressed.connect(_on_stop_button)
	
	# Listen for unhandled input (e.g., for "pause" action)
	set_process_unhandled_input(true)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if visible:
			close()
		elif not get_tree().paused:  # already paused: a hint is open, leave it alone
			open()
		get_viewport().set_input_as_handled()  # Mark as handled to prevent bubbling

func _on_stop_button() -> void:
	open()

func open() -> void:
	# Release movement inputs so player doesn't keep moving after pausing
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_jump")
	
	visible = true
	get_tree().paused = true
	
	# Optional: Grab focus on continue button for keyboard/gamepad navigation
	if continue_btn:
		continue_btn.grab_focus()

func close() -> void:
	visible = false
	get_tree().paused = false

func _on_continue() -> void:
	close()

func _on_reset() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_main_menu() -> void:
	get_tree().paused = false
	if main_menu_scene != "":
		get_tree().change_scene_to_file(main_menu_scene)
