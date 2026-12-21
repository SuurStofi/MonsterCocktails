extends Node2D

@export var search_time := 10.0
@export var speed := 150.0
@export var search_radius := 100.0
@export var randomness := 0.3  # Коэффициент рандомности (0.0 - 1.0)

var target_zone: Node2D = null
var searching := false
var orbit_center: Vector2
var orbit_angle := 0.0
var search_timer := 0.0
var can_click := false

# Для рандомного движения
var random_offset := Vector2.ZERO
var random_target := Vector2.ZERO
var random_timer := 0.0
var random_change_time := 2.0

# Beam animation (art from images/Drones/Scanning). The hat flies without it while searching
# and shines the beam down once it has found monsters.
const SCAN_FRAMES := [
	preload("res://images/Drones/Scanning/frame1.png"),
	preload("res://images/Drones/Scanning/frame2.png"),
	preload("res://images/Drones/Scanning/frame3.png"),
	preload("res://images/Drones/Scanning/frame4.png"),
	preload("res://images/Drones/Scanning/frame5.png"),
]
const SCAN_FPS := 8.0
var _idle_texture: Texture2D = null
var _scan_time := 0.0

# UI элементы
var timer_ui: Control = null
var timer_label: Label = null
var canvas_layer: CanvasLayer = null

func _ready():
	orbit_center = global_position
	print("Sombrero is initialized at position: ", global_position)
	
	# Подключаемся к сигналам Area2D если он есть
	var drone1 = get_node_or_null("Drone1")
	if drone1 and drone1 is Area2D:
		drone1.input_event.connect(_on_drone_input_event)
		print("Area2D найден и подключен")
	else:
		print("Area2D не найден или неправильный тип")
	
	create_timer_ui()
	start_search()

func _exit_tree():
	# Очищаем UI при выходе из сцены
	if canvas_layer:
		canvas_layer.queue_free()
	if timer_ui:
		timer_ui.queue_free()

func create_timer_ui():
	# Создаём CanvasLayer чтобы UI был поверх всего
	canvas_layer = CanvasLayer.new()
	canvas_layer.name = "TimerCanvasLayer"
	# Deferred: root is still adding the scene during _ready, a direct add_child fails
	get_tree().root.add_child.call_deferred(canvas_layer)
	
	# Создаём UI для таймера
	timer_ui = Control.new()
	timer_ui.name = "TimerUI"
	canvas_layer.add_child(timer_ui)
	
	# Панель таймера
	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 80)
	
	# Добавляем стиль для панели
	var style_box = StyleBoxFlat.new()
	style_box.bg_color = Color(0.1, 0.1, 0.15, 0.9)
	style_box.corner_radius_top_left = 15
	style_box.corner_radius_top_right = 15
	style_box.corner_radius_bottom_left = 15
	style_box.corner_radius_bottom_right = 15
	style_box.border_width_left = 2
	style_box.border_width_right = 2
	style_box.border_width_top = 2
	style_box.border_width_bottom = 2
	style_box.border_color = Color(0.3, 0.6, 0.9, 1.0)
	panel.add_theme_stylebox_override("panel", style_box)
	
	timer_ui.add_child(panel)
	
	# Вертикальный контейнер
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)
	
	# Заголовок
	var title = Label.new()
	title.text = "Searching for monsters..."
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	vbox.add_child(title)
	
	# Таймер
	timer_label = Label.new()
	timer_label.text = "10.0"
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.add_theme_font_size_override("font_size", 32)
	timer_label.add_theme_color_override("font_color", Color(0.3, 0.8, 1.0))
	vbox.add_child(timer_label)

func update_timer_display():
	if timer_label:
		if searching:
			var time_left = max(0.0, search_time - search_timer)
			timer_label.text = "%.1f" % time_left
			
			# Меняем цвет по мере приближения к концу
			var progress = search_timer / search_time
			if progress < 0.5:
				timer_label.add_theme_color_override("font_color", Color(0.3, 0.8, 1.0))
			elif progress < 0.8:
				timer_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
			else:
				timer_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.3))
		else:
			timer_label.text = "Ready"
			timer_label.add_theme_color_override("font_color", Color(0.3, 1.0, 0.5))
			
			# Обновляем заголовок
			if timer_ui and timer_ui.get_child_count() > 0:
				var panel = timer_ui.get_child(0)
				var vbox = panel.get_child(0)
				var title = vbox.get_child(0)
				title.text = "Monsters found! Tap the drone"
				title.add_theme_color_override("font_color", Color(0.3, 1.0, 0.5))

