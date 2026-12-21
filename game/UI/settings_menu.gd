# settings_menu.gd
# Autoload "Settings": the gear button (from the early concept art) and the settings panel.
# - Music and sound effect volume, saved in user://settings.cfg
# - "Reset progress", which clears the local save after a confirmation
# The gear shows on the café, search and converter screens; the hunt has its own pause menu.
extends CanvasLayer

const SETTINGS_PATH := "user://settings.cfg"
var settings_path: String = SETTINGS_PATH  # tests point this elsewhere
const GEAR_TEXTURE := preload("res://UI/art/gear.png")
const SHOW_ON := [
	"res://selling-spot/selling-spot.tscn",
	"res://SearchGame/search_game.tscn",
	"res://Convertor/Convert.tscn",
	"res://selling-spot/shop/shop.tscn",
]

var music_volume: float = 0.8
var sfx_volume: float = 0.8

var _gear: TextureButton
var _panel_root: Control
var _confirm_box: VBoxContainer
var _main_box: VBoxContainer
var _last_scene: Node = null

func _enter_tree() -> void:
	# Buses are made here, before MusicManager and Sfx start, so their players can use them.
	_ensure_bus("Music")
	_ensure_bus("SFX")
	_load()
	_apply_volumes()

func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_gear()
	_build_panel()
	_update_visibility()
	_connect_notices.call_deferred()  # GlobalInventory and WalletManager load after this autoload

# Problems the player should hear about get the glitch-screen notice.
func _connect_notices() -> void:
	GlobalInventory.mint_failed.connect(func(cocktail_name, _reason):
		ErrorNotice.show_notice(get_tree(), "Connection glitch",
			"%s could not be sent to your wallet right now. It is safe in your bag; try again later." % cocktail_name))
	WalletManager.authentication_failed.connect(func(error):
		ErrorNotice.show_notice(get_tree(), "Login glitch", "Could not log in with your wallet: %s" % error))
	GlobalInventory.cloud_restored.connect(func():
		if get_tree().current_scene:
			get_tree().reload_current_scene())

func _process(_delta: float) -> void:
	_check_orientation()
	var scene := get_tree().current_scene
	if scene != _last_scene:
		_last_scene = scene
		_update_visibility()

# --- phones held upright -------------------------------------------------
# The game is landscape only. On a portrait screen, cover it with a "turn sideways" note.
var _rotate_layer: CanvasLayer = null

func _check_orientation() -> void:
	var size := DisplayServer.window_get_size()
	var portrait := size.y > size.x * 1.1
	if portrait and _rotate_layer == null:
		_rotate_layer = CanvasLayer.new()
		_rotate_layer.layer = 120
		var bg := ColorRect.new()
		bg.color = UiStyle.PANEL_BG
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_STOP
		_rotate_layer.add_child(bg)
		var label := Label.new()
		label.text = "Turn your phone sideways\nto play Monster Cocktails"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_preset(Control.PRESET_FULL_RECT)
		UiStyle.style_label(label, 90)
		_rotate_layer.add_child(label)
		add_child(_rotate_layer)
		get_tree().paused = true
	elif not portrait and _rotate_layer != null:
		_rotate_layer.queue_free()
		_rotate_layer = null
		if not is_open():
			get_tree().paused = false

# --- audio ---------------------------------------------------------------

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")

func _apply_volumes() -> void:
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)

