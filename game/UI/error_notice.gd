# error_notice.gd
# "Something went wrong" notice using the glitched DEBUG screen from the early concept art.
# Does not pause the game. Usage: ErrorNotice.show_notice(get_tree(), "Title", "What happened")
class_name ErrorNotice
extends CanvasLayer

const GLITCH_TEXTURE := preload("res://UI/art/glitch.jpg")

var title_text := ""
var body_text := ""
var _art: TextureRect
var _time := 0.0

static func show_notice(tree: SceneTree, title: String, body: String) -> ErrorNotice:
	var old = tree.root.get_node_or_null("ErrorNotice")
	if old:
		old.queue_free()
	var notice := ErrorNotice.new()
	notice.name = "ErrorNotice"
	notice.title_text = title
	notice.body_text = body
	tree.root.add_child.call_deferred(notice)
	Engine.get_main_loop().root.get_node("Sfx").play("miss")
	return notice

func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box())
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	panel.add_child(box)

	_art = TextureRect.new()
	_art.texture = GLITCH_TEXTURE
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.custom_minimum_size = Vector2(560, 352)
	_art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_art)

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_label(title, 44)
	box.add_child(title)

	var body := Label.new()
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.custom_minimum_size = Vector2(640, 0)
	UiStyle.style_label(body, 30)
	box.add_child(body)

	var ok := Button.new()
	ok.text = "OK"
	ok.custom_minimum_size = Vector2(240, 80)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiStyle.style_button(ok, true, 34)
	ok.pressed.connect(queue_free)
	box.add_child(ok)

# Little glitch jitter on the art, like the concept's broken-screen look
func _process(delta: float) -> void:
	_time += delta
	if _art == null:
		return
	var glitching := fmod(_time, 1.6) < 0.18
	_art.modulate = Color(1.2, 0.9, 1.3) if glitching else Color.WHITE
	_art.position.x = randf_range(-6, 6) if glitching else 0.0
