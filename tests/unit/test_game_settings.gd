extends TestCase
## Persistência das configurações.

const PATH := "user://test_settings.cfg"
var settings: Node


func before_each() -> void:
	settings = load("res://systems/settings/game_settings.gd").new()
	settings.file_path = PATH
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func after_each() -> void:
	settings.free()
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func test_roundtrip() -> void:
	settings.music_volume = 0.33
	settings.invert_camera_y = true
	settings.mouse_sensitivity = 0.4
	assert_eq(settings.save_settings(), OK, "salvar")
	var other: Node = load("res://systems/settings/game_settings.gd").new()
	other.file_path = PATH
	other.load_settings()
	assert_almost(other.music_volume, 0.33, 0.0001, "volume da música")
	assert_true(other.invert_camera_y, "inversão Y")
	assert_almost(other.mouse_sensitivity, 0.4, 0.0001, "sensibilidade")
	other.free()


func test_invalid_values_are_ignored_or_clamped() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_volume", "muito alto")
	cfg.set_value("audio", "sfx_volume", 7.5)
	cfg.set_value("camera", "invert_camera_x", 1)
	cfg.save(PATH)
	settings.load_settings()
	assert_almost(settings.music_volume, 0.8, 0.0001, "string inválida ignorada")
	assert_almost(settings.sfx_volume, 1.0, 0.0001, "valor fora da faixa limitado")
	assert_false(settings.invert_camera_x, "tipo errado ignorado")


func test_missing_file_keeps_defaults() -> void:
	settings.load_settings()
	assert_almost(settings.master_volume, 1.0, 0.0001, "padrão mantido")


func test_no_temp_file_left_behind() -> void:
	settings.save_settings()
	assert_true(FileAccess.file_exists(PATH), "arquivo final existe")
	assert_false(FileAccess.file_exists(PATH + ".tmp"), "temporário removido")
