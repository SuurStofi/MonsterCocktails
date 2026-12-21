# SceneTransition.gd
# Autoload singleton for handling scene transitions with zoom effect
extends CanvasLayer

var is_transitioning = false

# Transition settings
@export var zoom_duration: float = 0.5  # Duration for zoom in/out
@export var min_zoom: float = 0.1  # How much to zoom in (smaller = more zoom)

func change_scene_with_zoom(scene_path: String, camera: Camera2D = null) -> void:
	if is_transitioning:
		return
	
	is_transitioning = true
	
	# Get the camera (either passed or find it in the scene)
	if camera == null:
		camera = get_viewport().get_camera_2d()
	
	if camera == null:
		push_error("No camera found for transition!")
		get_tree().change_scene_to_file(scene_path)
		is_transitioning = false
		return
	
	# Store original zoom
	var original_zoom = camera.zoom
	
	# Zoom in transition
	var tween = create_tween()
	tween.tween_property(camera, "zoom", Vector2(min_zoom, min_zoom), zoom_duration)
	tween.tween_callback(func(): _load_new_scene(scene_path, camera, original_zoom))

func _load_new_scene(scene_path: String, old_camera: Camera2D, original_zoom: Vector2) -> void:
	# Change the scene
	get_tree().change_scene_to_file(scene_path)
	
	# Wait for the next frame to ensure scene is loaded
	await get_tree().process_frame
	
	# Get the new camera
	var new_camera = get_viewport().get_camera_2d()
	
	if new_camera == null:
		push_error("No camera found in new scene!")
		is_transitioning = false
		return
	
	# Start with zoomed in state
	new_camera.zoom = Vector2(min_zoom, min_zoom)
	
	# Zoom out transition
	var tween = create_tween()
	tween.tween_property(new_camera, "zoom", original_zoom, zoom_duration)
	tween.tween_callback(func(): is_transitioning = false)
