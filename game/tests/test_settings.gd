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
