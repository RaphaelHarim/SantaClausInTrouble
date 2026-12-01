extends Node
## Configurações do jogador (autoload "GameSettings").
##
## Persistidas em user://settings.cfg. A gravação é atômica (arquivo temporário +
## renomear) para que um fechamento inesperado nunca deixe o arquivo corrompido.
## Valores inválidos ou de tipo errado no arquivo são ignorados.

const DEFAULT_PATH := "user://settings.cfg"

## Caminho do arquivo. Pode ser alterado (ex.: testes) antes de load/save.
var file_path := DEFAULT_PATH

# --- Áudio (0..1) -------------------------------------------------------------
var master_volume := 1.0
var music_volume := 0.8
var sfx_volume := 0.9

# --- Vídeo -------------------------------------------------------------------
var fullscreen := false
var vsync := true
## Índice em RESOLUTIONS (modo janela).
var resolution := 1
## 0 baixa, 1 média, 2 alta.
var quality := 2

const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const QUALITY_NAMES: PackedStringArray = ["Baixa", "Média", "Alta"]

# --- Câmera ------------------------------------------------------------------
## Graus de rotação por pixel de movimento do mouse.
var mouse_sensitivity := 0.18
## Radianos por segundo com o analógico totalmente inclinado.
var stick_sensitivity := 2.8
var invert_camera_x := false
var invert_camera_y := false
## Câmera se alinha suavemente atrás do Papai Noel quando ele corre.
var auto_camera := true
## Nas fases dos jogos originais: controle "tanque" e câmera de perseguição
## como no original (ver MovementProfile.tank_controls).
var classic_controls := true

# --- Depuração ---------------------------------------------------------------
var show_debug := false

## Seção do arquivo -> propriedades salvas nela.
const SCHEMA := {
	"audio": ["master_volume", "music_volume", "sfx_volume"],
	"video": ["fullscreen", "vsync", "resolution", "quality"],
	"camera": ["mouse_sensitivity", "stick_sensitivity", "invert_camera_x", "invert_camera_y", "auto_camera", "classic_controls"],
	"debug": ["show_debug"],
}

## Limites aceitos para valores numéricos.
const RANGES := {
	"master_volume": Vector2(0.0, 1.0),
	"music_volume": Vector2(0.0, 1.0),
	"sfx_volume": Vector2(0.0, 1.0),
	"mouse_sensitivity": Vector2(0.02, 1.0),
	"stick_sensitivity": Vector2(0.5, 8.0),
	"resolution": Vector2(0, 3),
	"quality": Vector2(0, 2),
}


func _ready() -> void:
	load_settings()
	apply()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(file_path) != OK:
		return
	for section: String in SCHEMA:
		for key: String in SCHEMA[section]:
			var current: Variant = get(key)
			var value: Variant = cfg.get_value(section, key, current)
			if typeof(current) == TYPE_FLOAT and typeof(value) == TYPE_INT:
				value = float(value)
			if typeof(value) != typeof(current):
				push_warning("Configuração inválida ignorada: %s/%s" % [section, key])
				continue
			if RANGES.has(key):
				var r: Vector2 = RANGES[key]
				value = clampi(value, int(r.x), int(r.y)) if typeof(value) == TYPE_INT else clampf(value, r.x, r.y)
			set(key, value)


func save_settings() -> Error:
	var cfg := ConfigFile.new()
	for section: String in SCHEMA:
		for key: String in SCHEMA[section]:
			cfg.set_value(section, key, get(key))
	return _atomic_save(cfg, file_path)


func reset_to_defaults() -> void:
	var fresh: Node = (get_script() as GDScript).new()
	for section: String in SCHEMA:
		for key: String in SCHEMA[section]:
			set(key, fresh.get(key))
	fresh.free()


## Aplica as configurações ao motor (áudio, janela) e avisa os interessados.
func apply() -> void:
	_set_bus_volume(&"Master", master_volume)
	_set_bus_volume(&"Music", music_volume)
	_set_bus_volume(&"SFX", sfx_volume)
	_set_bus_volume(&"UI", sfx_volume)
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
		if not fullscreen:
			var size := RESOLUTIONS[resolution]
			var screen := DisplayServer.screen_get_size()
			size = Vector2i(mini(size.x, screen.x), mini(size.y, screen.y))
			if DisplayServer.window_get_size() != size:
				DisplayServer.window_set_size(size)
				DisplayServer.window_set_position(DisplayServer.screen_get_position() + (screen - size) / 2)
	var vp := get_viewport()
	if vp:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
		vp.scaling_3d_scale = [0.75, 1.0, 1.0][quality]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][quality], true)
	Events.settings_changed.emit()


## Efeitos caros do ambiente conforme a qualidade escolhida.
func apply_quality_to_environment(env: Environment) -> void:
	if env == null:
		return
	env.ssao_enabled = quality >= 2
	env.glow_enabled = quality >= 1
	env.sdfgi_enabled = false


static func _atomic_save(cfg: ConfigFile, path: String) -> Error:
	var tmp := path + ".tmp"
	var err := cfg.save(tmp)
	if err != OK:
		return err
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path)


static func _set_bus_volume(bus_name: StringName, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)