func start_search():
	searching = true
	search_timer = 0.0
	can_click = false
	random_timer = 0.0
	
	# Обновляем UI
	if timer_ui and timer_ui.get_child_count() > 0:
		var panel = timer_ui.get_child(0)
		var vbox = panel.get_child(0)
		var title = vbox.get_child(0)
		title.text = "Searching for monsters..."
		title.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
	
	# Выбираем случайную зону для поиска
	Globals.hunt_zone = HuntRules.unlocked_zones(GlobalInventory.total_wins).pick_random()
	var zones = get_tree().get_nodes_in_group("zones")
	if zones.size() > 0:
		target_zone = zones.pick_random()
		orbit_center = target_zone.position + HuntRules.zone(Globals.hunt_zone).offset
		target_zone.set_active(true)
	else:
		print("No monsters found!")

func _process(delta):
	# Обновляем позицию UI под дроном
	if timer_ui and timer_ui.get_child_count() > 0:
		var camera = get_viewport().get_camera_2d()
		var drone_sprite = get_node_or_null("Drone1/Sprite2D")
		
		if camera and drone_sprite:
			# Используем позицию спрайта дрона
			var drone_global_pos = drone_sprite.global_position
			var viewport_size = get_viewport_rect().size
			var offset_from_camera = drone_global_pos - camera.global_position
			var screen_pos = (viewport_size / 2.0) + (offset_from_camera * camera.zoom)
			
			var panel = timer_ui.get_child(0)
			panel.position = screen_pos + Vector2(-150, 150)  # below the drone and its scan beam
	
	update_timer_display()
	_animate_scan(delta)
	
	if searching and target_zone:
		search_timer += delta
		random_timer += delta
		
		# Обновляем рандомное смещение каждые random_change_time секунд
		if random_timer >= random_change_time:
			random_timer = 0.0
			random_target = Vector2(
				randf_range(-search_radius * randomness, search_radius * randomness),
				randf_range(-search_radius * randomness, search_radius * randomness)
			)
		
		# Плавно переходим к новому рандомному смещению
		random_offset = random_offset.lerp(random_target, delta * 2.0)
		
		# Летим по орбите с рандомным смещением
		orbit_angle += speed * delta / search_radius
		var offset = Vector2(cos(orbit_angle), sin(orbit_angle)) * search_radius
		global_position = orbit_center + offset + random_offset
		
		# Проверяем окончание времени поиска
		if search_timer >= search_time:
			searching = false
			can_click = true
			# Останавливаемся на текущей позиции
			_on_search_finished()

func _animate_scan(delta: float) -> void:
	var sprite := get_node_or_null("Drone1/Sprite2D") as Sprite2D
	if sprite == null:
		return
	if _idle_texture == null:
		_idle_texture = sprite.texture
	if can_click:
		# Found: the beam grows down once, then stays on
		_scan_time += delta
		var frame := mini(int(_scan_time * SCAN_FPS), SCAN_FRAMES.size() - 1)
		sprite.texture = SCAN_FRAMES[frame]
	else:
		_scan_time = 0.0
		if sprite.texture != _idle_texture:
			sprite.texture = _idle_texture

func _on_search_finished():
	print("The search is over! Click on the sombrero to start the game!")
	if target_zone:
		target_zone.set_active(true)  # Зона светит зелёным

func _on_drone_input_event(_viewport, event: InputEvent, _shape_idx):
	if event is InputEventMouseButton and event.pressed and can_click:
		print("Клик зарегистрирован!")
		show_game_menu()

