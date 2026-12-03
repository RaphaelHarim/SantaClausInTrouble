class_name Main
extends Node
## Raiz da aplicação: menu principal, campanhas, fases personalizadas, editor
## e partidas avulsas.

@export_file("*.tscn") var prototype_level := "res://levels/prototype/rooftops_prototype.tscn"

var session: GameSession
var launcher: Launcher
var main_menu: MainMenu
var my_levels: MyLevelsScreen
var editor: LevelEditor
var _assets := {}  # GameData.Game -> OriginalAssets (cache por jogo)

# Campanha em andamento
var campaign_game := -1
## Fases da campanha em andamento: [jogo, arquivo] (a unificada mistura os dois).
var campaign_steps: Array = []
var campaign_rules: CampaignRules
## A partida avulsa atual foi aberta pela tela "Arquivos dos jogos".
var _from_files := false


func _ready() -> void:
	ScreenFader.fade_out(0.0)
	show_main_menu()
	await ScreenFader.fade_in(0.6)


## Menu principal (ponto de entrada; recriado a cada visita para refletir os
## arquivos de jogo configurados).
func show_main_menu() -> void:
	await _close_session()
	campaign_game = -1
	_close_tools()
	if launcher:
		launcher.visible = false
	main_menu = MainMenu.new()
	main_menu.name = "MainMenu"
	main_menu.assets = available_assets()
	main_menu.campaign_requested.connect(start_campaign)
	main_menu.custom_levels_requested.connect(_menu_go.bind(show_my_levels))
	main_menu.editor_requested.connect(_menu_go.bind(func() -> void: open_editor(CustomLevel.create())))
	main_menu.files_requested.connect(_menu_go.bind(show_launcher))
	main_menu.quit_requested.connect(quit_game)
	add_child(main_menu)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _menu_go(target: Callable) -> void:
	await ScreenFader.fade_out(0.25)
	await target.call()
	if ScreenFader.is_opaque():
		await ScreenFader.fade_in(0.3)


func _back_to_main_menu() -> void:
	await ScreenFader.fade_out(0.3)
	await show_main_menu()
	await ScreenFader.fade_in(0.4)


## "Arquivos dos jogos": escolher o xmas.xpk, inventário e fases avulsas.
func show_launcher() -> void:
	await _close_session()
	campaign_game = -1
	if launcher == null:
		launcher = Launcher.new()
		launcher.play_original_requested.connect(func(g: int, f: String) -> void:
			_from_files = true
			start_original_level(g, f))
		launcher.campaign_requested.connect(start_campaign)
		launcher.play_prototype_requested.connect(func() -> void:
			_from_files = true
			start_level(prototype_level))
		launcher.custom_levels_requested.connect(show_my_levels)
		launcher.quit_requested.connect(_back_to_main_menu)
		add_child(launcher)
	_close_tools()
	launcher.visible = true
	launcher.refresh()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Fases personalizadas e editor ---------------------------------------------------------

## Assets disponíveis para o editor/fases personalizadas: {"sc1": OriginalAssets, ...}
func available_assets() -> Dictionary:
	var out := {}
	for g: int in GameData.GAME_IDS:
		var a := get_assets(g)
		if a:
			out[GameData.GAME_IDS[g]] = a
	return out


func show_my_levels() -> void:
	_from_files = false
	await _close_session()
	_close_tools()
	if launcher:
		launcher.visible = false
	LevelStore.install_examples()
	my_levels = MyLevelsScreen.new()
	var assets := available_assets()
	my_levels.available_games = PackedStringArray(assets.keys())
	for g: String in assets:
		my_levels.original_levels[g] = (assets[g] as OriginalAssets).list_levels()
	my_levels.edit_requested.connect(open_editor)
	my_levels.play_requested.connect(play_custom)
	my_levels.convert_requested.connect(_convert_original)
	my_levels.back_requested.connect(_back_to_main_menu)
	add_child(my_levels)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func open_editor(level: CustomLevel) -> void:
	await ScreenFader.fade_out(0.2)
	_close_tools()
	if launcher:
		launcher.visible = false
	editor = LevelEditor.new()
	editor.setup(level, available_assets())
	editor.exit_requested.connect(func() -> void: _leave_editor())
	add_child(editor)
	await ScreenFader.fade_in(0.3)


