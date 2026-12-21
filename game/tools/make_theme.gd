# make_theme.gd: writes UI/game_theme.tres from the hand-drawn pieces in UI/art/drawn/.
# Run once: godot --headless --path . -s tools/make_theme.gd
# After that, edit UI/game_theme.tres in the Godot editor (Theme panel); it is the source of truth
# for scenes that use it. Button = orange; theme variation "SecondaryButton" = purple.
extends SceneTree

func _init() -> void:
	var theme := Theme.new()
	theme.default_font = load("res://font/ComicSansMS.ttf")
	theme.default_font_size = 32
	for state in ["normal", "hover", "pressed", "disabled"]:
		theme.set_stylebox(state, "Button", UiStyle.button_box("orange", state))
		theme.set_stylebox(state, "SecondaryButton", UiStyle.button_box("purple", state))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_type_variation("SecondaryButton", "Button")
	for type in ["Button", "Label"]:
		theme.set_color("font_color", type, UiStyle.FONT_COLOR)
		theme.set_color("font_outline_color", type, UiStyle.OUTLINE_COLOR)
		theme.set_constant("outline_size", type, 9 if type == "Button" else 10)
	for c in ["font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(c, "Button", UiStyle.FONT_COLOR)
	theme.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.6))
	theme.set_stylebox("panel", "PanelContainer", UiStyle.panel_box())
	theme.set_stylebox("panel", "Panel", UiStyle.panel_box())
	# Gold text, for prices and coin counts
	theme.set_type_variation("GoldLabel", "Label")
	theme.set_color("font_color", "GoldLabel", Color(1.0, 0.85, 0.3))
	var err := ResourceSaver.save(theme, "res://UI/game_theme.tres")
	print("saved UI/game_theme.tres: ", err)
	quit()
