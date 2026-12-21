extends TestCase
# Settings autoload: audio buses, volume, saving.

const TEST_PATH := "user://test_settings.cfg"

func after_each() -> void:
	Settings.settings_path = Settings.SETTINGS_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))

func test_buses_exist_and_players_use_them() -> void:
	check(AudioServer.get_bus_index("Music") != -1, "Music bus")
	check(AudioServer.get_bus_index("SFX") != -1, "SFX bus")
	check_eq(Sfx.get_child(0).bus, &"SFX", "sound effects go to the SFX bus")

func test_zero_volume_mutes() -> void:
	var old: float = Settings.sfx_volume
	Settings.sfx_volume = 0.0
	Settings._apply_volumes()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "muted at 0")
	Settings.sfx_volume = old
	Settings._apply_volumes()
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "unmuted again")

func test_save_and_load() -> void:
	Settings.settings_path = TEST_PATH
	var old: float = Settings.music_volume
	Settings.music_volume = 0.25
	Settings._save()
	Settings.music_volume = 1.0
	Settings._load()
	check_eq(Settings.music_volume, 0.25, "loaded from file")
	Settings.music_volume = old
	Settings._apply_volumes()

func test_music_keeps_playing_between_scenes() -> void:
	var mm = MusicManager
	mm._play_music_for_scene("res://Menu-Dependencies/menu.tscn")
	check(mm.player.playing, "menu starts the main theme")
	check_eq(mm.player.stream, mm.main_theme, "main theme on the menu")
	check(mm.player.volume_db > -6.0, "music is not turned far down")
	mm._play_music_for_scene("res://Loading-Dependencies/loading.tscn")
	check(mm.player.playing, "loading screen does not stop the music")
	mm._play_music_for_scene("res://selling-spot/selling-spot.tscn")
	check_eq(mm.player.stream, mm.exploration_theme, "café plays the café theme")
	mm._play_music_for_scene("res://selling-spot/shop/shop.tscn")
	check(mm.player.playing, "shop keeps the music")
	check_eq(mm.player.stream, mm.exploration_theme, "shop keeps the café theme")
	mm.stop_music()
	mm.current_scene_path = ""