func _leave_editor() -> void:
	await ScreenFader.fade_out(0.2)
	await show_my_levels()
	await ScreenFader.fade_in(0.3)


func play_custom(level: CustomLevel) -> void:
	_close_tools()
	var built := CustomLevelBuilder.build(level, available_assets())
	var rules := CustomLevelBuilder.make_rules(level)
	await _begin_session(func(s: GameSession) -> void:
		s.level_instance = built
		s.rules = rules
		s.level_completed.connect(func(_x: int) -> void: _custom_result("Fase concluída!", rules, level))
		s.game_over.connect(func(_r: StringName) -> void: _custom_result("Fim de jogo", rules, level)),
		play_custom.bind(level))
	session.quit_requested.disconnect(_back_to_menu_after_play)
	session.quit_requested.connect(_back_to_my_levels)


func _custom_result(title: String, rules: CampaignRules, level: CustomLevel) -> void:
	var r := ResultScreen.new()
	r.title = title
	r.lines = PackedStringArray(["Presentes: %d/%d" % [rules.presents_collected, rules.presents_total], "Pontos: %d" % rules.total_score])
	r.buttons = [[&"again", "Jogar novamente"], [&"back", "Voltar às fases"]]
	r.chosen.connect(_on_custom_result_chosen.bind(level))
	add_child(r)
	ScreenFader.fade_in(0.2)


func _on_custom_result_chosen(id: StringName, level: CustomLevel) -> void:
	if id == &"again":
		play_custom(level)
	else:
		_back_to_my_levels()


func _back_to_my_levels() -> void:
	await ScreenFader.fade_out(0.3)
	await show_my_levels()
	await ScreenFader.fade_in(0.3)


func _convert_original(game: String, level_file: String) -> void:
	var assets: OriginalAssets = available_assets().get(game)
	if assets == null:
		return
	var l := LevelStore.convert_original(assets, level_file)
	if l == null or LevelStore.save(l) != OK:
		my_levels.show_message("Falha ao copiar a fase: %s" % LevelStore.last_error)
		return
	open_editor(l)


func _close_tools() -> void:
	if main_menu and is_instance_valid(main_menu):
		main_menu.queue_free()
	main_menu = null
	if my_levels and is_instance_valid(my_levels):
		my_levels.queue_free()
	my_levels = null
	if editor and is_instance_valid(editor):
		editor.queue_free()
	editor = null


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


## Fases de uma campanha: [jogo, arquivo]. A unificada (GameData.CAMPAIGN_BOTH)
## é a do SC1 seguida da do SC2; precisa dos dois jogos.
func campaign_steps_for(campaign: int) -> Array:
	var by_game := {}
	for g: int in [GameData.Game.SC1, GameData.Game.SC2]:
		var a := get_assets(g)
		if a:
			by_game[g] = a
	return build_campaign_steps(campaign, by_game)


## Fases da campanha "SC2 da comunidade" (feitas com as peças da demo do SC2).
const COMMUNITY_DIR := "res://levels/community"


## [param assets_by_game]: Game -> OriginalAssets. Vazio se faltar um jogo.
## Depois das fases do SC2 vêm as da comunidade ([SC2, "res://…sclvl"]).
static func build_campaign_steps(campaign: int, assets_by_game: Dictionary, community_dir: String = COMMUNITY_DIR) -> Array:
	var games := [GameData.Game.SC1, GameData.Game.SC2] if campaign == GameData.CAMPAIGN_BOTH else [campaign]
	var out := []
	for g: int in games:
		if not assets_by_game.has(g):
			return []
		for f in campaign_level_list(assets_by_game[g]):
			out.append([g, f])
		if g == GameData.Game.SC2:
			for f in community_levels(community_dir):
				out.append([g, f])
	return out


static func community_levels(dir: String = COMMUNITY_DIR) -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "sclvl":
			out.append(dir.path_join(f))
	out.sort()
	return out


func start_campaign(game: int, difficulty: int) -> void:
	var steps := campaign_steps_for(game)
	if steps.is_empty():
		return
	_from_files = false
	campaign_game = game
	campaign_steps = steps
	campaign_rules = CampaignRules.new(difficulty as CampaignRules.Difficulty)
	await _play_campaign_level()


