extends TestCase
## Detecção automática dos arquivos dos jogos (xmas.xpk ao lado do executável).

const ROOT := "user://test_detect"
var _old_cfg := ""


func before_each() -> void:
	_old_cfg = GameData.file_path
	GameData.file_path = "user://test_detect_gamedata.cfg"
	for g: int in GameData.GAME_IDS:
		GameData.clear_game_path(g)
	_rm(ROOT)
	DirAccess.make_dir_recursive_absolute(ROOT.path_join("SC2 demo/Run"))
	DirAccess.make_dir_recursive_absolute(ROOT.path_join("vazia"))


func after_each() -> void:
	GameData.search_dirs = PackedStringArray()
	DirAccess.remove_absolute(GameData.file_path)
	GameData.file_path = _old_cfg
	GameData.load_config()
	GameData.auto_detect()
	_rm(ROOT)


static func _xpk(path: String, files: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(XpkArchive.build(files))
	f.close()


static func _rm(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub in DirAccess.get_directories_at(dir):
		_rm(dir.path_join(sub))
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


func _dirs() -> PackedStringArray:
	var base := ProjectSettings.globalize_path(ROOT)
	return PackedStringArray([base, base.path_join("vazia"), base.path_join("SC2 demo"), base.path_join("SC2 demo/Run")])


func test_finds_both_games_and_identifies_them() -> void:
	var base := ProjectSettings.globalize_path(ROOT)
	_xpk(base.path_join("xmas.xpk"), {"data\\elements.txt": "ELEMENT\t\"A\"\nTYPE\tRECTFORM\n".to_ascii_buffer(),
		"levels\\000.dat": PackedByteArray([0, 0, 0, 0])})
	_xpk(base.path_join("SC2 demo/Run/xmas.xpk"), {"data\\elements.txt": "ELEMENT\t\"B\"\nTYPE\tRECTFORM\n".to_ascii_buffer(),
		"levels\\000.lvl": PackedByteArray([0, 0, 0, 0])})
	GameData.search_dirs = _dirs()
	GameData.auto_detect()
	assert_eq(GameData.get_source(GameData.Game.SC1), GameData.Source.BESIDE_EXE, "SC1 ao lado do executável")
	assert_eq(GameData.get_game_path(GameData.Game.SC1), base.path_join("xmas.xpk"), "caminho do SC1")
	assert_eq(GameData.get_source(GameData.Game.SC2), GameData.Source.BESIDE_EXE, "SC2 na subpasta Run")
	assert_true(GameData.get_game_path(GameData.Game.SC2).ends_with("SC2 demo/Run/xmas.xpk"), "SC2 identificado pelo .lvl")
	assert_true(GameData.is_available(GameData.Game.SC1) and GameData.is_available(GameData.Game.SC2), "disponíveis")


func test_manual_choice_wins_and_invalid_files_are_ignored() -> void:
	var base := ProjectSettings.globalize_path(ROOT)
	_xpk(base.path_join("xmas.xpk"), {"data\\elements.txt": "ELEMENT\t\"A\"\n".to_ascii_buffer()})
	# Um xpk sem elements.txt (não é dos jogos) é ignorado.
	_xpk(base.path_join("vazia/xmas.xpk"), {"outro\\arquivo.txt": "x".to_ascii_buffer()})
	DirAccess.make_dir_recursive_absolute(ROOT.path_join("manual"))
	var manual := base.path_join("manual/xmas.xpk")
	_xpk(manual, {"data\\elements.txt": "ELEMENT\t\"M\"\n".to_ascii_buffer()})
	GameData.search_dirs = _dirs()
	GameData.auto_detect()
	assert_eq(GameData.get_game_path(GameData.Game.SC1), base.path_join("xmas.xpk"), "automático")
	assert_eq(GameData.get_source(GameData.Game.SC2), GameData.Source.NONE, "xpk inválido ignorado")
	assert_eq(GameData.set_game_path(GameData.Game.SC1, manual), OK, "escolha manual")
	assert_eq(GameData.get_source(GameData.Game.SC1), GameData.Source.MANUAL, "manual tem prioridade")
	assert_eq(GameData.get_game_path(GameData.Game.SC1), manual, "caminho manual")
	GameData.clear_game_path(GameData.Game.SC1)
	assert_eq(GameData.get_source(GameData.Game.SC1), GameData.Source.BESIDE_EXE, "removendo a escolha, volta o automático")


func test_manual_path_that_disappeared_falls_back() -> void:
	var base := ProjectSettings.globalize_path(ROOT)
	_xpk(base.path_join("xmas.xpk"), {"data\\elements.txt": "ELEMENT\t\"A\"\n".to_ascii_buffer()})
	var gone := base.path_join("vazia/sumiu.xpk")
	_xpk(gone, {"data\\elements.txt": "ELEMENT\t\"G\"\n".to_ascii_buffer()})
	assert_eq(GameData.set_game_path(GameData.Game.SC1, gone), OK, "escolhido")
	DirAccess.remove_absolute(gone)
	GameData.search_dirs = _dirs()
	GameData.auto_detect()
	assert_eq(GameData.get_source(GameData.Game.SC1), GameData.Source.BESIDE_EXE, "arquivo escolhido sumiu: usa o automático")
