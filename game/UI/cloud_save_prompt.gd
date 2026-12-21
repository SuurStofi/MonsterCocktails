# cloud_save_prompt.gd
# Asked once per device and wallet: keep this device's progress or load the cloud save.
# var use_cloud: bool = await CloudSavePrompt.ask(get_tree(), "local summary", "cloud summary")
class_name CloudSavePrompt
extends CanvasLayer

signal chosen(use_cloud: bool)

var local_text := ""
var cloud_text := ""
var _was_paused := false

static func ask(tree: SceneTree, local_summary: String, cloud_summary: String) -> bool:
	var prompt := CloudSavePrompt.new()
	prompt.local_text = local_summary
	prompt.cloud_text = cloud_summary
	tree.root.add_child(prompt)
	var use_cloud: bool = await prompt.chosen
	return use_cloud

func _ready() -> void:
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	get_tree().paused = true

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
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
	box.add_theme_constant_override("separation", 24)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Cloud save found"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.style_label(title, 48)
	box.add_child(title)

	var body := Label.new()
	body.text = "This wallet already has saved progress.\nWhich one do you want to keep? The other is replaced."
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.custom_minimum_size = Vector2(760, 0)
	UiStyle.style_label(body, 30)
	box.add_child(body)

	box.add_child(_choice("Cloud save", cloud_text, true))
	box.add_child(_choice("This device", local_text, false))

func _choice(label_text: String, summary: String, use_cloud: bool) -> Button:
	var button := Button.new()
	button.text = "%s\n%s" % [label_text, summary]
	button.custom_minimum_size = Vector2(760, 120)
	UiStyle.style_button(button, use_cloud, 30)
	button.pressed.connect(func():
		get_tree().paused = _was_paused
		chosen.emit(use_cloud)
		queue_free())
	return button
