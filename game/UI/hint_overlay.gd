# hint_overlay.gd
# First-time hints. Shows a few pages of text over the game, pauses the game while open,
# and remembers in the save file that the player has seen them.
#   HintOverlay.show_once(self, "hunt", ["Page 1", "Page 2"])
class_name HintOverlay
extends CanvasLayer

const SIGN_TEXTURE := preload("res://UI/art/tutorial_sign.png")

signal closed

var pages: PackedStringArray = []
var page := 0
var hint_id := ""
var was_paused := false

var _text: Label
var _button: Button
var _counter: Label

## Shows the hint pages unless this hint was seen before. Returns the overlay, or null.
static func show_once(owner_node: Node, id: String, hint_pages: PackedStringArray) -> HintOverlay:
	if GlobalInventory.has_seen_hint(id):
		return null
	var overlay := HintOverlay.new()
	overlay.hint_id = id
	overlay.pages = hint_pages
	overlay._add_when_ready(owner_node.get_tree())
	return overlay

# Wait until the scene fade-in has finished, so the hint is not shown (and the game not
# paused) under the black transition layer.
func _add_when_ready(tree: SceneTree) -> void:
	await tree.process_frame
	var transition = tree.root.get_node_or_null("SceneTransition")
	var waited := 0.0
	while transition and transition.is_transitioning and waited < 5.0:
		await tree.process_frame
		waited += tree.root.get_process_delta_time()
	tree.root.add_child(self)

func _ready():
	layer = 90  # above game UI (the hunt UI is 65), below the scene fade (100)
	process_mode = Node.PROCESS_MODE_ALWAYS
	was_paused = get_tree().paused
	get_tree().paused = true

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	# Wooden "Tutorial" sign from the early concept art, sitting on top of the panel
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", -40)
	center.add_child(column)
	var sign := TextureRect.new()
	sign.texture = SIGN_TEXTURE
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.custom_minimum_size = Vector2(460, 361)
	sign.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sign.pivot_offset = Vector2(230, 361)
	sign.rotation = -0.04
	column.add_child(sign)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 0)
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box())
	column.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 28)
	panel.add_child(box)

	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.custom_minimum_size = Vector2(820, 0)
	UiStyle.style_label(_text, 40)
	box.add_child(_text)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	box.add_child(row)

	_counter = Label.new()
	UiStyle.style_label(_counter, 26)
	row.add_child(_counter)

	_button = Button.new()
	_button.custom_minimum_size = Vector2(260, 84)
	UiStyle.style_button(_button, true, 34)
	_button.pressed.connect(_next_page)
	row.add_child(_button)

	_show_page()

func _show_page():
	_text.text = pages[page]
	_counter.text = "%d / %d" % [page + 1, pages.size()]
	_counter.visible = pages.size() > 1
	_button.text = "Got it!" if page == pages.size() - 1 else "Next"

func _next_page():
	page += 1
	if page < pages.size():
		_show_page()
		return
	GlobalInventory.mark_hint_seen(hint_id)
	get_tree().paused = was_paused
	closed.emit()
	queue_free()
