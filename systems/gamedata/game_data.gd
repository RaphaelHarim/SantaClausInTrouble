extends Node
## Localiza os arquivos dos jogos originais NA MÁQUINA DO JOGADOR (autoload "GameData").
##
## O projeto não contém nenhum recurso dos jogos originais. Os arquivos são
## lidos em tempo de execução, nesta ordem de prioridade:
##  1. o xmas.xpk escolhido pelo jogador ("Arquivos dos jogos"), salvo em
##     user://gamedata.cfg;
##  2. dados embutidos num build PESSOAL (res://gamedata/sc1|sc2/xmas.xpk) —
##     nunca presentes no repositório nem nos builds públicos;
##  3. um xmas.xpk ao lado do executável ou numa subpasta dele (ex.: o .exe
##     copiado para a pasta do jogo, ou subpastas "SC1", "SC2", "...\Run").
## O jogo de cada xmas.xpk encontrado automaticamente é identificado pelo
## conteúdo (fases .lvl / PHYSIC_BODY = SC2).

enum Game { SC1, SC2 }

const GAME_IDS := {Game.SC1: "sc1", Game.SC2: "sc2"}
const GAME_TITLES := {
	Game.SC1: "Santa Claus in Trouble (2002)",
	Game.SC2: "Santa Claus in Trouble... again! (2004)",
}
## Campanhas: as dos dois jogos e a unificada ("as duas aventuras": todas as
## fases do SC1 e depois todas as do SC2, numa só partida).
const CAMPAIGN_BOTH := 2
const CAMPAIGN_IDS := {Game.SC1: "sc1", Game.SC2: "sc2", CAMPAIGN_BOTH: "both"}
const CAMPAIGN_TITLES := {
	Game.SC1: "Santa Claus in Trouble (2002)",
	Game.SC2: "Santa Claus in Trouble... again! (2004)",
	CAMPAIGN_BOTH: "As duas aventuras (2002 + 2004)",
}
const DEFAULT_PATH := "user://gamedata.cfg"
## Dados embutidos num build pessoal (ver tools/build_personal.sh).
const EMBEDDED_DIR := "res://gamedata"

enum Source { NONE, MANUAL, EMBEDDED, BESIDE_EXE }
const SOURCE_NAMES := {Source.NONE: "", Source.MANUAL: "escolhido por você",
	Source.EMBEDDED: "embutido neste executável", Source.BESIDE_EXE: "encontrado ao lado do executável"}

signal data_changed(game: int)

var file_path := DEFAULT_PATH
var _paths := {}      # Game -> caminho do xmas.xpk escolhido pelo jogador
var _auto := {}       # Game -> [caminho, Source] encontrado automaticamente
var _archives := {}   # Game -> XpkArchive aberto
## Pastas onde procurar automaticamente (padrão: as do executável). Testes trocam.
var search_dirs: PackedStringArray = []


func _ready() -> void:
	load_config()
	auto_detect()


## Pastas padrão: a do executável, suas subpastas e "subpasta\Run" (estrutura
## da instalação da demo do SC2). Só num executável exportado: no editor, a
## pasta do binário do Godot não tem relação com o jogo.
static func default_search_dirs() -> PackedStringArray:
	var out: PackedStringArray = []
	if not OS.has_feature("template"):
		return out
	var base := OS.get_executable_path().get_base_dir()
	out.append(base)
	for sub in DirAccess.get_directories_at(base):
		out.append(base.path_join(sub))
		out.append(base.path_join(sub).path_join("Run"))
	return out


## Procura dados embutidos e xmas.xpk nas pastas de busca, para os jogos que
## o jogador não escolheu manualmente.
func auto_detect() -> void:
	_auto.clear()
	for game: int in GAME_IDS:
		var embedded := EMBEDDED_DIR.path_join(GAME_IDS[game]).path_join("xmas.xpk")
		if FileAccess.file_exists(embedded) and _valid_archive(embedded):
			_auto[game] = [embedded, Source.EMBEDDED]
	var dirs := search_dirs if not search_dirs.is_empty() else default_search_dirs()
	for dir in dirs:
		var xpk := resolve_xpk(dir)
		if xpk == "" or not _valid_archive(xpk):
			continue
		var archive := XpkArchive.new()
		archive.open(xpk)
		var game := detect_game(archive)
		if not _auto.has(game):
			_auto[game] = [xpk, Source.BESIDE_EXE]


## SC1 ou SC2 pelo conteúdo do arquivo.
static func detect_game(archive: XpkArchive) -> Game:
	for f in archive.list_files("levels"):
		if f.get_extension().to_lower() == "lvl":
			return Game.SC2
	if archive.read_text("data\\elements.txt").contains("PHYSIC_BODY"):
		return Game.SC2
	return Game.SC1