func _play_campaign_level() -> void:
	var step: Array = campaign_steps[campaign_rules.level_index]
	if String(step[1]).begins_with("res://"):
		await start_community_level(step[1], campaign_rules)
	else:
		await start_original_level(step[0], step[1], campaign_rules)


## Fase da comunidade (.sclvl do projeto) jogada dentro de uma campanha.
func start_community_level(path: String, rules: CampaignRules) -> void:
	var data := CustomLevel.from_json(FileAccess.get_file_as_string(path))
	if data == null:
		push_warning("Fase da comunidade ilegível: %s" % path)
		return
	var level := CustomLevelBuilder.build(data, available_assets(), false, rules.difficulty)
	# O tempo da fase vale como o do Normal; as outras dificuldades escalam.
	level.set_meta(&"time_limit", data.time_limit)
	await _begin_session(_configure_custom_campaign.bind(level, rules, path),
		start_community_level.bind(path, rules))


func _configure_custom_campaign(s: GameSession, level: Level, r: CampaignRules, path: String) -> void:
	s.level_instance = level
	s.rules = r
	s.level_completed.connect(_on_level_completed.bind(GameData.Game.SC2, path, r))
	s.game_over.connect(_on_game_over.bind(r))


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
		push_warning("Arquivos do jogo indisponíveis.")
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
	if rules == null:
		# Fase avulsa: os pontos seguem o número da fase no arquivo (000 = fase 1).
		var base := level_file.get_file().get_basename()
		r.level_number = base.to_int() + 1 if base.is_valid_int() else 1
	await _begin_session(_configure_original.bind(level, r, game, level_file),
		start_original_level.bind(game, level_file, rules))


func _configure_original(s: GameSession, level: Level, r: CampaignRules, game: int, level_file: String) -> void:
	s.level_instance = level
	s.rules = r
	s.level_completed.connect(_on_level_completed.bind(game, level_file, r))
	s.game_over.connect(_on_game_over.bind(r))


func _on_level_completed(level_score: int, game: int, level_file: String, rules: CampaignRules) -> void:
	var is_campaign := rules == campaign_rules and campaign_game >= 0
	var lines := PackedStringArray([
		"Presentes: %d/%d" % [rules.presents_collected, rules.presents_total],
		"Bônus de tempo: %d s" % int(rules.get_time_left()),
		"Pontos da fase: %d" % level_score,
		"Pontuação total: %d" % rules.total_score,
	])
	var screen = _result_screen(game)
	if screen is OriginalResultScreen:
		# finish_level já avançou level_index: o número da fase concluída é ele.
		var n := rules.level_number if rules.level_number > 0 else rules.level_index
		screen.tally = {"presents": rules.presents_collected,
			"presents_total": rules.presents_total, "present_value": CampaignRules.POINTS_PER_PRESENT * n,
			"seconds": int(rules.get_time_left()), "second_value": CampaignRules.POINTS_PER_SECOND_LEFT * n,
			"previous_total": rules.total_score - level_score,
			"presents_points": level_score - int(rules.get_time_left()) * CampaignRules.POINTS_PER_SECOND_LEFT * n}
		var lid := "%s:%s" % [GameData.GAME_IDS.get(game, "?"), level_file.get_file().get_basename()]
		var used := rules.elapsed
		var had_best := BestTimes.get_best(lid, rules.difficulty) >= 0.0
		# "Novo recorde" só quando bate um tempo anterior (a 1ª vez só registra).
		screen.tally["new_best"] = BestTimes.submit(lid, rules.difficulty, used) and had_best
		screen.tally["level_time"] = used
		screen.tally["best_time"] = BestTimes.get_best(lid, rules.difficulty)
		if rules.has_tiers():
			screen.tally["tiers"] = rules.tier_collected
			screen.tally["tier_totals"] = rules.tier_totals
			screen.tally["tier_values"] = CampaignRules.TIER_POINTS.map(func(v: int) -> int: return v * n)
	if is_campaign and rules.level_index >= campaign_steps.size():
		screen.title = "Campanha concluída!"
		screen.buttons = [[&"menu", "Voltar ao menu"]]
	elif is_campaign:
		screen.title = "Fase concluída!"
		var next_game: int = campaign_steps[rules.level_index][0]
		if next_game != game:
			screen.title = "Primeira aventura concluída! Agora: %s" % GameData.CAMPAIGN_TITLES[next_game]
		screen.buttons = [[&"next", "Próxima fase"], [&"menu", "Voltar ao menu"]]
	else:
		screen.title = "Fase concluída!"
		screen.buttons = [[&"again", "Jogar novamente"], [&"menu", "Voltar ao menu"]]
	screen.lines = lines
	if is_campaign and rules.level_index >= campaign_steps.size():
		_offer_highscore(screen, campaign_game, rules)
	screen.chosen.connect(_on_result_chosen.bind(game, level_file))
	add_child(screen)
	await ScreenFader.fade_in(0.2)


