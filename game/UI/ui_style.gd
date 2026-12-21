# ui_style.gd
# Shared look for buttons and panels made in code. They use the hand-drawn pieces in
# UI/art/drawn/ (wobbly ink outline, marker shading) so menus match the game's drawn art.
# To restyle: redraw those PNGs (same size, corners inside DRAWN_MARGINS), or run
# tools/draw_ui.py. Scenes use the same pieces through UI/game_theme.tres.
class_name UiStyle
extends RefCounted

const FONT_COLOR := Color(1, 1, 1)
const OUTLINE_COLOR := Color(0.13, 0.08, 0.12)
const PRIMARY := Color(0.97, 0.59, 0.20)       # orange, used for sliders and accents
const SECONDARY := Color(0.54, 0.33, 0.77)     # purple
const PANEL_BG := Color(0.18, 0.09, 0.26, 0.96)

const DRAWN_DIR := "res://UI/art/drawn/"
## 9-slice margins (left, top, right, bottom) of each drawn piece, in pixels of the PNG.
const DRAWN_MARGINS := {
	"button": Vector4(40, 40, 40, 44),
	"panel": Vector4(56, 56, 56, 56),
	"chip": Vector4(30, 30, 30, 30),
}

static var _cache := {}

## A 9-slice StyleBoxTexture from UI/art/drawn/<file>.png.
static func drawn_box(file: String, kind: String = "button") -> StyleBoxTexture:
	var key := file + kind
	if _cache.has(key):
		return _cache[key]
	var box := StyleBoxTexture.new()
	box.texture = load(DRAWN_DIR + file + ".png")
	var m: Vector4 = DRAWN_MARGINS[kind]
	box.texture_margin_left = m.x
	box.texture_margin_top = m.y
	box.texture_margin_right = m.z
	box.texture_margin_bottom = m.w
	if kind == "panel":
		box.set_content_margin_all(44)
	elif kind == "chip":
		box.content_margin_left = 22
		box.content_margin_right = 22
		box.content_margin_top = 12
		box.content_margin_bottom = 14
	else:
		box.content_margin_left = 28
		box.content_margin_right = 28
		box.content_margin_top = 10
		box.content_margin_bottom = 16
	_cache[key] = box
	return box

## Drawn button box. color: "orange" or "purple"; state: normal, hover, pressed, disabled.
static func button_box(color: String, state: String) -> StyleBoxTexture:
	match state:
		"disabled":
			return drawn_box("button_disabled")
		"normal":
			return drawn_box("button_" + color)
		_:
			return drawn_box("button_%s_%s" % [color, state])

## Styles a Button. primary = orange, otherwise purple.
static func style_button(button: Button, primary: bool = true, font_size: int = 32) -> void:
	var color := "orange" if primary else "purple"
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, button_box(color, state))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, FONT_COLOR)
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.6))
	button.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	button.add_theme_constant_override("outline_size", 9)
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

## The drawn dark panel (purple with an orange inner line).
static func panel_box() -> StyleBoxTexture:
	return drawn_box("panel", "panel")

## A small drawn box for counters and timers (coin counter, search timer).
static func small_panel_box() -> StyleBoxTexture:
	return drawn_box("chip", "chip")