static func _valid_archive(xpk: String) -> bool:
	var archive := XpkArchive.new()
	return archive.open(xpk) == OK and archive.has_file("data\\elements.txt")


## De onde vêm os arquivos do jogo (para mostrar na interface).
func get_source(game: Game) -> Source:
	if _paths.has(game) and FileAccess.file_exists(_paths[game]):
		return Source.MANUAL
	if _auto.has(game):
		return _auto[game][1]
	return Source.NONE


## Aceita o caminho do xmas.xpk ou da pasta de instalação. Valida antes de salvar.
func set_game_path(game: Game, path: String) -> Error:
	var xpk := resolve_xpk(path)
	if xpk == "":
		return ERR_FILE_NOT_FOUND
	var archive := XpkArchive.new()
	var err := archive.open(xpk)
	if err != OK:
		return err
	if not archive.has_file("data\\elements.txt"):
		return ERR_INVALID_DATA
	_paths[game] = xpk
	_archives[game] = archive
	save_config()
	data_changed.emit(game)
	return OK


func clear_game_path(game: Game) -> void:
	_paths.erase(game)
	_archives.erase(game)
	save_config()
	data_changed.emit(game)


func is_available(game: Game) -> bool:
	return get_archive(game) != null


## Caminho em uso: o escolhido pelo jogador (se ainda existir) ou o encontrado
## automaticamente.
func get_game_path(game: Game) -> String:
	match get_source(game):
		Source.MANUAL:
			return _paths[game]
		Source.EMBEDDED, Source.BESIDE_EXE:
			return _auto[game][0]
	return ""


func get_archive(game: Game) -> XpkArchive:
	var path := get_game_path(game)
	if path == "":
		_archives.erase(game)
		return null
	if _archives.has(game) and (_archives[game] as XpkArchive).path == path:
		return _archives[game]
	var archive := XpkArchive.new()
	if archive.open(path) != OK:
		return null
	_archives[game] = archive
	return archive


static func resolve_xpk(path: String) -> String:
	if path.get_extension().to_lower() == "xpk" and FileAccess.file_exists(path):
		return path
	if DirAccess.dir_exists_absolute(path):
		for candidate in ["xmas.xpk", "XMAS.XPK", "Xmas.xpk"]:
			var p := path.path_join(candidate)
			if FileAccess.file_exists(p):
				return p
	return ""


func load_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(file_path) != OK:
		return
	for game: int in GAME_IDS:
		var p: Variant = cfg.get_value("paths", GAME_IDS[game], "")
		if typeof(p) == TYPE_STRING and p != "":
			_paths[game] = p


func save_config() -> Error:
	var cfg := ConfigFile.new()
	for game: int in _paths:
		cfg.set_value("paths", GAME_IDS[game], _paths[game])
	return cfg.save(file_path)


## Relatório de inventário (texto) de um jogo, gerado na máquina do jogador.
func build_inventory_report(game: Game) -> String:
	var archive := get_archive(game)
	if archive == null:
		return "%s: arquivos do jogo não configurados." % GAME_TITLES[game]
	var inv := archive.inventory()
	var lines: PackedStringArray = ["# Inventário — %s" % GAME_TITLES[game], "Arquivo: %s" % archive.path,
		"Arquivos internos: %d (%.1f MB)" % [inv["files"], inv["bytes"] / 1048576.0], "", "## Por pasta"]
	for k: String in inv["folders"]:
		lines.append("- %s: %d" % [k, inv["folders"][k]])
	lines.append("")
	lines.append("## Por extensão")
	for k: String in inv["extensions"]:
		lines.append("- .%s: %d" % [k, inv["extensions"][k]])
	var defs := ElementDefinitions.parse(archive.read_text("data\\elements.txt"))
	lines.append("")
	lines.append("## Elementos (%d)%s" % [defs.elements.size(), " — sintaxe do SC2" if defs.format == 2 else ""])
	var by_type := defs.count_by_type()
	for t: String in by_type:
		lines.append("- %s: %d" % [t, by_type[t]])
	lines.append("")
	lines.append("## Fases")
	for name in archive.list_files("levels"):
		var lvl := OriginalLevel.parse_file(name, archive.read_file(name), defs)
		if lvl == null:
			lines.append("- %s: formato não reconhecido" % name)
		else:
			var missing := lvl.missing_elements(defs)
			lines.append("- %s: %d objetos%s" % [name, lvl.placements.size(),
				"" if missing.is_empty() else " (elementos ausentes: %s)" % ", ".join(missing)])
	return "\n".join(lines)
