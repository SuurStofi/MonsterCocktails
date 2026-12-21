# SceneTransition.gd
# Autoload скрипт для плавных переходов между сценами
extends CanvasLayer

var color_rect: ColorRect
var is_transitioning = false

func _ready():
	layer = 100  # Поверх всех элементов
	# Keep fading while the game is paused (for example under a hint), or the screen stays black
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	# Создаем ColorRect программно
	color_rect = ColorRect.new()
	color_rect.color = Color.BLACK
	color_rect.anchor_right = 1.0
	color_rect.anchor_bottom = 1.0
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	color_rect.modulate.a = 0.0
	add_child(color_rect)

# Смена сцены с затемнением
func change_scene(scene_path: String, duration: float = 0.5):
	if is_transitioning:
		return
	
	is_transitioning = true
	color_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	
	# Затемнение
	var tween = create_tween()
	tween.tween_property(color_rect, "modulate:a", 1.0, duration)
	await tween.finished
	
	# Меняем сцену
	get_tree().change_scene_to_file(scene_path)
	
	# Осветление
	tween = create_tween()
	tween.tween_property(color_rect, "modulate:a", 0.0, duration)
	await tween.finished
	
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	is_transitioning = false

# Смена на упакованную сцену
func change_scene_to_packed(packed_scene: PackedScene, duration: float = 0.5):
	if is_transitioning:
		return
	
	is_transitioning = true
	color_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	
	# Затемнение
	var tween = create_tween()
	tween.tween_property(color_rect, "modulate:a", 1.0, duration)
	await tween.finished
	
	# Меняем сцену
	get_tree().change_scene_to_packed(packed_scene)
	
	# Осветление
	tween = create_tween()
	tween.tween_property(color_rect, "modulate:a", 0.0, duration)
	await tween.finished
	
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	is_transitioning = false

# Только затемнение
func fade_out_only(duration: float = 0.5):
	var tween = create_tween()
	tween.tween_property(color_rect, "modulate:a", 1.0, duration)
	await tween.finished

# Только осветление
func fade_in_only(duration: float = 0.5):
	var tween = create_tween()
	tween.tween_property(color_rect, "modulate:a", 0.0, duration)
	await tween.finished

# Изменить цвет затемнения
func set_fade_color(new_color: Color):
	color_rect.color = new_color