func show_game_menu():
	# Скрываем таймер
	if timer_ui:
		timer_ui.visible = false
	
	# Создаём плашку выбора
	var menu = Control.new()
	menu.name = "GameMenu"
	get_tree().root.add_child(menu)
	
	# Полупрозрачный фон с анимацией
	var bg = ColorRect.new()
	bg.color = Color(0, 0, 0, 0)
	bg.anchor_left = 0.0
	bg.anchor_top = 0.0
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	menu.add_child(bg)
	
	# Анимация появления фона
	var tween = create_tween()
	tween.tween_property(bg, "color", Color(0, 0, 0, 0.8), 0.3)
	
	# Контейнер с кнопками (центруем на экране)
	var panel = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.offset_left = -330
	panel.offset_top = -190
	panel.custom_minimum_size = Vector2(660, 380)
	panel.modulate = Color(1, 1, 1, 0)
	
	# Стиль для панели
	var style_box = StyleBoxFlat.new()
	style_box.bg_color = Color(0.15, 0.15, 0.2, 0.95)
	style_box.corner_radius_top_left = 20
	style_box.corner_radius_top_right = 20
	style_box.corner_radius_bottom_left = 20
	style_box.corner_radius_bottom_right = 20
	style_box.border_width_left = 3
	style_box.border_width_right = 3
	style_box.border_width_top = 3
	style_box.border_width_bottom = 3
	style_box.border_color = Color(0.3, 0.8, 0.4, 1.0)
	style_box.shadow_size = 15
	style_box.shadow_color = Color(0, 0, 0, 0.5)
	panel.add_theme_stylebox_override("panel", style_box)
	
	menu.add_child(panel)
	
	# Анимация появления панели
	var tween2 = create_tween()
	tween2.tween_property(panel, "modulate", Color(1, 1, 1, 1), 0.3)
	tween2.parallel().tween_property(panel, "offset_top", -190, 0.3).from(-240)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)
	
	# Отступ сверху
	var spacer_top = Control.new()
	spacer_top.custom_minimum_size = Vector2(0, 20)
	vbox.add_child(spacer_top)
	
	# Иконка/Заголовок
	var title = Label.new()
	var zone_info: Dictionary = HuntRules.zone(Globals.hunt_zone)
	title.text = "Monsters in %s!" % zone_info.name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.3, 1.0, 0.5))
	vbox.add_child(title)
	
	# Подзаголовок
	var subtitle = Label.new()
	subtitle.text = "%s: %s\nWin bonus: %d coins" % [zone_info.difficulty, zone_info.about, zone_info.win_bonus]
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 26)
	subtitle.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	vbox.add_child(subtitle)
	
	# Спейсер
	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	vbox.add_child(spacer)
	
	# Кнопка "Да"
	var btn_yes = Button.new()
	btn_yes.text = "Start!"
	btn_yes.custom_minimum_size = Vector2(440, 76)
	
	var btn_style = StyleBoxFlat.new()
	btn_style.bg_color = Color(0.2, 0.7, 0.3, 1.0)
	btn_style.corner_radius_top_left = 10
	btn_style.corner_radius_top_right = 10
	btn_style.corner_radius_bottom_left = 10
	btn_style.corner_radius_bottom_right = 10
	btn_yes.add_theme_stylebox_override("normal", btn_style)
	
	var btn_hover = btn_style.duplicate()
	btn_hover.bg_color = Color(0.3, 0.8, 0.4, 1.0)
	btn_yes.add_theme_stylebox_override("hover", btn_hover)
	
	btn_yes.add_theme_font_size_override("font_size", 32)
	btn_yes.add_theme_color_override("font_color", Color.WHITE)
	btn_yes.pressed.connect(func(): start_game(menu))
	vbox.add_child(btn_yes)
	
	# Кнопка "Нет"
	var btn_no = Button.new()
	btn_no.text = "Cancel"
	btn_no.custom_minimum_size = Vector2(440, 76)
	
	var btn_no_style = StyleBoxFlat.new()
	btn_no_style.bg_color = Color(0.5, 0.2, 0.2, 1.0)
	btn_no_style.corner_radius_top_left = 10
	btn_no_style.corner_radius_top_right = 10
	btn_no_style.corner_radius_bottom_left = 10
	btn_no_style.corner_radius_bottom_right = 10
	btn_no.add_theme_stylebox_override("normal", btn_no_style)
	
	var btn_no_hover = btn_no_style.duplicate()
	btn_no_hover.bg_color = Color(0.7, 0.3, 0.3, 1.0)
	btn_no.add_theme_stylebox_override("hover", btn_no_hover)
	
	btn_no.add_theme_font_size_override("font_size", 32)
	btn_no.add_theme_color_override("font_color", Color.WHITE)
	btn_no.pressed.connect(func(): cancel_game(menu))
	vbox.add_child(btn_no)
	
	# Отступ снизу
	var spacer_bottom = Control.new()
	spacer_bottom.custom_minimum_size = Vector2(0, 20)
	vbox.add_child(spacer_bottom)

func start_game(menu):
	print("The game is on!")
	menu.queue_free()
	if timer_ui:
		timer_ui.queue_free()
	can_click = false
	if target_zone:
		target_zone.set_active(false)
	Globals.next_scene = "res://Game/Gameplay.tscn"
	SceneTransition.change_scene_to_packed(Globals.loading_screen, 0.2)

func cancel_game(menu):
	print("Cancelled. We continue to wait...")
	menu.queue_free()
	if timer_ui:
		timer_ui.visible = true
	# Не сбрасываем can_click, оставляем возможность снова нажать на дрон
