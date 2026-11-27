class_name Main
extends Node
## Raiz da aplicação. Por enquanto inicia direto a fase protótipo; na Etapa 6
## passará a mostrar o menu principal e a seleção de mundos.

@export_file("*.tscn") var first_level := "res://levels/prototype/rooftops_prototype.tscn"

var session: GameSession


func _ready() -> void:
	ScreenFader.fade_out(0.0)
	await start_level(first_level)


func start_level(path: String) -> void:
	if not ScreenFader.is_opaque():
		await ScreenFader.fade_out(0.3)
	if session:
		session.queue_free()
		await session.tree_exited
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Não foi possível carregar a fase: %s" % path)
		return
	session = GameSession.new()
	session.name = "GameSession"
	session.level_scene = scene
	session.restart_requested.connect(start_level.bind(path))
	session.quit_requested.connect(quit_game)
	add_child(session)
	await ScreenFader.fade_in(0.5)


func quit_game() -> void:
	GameSettings.save_settings()
	get_tree().quit()
