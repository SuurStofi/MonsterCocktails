# make_theme.gd: writes UI/game_theme.tres from the colours in UI/ui_style.gd.
# Run once: godot --headless --path . -s tools/make_theme.gd
# After that, edit UI/game_theme.tres in the Godot editor (Theme panel); it is the source of truth
# for scenes that use it. Button = orange; theme variation "SecondaryButton" = purple.
extends SceneTree

func _init() -> void:
	var theme := Theme.new()
	theme.default_font = load("res://font/ComicSansMS.ttf")
	theme.default_font_size = 32
	for state in ["normal", "hover", "pressed", "disabled"]:
		var base := UiStyle.PRIMARY if state != "hover" else UiStyle.PRIMARY_HOVER
		var alt := UiStyle.SECONDARY if state != "hover" else UiStyle.SECONDARY_HOVER
		if state == "pressed":
			base = base.darkened(0.2); alt = alt.darkened(0.2)
		if state == "disabled":
			base = base.darkened(0.5); alt = alt.darkened(0.5)
		theme.set_stylebox(state, "Button", UiStyle._box(base, UiStyle.OUTLINE_COLOR))
		theme.set_stylebox(state, "SecondaryButton", UiStyle._box(alt, UiStyle.OUTLINE_COLOR))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_type_variation("SecondaryButton", "Button")
	for type in ["Button", "Label"]:
		theme.set_color("font_color", type, UiStyle.FONT_COLOR)
		theme.set_color("font_outline_color", type, UiStyle.OUTLINE_COLOR)
		theme.set_constant("outline_size", type, 8 if type == "Button" else 10)
	for c in ["font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(c, "Button", UiStyle.FONT_COLOR)
	theme.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.5))
	theme.set_stylebox("panel", "PanelContainer", UiStyle.panel_box())
	# Gold text, for prices and coin counts
	theme.set_type_variation("GoldLabel", "Label")
	theme.set_color("font_color", "GoldLabel", Color(1.0, 0.85, 0.3))
	var err := ResourceSaver.save(theme, "res://UI/game_theme.tres")
	print("saved UI/game_theme.tres: ", err)
	quit()
