extends Node2D

var loading_complete = false

func _ready():
	ResourceLoader.load_threaded_request(Globals.next_scene)
		
func _process(delta):
	if loading_complete:
		return

	var progress = []
	var status = ResourceLoader.load_threaded_get_status(Globals.next_scene, progress)

	if progress.size() > 0:
		$ProgressBar.value = progress[0] * 100
	else:
		print("⚠️ Progress empty, maybe next_scene not set or not loading:", Globals.next_scene)

	if status == ResourceLoader.THREAD_LOAD_LOADED:
		loading_complete = true
		_finish_loading()
	elif status == ResourceLoader.THREAD_LOAD_FAILED:
		print("❌ Loading failed for:", Globals.next_scene)


func _finish_loading():
	# Небольшая задержка чтобы игрок увидел 100%
	await get_tree().create_timer(1.5).timeout
	
	var packed_scene = ResourceLoader.load_threaded_get(Globals.next_scene)
	SceneTransition.change_scene_to_packed(packed_scene)