func _set_bus_volume(bus_name: String, value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	AudioServer.set_bus_mute(index, value <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(max(value, 0.001)))

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		music_volume = clampf(cfg.get_value("audio", "music", music_volume), 0.0, 1.0)
		sfx_volume = clampf(cfg.get_value("audio", "sfx", sfx_volume), 0.0, 1.0)

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.save(settings_path)

# --- UI ------------------------------------------------------------------

func _update_visibility() -> void:
	var scene := get_tree().current_scene
	var path: String = scene.scene_file_path if scene else ""
	if _gear:
		_gear.visible = path in SHOW_ON
	if _panel_root and _panel_root.visible and not (path in SHOW_ON):
		close()

func _build_gear() -> void:
	_gear = TextureButton.new()
	_gear.texture_normal = GEAR_TEXTURE
	_gear.ignore_texture_size = true
	_gear.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_gear.size = Vector2(96, 96)
	# Left of the coin counter (which starts at viewport width - 400).
	_gear.position = Vector2(1920 - 400 - 116, 22)
	_gear.pivot_offset = _gear.size / 2
	_gear.tooltip_text = "Settings"
	_gear.focus_mode = Control.FOCUS_NONE
	_gear.pressed.connect(open)
	_gear.mouse_entered.connect(func(): create_tween().tween_property(_gear, "rotation", _gear.rotation + PI / 4, 0.25))
	add_child(_gear)

func _build_panel() -> void:
	_panel_root = Control.new()
	_panel_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_root.visible = false
	add_child(_panel_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box())
	center.add_child(panel)

	var stack := VBoxContainer.new()
	panel.add_child(stack)

	# Main page
	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 24)
	stack.add_child(_main_box)

	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 20)
	_main_box.add_child(header)
	var icon := TextureRect.new()
	icon.texture = GEAR_TEXTURE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(72, 72)
	header.add_child(icon)
	var title := Label.new()
	title.text = "Settings"
	UiStyle.style_label(title, 52)
	header.add_child(title)

	_main_box.add_child(_slider_row("Music", music_volume, func(v):
		music_volume = v
		_apply_volumes()
		_save()))
	_main_box.add_child(_slider_row("Sounds", sfx_volume, func(v):
		sfx_volume = v
		_apply_volumes()
		_save()
		Sfx.play("click")))

	var replay := Button.new()
	replay.text = "Replay tutorial"
	replay.custom_minimum_size = Vector2(0, 80)
	UiStyle.style_button(replay, false, 32)
	replay.pressed.connect(func():
		GlobalInventory.seen_hints = {}
		GlobalInventory.save_to_file()
		replay.text = "Tutorial will show again")
	_main_box.add_child(replay)

	var reset := Button.new()
	reset.text = "Reset progress"
	reset.custom_minimum_size = Vector2(0, 80)
	UiStyle.style_button(reset, false, 32)
	reset.pressed.connect(func():
		_main_box.visible = false
		_confirm_box.visible = true)
	_main_box.add_child(reset)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(0, 80)
	UiStyle.style_button(close_btn, true, 32)
	close_btn.pressed.connect(close)
	_main_box.add_child(close_btn)

	# Confirmation page
	_confirm_box = VBoxContainer.new()
	_confirm_box.add_theme_constant_override("separation", 24)
	_confirm_box.visible = false
	stack.add_child(_confirm_box)

	var warn := Label.new()
	warn.text = "Reset all progress?\nMonsters, cocktails, coins and seen tutorials will be deleted, here and in your cloud save. Tokens already in your wallet are not affected."
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.custom_minimum_size = Vector2(680, 0)
	UiStyle.style_label(warn, 32)
	_confirm_box.add_child(warn)

	# Cancel sits where "Reset progress" was, so a double click cannot confirm the reset
	var no := Button.new()
	no.text = "Cancel"
	no.custom_minimum_size = Vector2(0, 80)
	UiStyle.style_button(no, false, 32)
	no.pressed.connect(func():
		_confirm_box.visible = false
		_main_box.visible = true)
	_confirm_box.add_child(no)

	var yes := Button.new()
	yes.text = "Yes, reset"
	yes.custom_minimum_size = Vector2(0, 80)
	UiStyle.style_button(yes, true, 32)
	yes.pressed.connect(_reset_progress)
	_confirm_box.add_child(yes)

func _slider_row(label_text: String, value: float, on_change: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(180, 0)
	UiStyle.style_label(label, 36)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(0, 48)
	slider.focus_mode = Control.FOCUS_NONE
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.1, 0.05, 0.15)
	track.set_corner_radius_all(10)
	track.set_border_width_all(3)
	track.border_color = UiStyle.OUTLINE_COLOR
	track.content_margin_top = 8
	track.content_margin_bottom = 8
	slider.add_theme_stylebox_override("slider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiStyle.PRIMARY
	fill.set_corner_radius_all(10)
	fill.set_border_width_all(3)
	fill.border_color = UiStyle.OUTLINE_COLOR
	fill.content_margin_top = 8
	fill.content_margin_bottom = 8
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.value_changed.connect(on_change)
	row.add_child(slider)
	return row

func open() -> void:
	_main_box.visible = true
	_confirm_box.visible = false
	_panel_root.visible = true
	get_tree().paused = true

func close() -> void:
	_panel_root.visible = false
	get_tree().paused = false

func is_open() -> bool:
	return _panel_root != null and _panel_root.visible

func _reset_progress() -> void:
	GlobalInventory.clear_inventory()
	GlobalInventory.save_to_file()
	close()
	get_tree().reload_current_scene()
