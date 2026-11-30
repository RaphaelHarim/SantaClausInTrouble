class_name Main
extends Node
## Raiz da aplicação: tela inicial, campanhas e partidas avulsas.

@export_file("*.tscn") var prototype_level := "res://levels/prototype/rooftops_prototype.tscn"

var session: GameSession
var launcher: Launcher
var _assets := {}  # GameData.Game -> OriginalAssets (cache por jogo)

# Campanha em andamento
var campaign_game := -1
var campaign_levels: PackedStringArray = []
var campaign_rules: CampaignRules


func _ready() -> void:
	ScreenFader.fade_out(0.0)
	show_launcher()
	await ScreenFader.fade_in(0.4)


func show_launcher() -> void:
	await _close_session()
	campaign_game = -1
	if launcher == null:
		launcher = Launcher.new()
		launcher.play_original_requested.connect(func(g: int, f: String) -> void: start_original_level(g, f))
		launcher.campaign_requested.connect(start_campaign)
		launcher.play_prototype_requested.connect(start_level.bind(prototype_level))
		launcher.quit_requested.connect(quit_game)
		add_child(launcher)
	launcher.visible = true
	launcher.refresh()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Fases jogáveis da campanha: as numeradas que têm saída ("demo.dat",
## a fase de demonstração, fica disponível só como fase avulsa). No SC1 isso exclui a cena
## do menu ("100") e a cena final ("010": vilões num anel de fogo, sem saída
## nem presentes). Regra baseada em dados, válida também para o SC2.
static func campaign_level_list(assets: OriginalAssets) -> PackedStringArray:
	var out: PackedStringArray = []
	for f in assets.list_levels():
		if f.get_file().get_basename().is_valid_int() and assets.level_has_exit(f):
			out.append(f)
	return out


func start_campaign(game: int, difficulty: int) -> void:
	var assets := get_assets(game)
	if assets == null:
		return
	campaign_game = game
	campaign_levels = campaign_level_list(assets)
	campaign_rules = CampaignRules.new(difficulty as CampaignRules.Difficulty)
	await _play_campaign_level()


func _play_campaign_level() -> void:
	var file := campaign_levels[campaign_rules.level_index]
	await start_original_level(campaign_game, file, campaign_rules)


## Fase de uma cena do projeto (protótipo).
func start_level(path: String) -> void:
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Não foi possível carregar a fase: %s" % path)
		return
	await _begin_session(func(s: GameSession) -> void: s.level_scene = scene, start_level.bind(path))


## Fase dos jogos originais, montada a partir do xmas.xpk do jogador.
## Sem [param rules], é uma partida avulsa na dificuldade Normal.
func start_original_level(game: int, level_file: String, rules: CampaignRules = null) -> void:
	var assets := get_assets(game)
	if assets == null:
		launcher.show_message("Arquivos do jogo indisponíveis.")
		return
	await ScreenFader.fade_out(0.3)
	var level := OriginalLevelBuilder.build(assets, level_file)
	if level == null:
		await show_launcher()
		await ScreenFader.fade_in(0.2)
		launcher.show_message("Não foi possível montar a fase %s:\n%s" % [level_file, "\n".join(assets.warnings)])
		return
	for w in assets.warnings:
		push_warning(w)
	assets.warnings.clear()
	var r := rules if rules else CampaignRules.new()
	await _begin_session(_configure_original.bind(level, r, game, level_file),
		start_original_level.bind(game, level_file, rules))


func _configure_original(s: GameSession, level: Level, r: CampaignRules, game: int, level_file: String) -> void:
	s.level_instance = level
	s.rules = r
	s.level_completed.connect(_on_level_completed.bind(game, level_file, r))
	s.game_over.connect(_on_game_over.bind(r))


func _on_level_completed(level_score: int, game: int, level_file: String, rules: CampaignRules) -> void:
	var is_campaign := rules == campaign_rules and campaign_game == game
	var lines := PackedStringArray([
		"Presentes: %d/%d" % [rules.presents_collected, rules.presents_total],
		"Bônus de tempo: %d s" % int(rules.get_time_left()),
		"Pontos da fase: %d" % level_score,
		"Pontuação total: %d" % rules.total_score,
	])
	var screen := ResultScreen.new()
	if is_campaign and rules.level_index >= campaign_levels.size():
		screen.title = "Campanha concluída!"
		screen.buttons = [[&"menu", "Voltar ao menu"]]
	elif is_campaign:
		screen.title = "Fase concluída!"
		screen.buttons = [[&"next", "Próxima fase"], [&"menu", "Voltar ao menu"]]
	else:
		screen.title = "Fase concluída!"
		screen.buttons = [[&"again", "Jogar novamente"], [&"menu", "Voltar ao menu"]]
	screen.lines = lines
	screen.chosen.connect(_on_result_chosen.bind(game, level_file))
	add_child(screen)
	await ScreenFader.fade_in(0.2)


func _on_game_over(reason: StringName, rules: CampaignRules) -> void:
	var screen := ResultScreen.new()
	screen.title = "Fim de jogo"
	screen.lines = PackedStringArray(["O tempo acabou." if reason == &"time" else "Acabaram as vidas.",
		"Pontuação total: %d" % rules.total_score])
	var is_campaign := rules == campaign_rules
	screen.buttons = [[&"retry", "Recomeçar campanha" if is_campaign else "Tentar novamente"], [&"menu", "Voltar ao menu"]]
	screen.chosen.connect(_on_game_over_chosen.bind(is_campaign, campaign_game, rules.difficulty))
	add_child(screen)
	await ScreenFader.fade_in(0.2)


func _on_result_chosen(id: StringName, game: int, level_file: String) -> void:
	match id:
		&"next":
			_play_campaign_level()
		&"again":
			start_original_level(game, level_file)
		_:
			_back_to_launcher()


func _on_game_over_chosen(id: StringName, is_campaign: bool, game: int, difficulty: int) -> void:
	if id == &"retry" and is_campaign:
		start_campaign(game, difficulty)
	elif id == &"retry":
		session.restart_requested.emit()
	else:
		_back_to_launcher()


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
