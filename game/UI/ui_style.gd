# ui_style.gd
# Shared look for buttons and panels made in code, so they match the game's art
# (rounded, bold outline, warm colours) instead of the default Godot theme.
class_name UiStyle
extends RefCounted

const FONT_COLOR := Color(1, 1, 1)
const OUTLINE_COLOR := Color(0.12, 0.05, 0.18)
const PRIMARY := Color(0.98, 0.55, 0.18)       # orange
const PRIMARY_HOVER := Color(1.0, 0.66, 0.30)
const SECONDARY := Color(0.52, 0.30, 0.78)     # purple
const SECONDARY_HOVER := Color(0.62, 0.40, 0.88)
const PANEL_BG := Color(0.16, 0.08, 0.24, 0.94)

static func _box(color: Color, border: Color, radius: int = 22, border_width: int = 5) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 24
	box.content_margin_right = 24
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 4)
	return box

## Styles a Button. primary = orange, otherwise purple.
static func style_button(button: Button, primary: bool = true, font_size: int = 32) -> void:
	var base := PRIMARY if primary else SECONDARY
	var hover := PRIMARY_HOVER if primary else SECONDARY_HOVER
	button.add_theme_stylebox_override("normal", _box(base, OUTLINE_COLOR))
	button.add_theme_stylebox_override("hover", _box(hover, OUTLINE_COLOR))
	button.add_theme_stylebox_override("pressed", _box(base.darkened(0.2), OUTLINE_COLOR))
	button.add_theme_stylebox_override("disabled", _box(base.darkened(0.5), OUTLINE_COLOR.lightened(0.2)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, FONT_COLOR)
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.5))
	button.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	button.add_theme_constant_override("outline_size", 8)
	button.focus_mode = Control.FOCUS_NONE
	if not button.pressed.is_connected(_click):
		button.pressed.connect(_click)

static func _click() -> void:
	var sfx = Engine.get_main_loop().root.get_node_or_null("Sfx")
	if sfx:
		sfx.play("click")

## Styles a Label with the game's outlined text.
static func style_label(label: Label, font_size: int = 32) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", FONT_COLOR)
	label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", 10)

## A rounded panel background.
static func panel_box() -> StyleBoxFlat:
	var box := _box(PANEL_BG, Color(0.98, 0.55, 0.18), 28, 6)
	box.set_content_margin_all(36)
	return box
