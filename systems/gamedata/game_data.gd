extends Node
## Localiza os arquivos dos jogos originais NA MÁQUINA DO JOGADOR (autoload "GameData").
##
## O projeto não contém nenhum recurso dos jogos originais. O jogador indica
## o xmas.xpk (ou a pasta de instalação) de cada jogo; o caminho é salvo em
## user://gamedata.cfg e os arquivos são lidos em tempo de execução.

enum Game { SC1, SC2 }

const GAME_IDS := {Game.SC1: "sc1", Game.SC2: "sc2"}
const GAME_TITLES := {
	Game.SC1: "Santa Claus in Trouble (2002)",
	Game.SC2: "Santa Claus in Trouble... again! (2004)",
}
const DEFAULT_PATH := "user://gamedata.cfg"

signal data_changed(game: int)

var file_path := DEFAULT_PATH
var _paths := {}      # Game -> caminho do xmas.xpk
var _archives := {}   # Game -> XpkArchive aberto


func _ready() -> void:
	load_config()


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


func get_game_path(game: Game) -> String:
	return _paths.get(game, "")


func get_archive(game: Game) -> XpkArchive:
	if _archives.has(game):
		return _archives[game]
	if not _paths.has(game):
		return null
	var archive := XpkArchive.new()
	if archive.open(_paths[game]) != OK:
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