func _on_game_over(reason: StringName, rules: CampaignRules) -> void:
	var screen = _result_screen(_session_game())
	screen.title = "Fim de jogo"
	screen.lines = PackedStringArray(["O tempo acabou." if reason == &"time" else "Acabaram as vidas.",
		"Pontuação total: %d" % rules.total_score])
	var is_campaign := rules == campaign_rules
	screen.buttons = [[&"retry", "Recomeçar campanha" if is_campaign else "Tentar novamente"], [&"menu", "Voltar ao menu"]]
	if is_campaign:
		_offer_highscore(screen, campaign_game, rules)
	screen.chosen.connect(_on_game_over_chosen.bind(is_campaign, campaign_game, rules.difficulty))
	add_child(screen)
	await ScreenFader.fade_in(0.2)


## Tela de resultado: no visual do original quando há arquivos do jogo.
func _result_screen(game: int) -> Node:
	var assets := get_assets(game) if game >= 0 else null
	if assets:
		var o := OriginalResultScreen.new()
		o.assets = assets
		return o
	return ResultScreen.new()


## Jogo da partida atual (pela origem dos sons da fase), ou -1.
func _session_game() -> int:
	if session and session.level and session.level.sound_source is OriginalAssets:
		var id: String = (session.level.sound_source as OriginalAssets).game_id
		for g: int in GameData.GAME_IDS:
			if GameData.GAME_IDS[g] == id:
				return g
	return -1


## Campanhas terminadas (vencidas ou não) entram nos recordes se a pontuação
## couber no top 10; o nome é pedido na própria tela de resultado.
func _offer_highscore(screen: Node, game: int, rules: CampaignRules) -> void:
	var id: String = GameData.CAMPAIGN_IDS[game]
	if not Highscores.qualifies(id, rules.total_score):
		return
	screen.name_prompt = "Novo recorde! Digite seu nome:"
	screen.entered_name = Highscores.last_name
	screen.chosen.connect(func(_c: StringName) -> void:
		Highscores.add(id, String(screen.get(&"entered_name")), rules.total_score, rules.difficulty))


func _on_result_chosen(id: StringName, game: int, level_file: String) -> void:
	match id:
		&"next":
			_play_campaign_level()
		&"again":
			start_original_level(game, level_file)
		_:
			_back_to_menu_after_play()


func _on_game_over_chosen(id: StringName, is_campaign: bool, game: int, difficulty: int) -> void:
	if id == &"retry" and is_campaign:
		start_campaign(game, difficulty)
	elif id == &"retry":
		session.restart_requested.emit()
	else:
		_back_to_menu_after_play()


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
	_close_tools()
	if launcher:
		launcher.visible = false
	session = GameSession.new()
	session.name = "GameSession"
	configure.call(session)
	session.restart_requested.connect(restart)
	session.quit_requested.connect(_back_to_menu_after_play)
	add_child(session)
	await ScreenFader.fade_in(0.5)


## Fim de uma partida: fases avulsas escolhidas em "Arquivos dos jogos" voltam
## para lá; campanhas e o resto voltam ao menu principal.
func _back_to_menu_after_play() -> void:
	if campaign_game < 0 and _from_files:
		await ScreenFader.fade_out(0.3)
		await show_launcher()
		await ScreenFader.fade_in(0.3)
	else:
		await _back_to_main_menu()


func _close_session() -> void:
	if session and is_instance_valid(session):
		get_tree().paused = false
		session.queue_free()
		await session.tree_exited
	session = null


func quit_game() -> void:
	GameSettings.save_settings()
	get_tree().quit()
