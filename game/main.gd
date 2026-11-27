class_name Main
extends Node
## Raiz da aplicação: alterna entre a tela inicial e as partidas.

@export_file("*.tscn") var prototype_level := "res://levels/prototype/rooftops_prototype.tscn"

var session: GameSession
var launcher: Launcher
var _assets := {}  # GameData.Game -> OriginalAssets (cache por jogo)


func _ready() -> void:
	ScreenFader.fade_out(0.0)
	show_launcher()
	await ScreenFader.fade_in(0.4)


func show_launcher() -> void:
	await _close_session()
	if launcher == null:
		launcher = Launcher.new()
		launcher.play_original_requested.connect(start_original_level)
		launcher.play_prototype_requested.connect(start_level.bind(prototype_level))
		launcher.quit_requested.connect(quit_game)
		add_child(launcher)
	launcher.visible = true
	launcher.refresh()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Fase de uma cena do projeto (protótipo).
func start_level(path: String) -> void:
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Não foi possível carregar a fase: %s" % path)
		return
	await _begin_session(func(s: GameSession) -> void: s.level_scene = scene, start_level.bind(path))


## Fase dos jogos originais, montada a partir do xmas.xpk do jogador.
func start_original_level(game: int, level_file: String) -> void:
	var assets := get_assets(game)
	if assets == null:
		launcher.show_message("Arquivos do jogo indisponíveis.")
		return
	await ScreenFader.fade_out(0.3)
	var level := OriginalLevelBuilder.build(assets, level_file)
	if level == null:
		await ScreenFader.fade_in(0.2)
		launcher.show_message("Não foi possível montar a fase %s:\n%s" % [level_file, "\n".join(assets.warnings)])
		return
	for w in assets.warnings:
		push_warning(w)
	await _begin_session(func(s: GameSession) -> void: s.level_instance = level, start_original_level.bind(game, level_file))


func get_assets(game: int) -> OriginalAssets:
	if not GameData.is_available(game):
		_assets.erase(game)
		return null
	var archive := GameData.get_archive(game)
	if not _assets.has(game) or (_assets[game] as OriginalAssets).archive != archive:
		_assets[game] = OriginalAssets.new(archive, GameData.GAME_IDS[game])
	return _assets[game]


func _begin_session(configure: Callable, restart: Callable) -> void:
	if not ScreenFader.is_opaque():
		await ScreenFader.fade_out(0.3)
	await _close_session()
	if launcher:
		launcher.visible = false
	session = GameSession.new()
	session.name = "GameSession"
	configure.call(session)
	session.restart_requested.connect(restart)
	session.quit_requested.connect(_back_to_launcher)
	add_child(session)
	await ScreenFader.fade_in(0.5)


func _back_to_launcher() -> void:
	await ScreenFader.fade_out(0.3)
	await show_launcher()
	await ScreenFader.fade_in(0.3)


func _close_session() -> void:
	if session and is_instance_valid(session):
		get_tree().paused = false
		session.queue_free()
		await session.tree_exited
	session = null


func quit_game() -> void:
	GameSettings.save_settings()
	get_tree().quit()
