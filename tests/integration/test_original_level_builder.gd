extends TestCase
## Caminho completo com um "jogo" sintético: xmas.xpk -> elementos -> fase ->
## malha .x -> Level jogável -> Papai Noel pousa na plataforma original.

const PATH := "user://test_original.xpk"
const XFormat := preload("res://tests/unit/test_x_format.gd")

const ELEMENTS := "ELEMENT\t\"Rectform FULL\"\r\nTYPE\tRECTFORM\r\nFILE\t\"gfx\\floor.x\"\r\nSCALING\t300\r\n\r\nELEMENT\t\"HAUS A\"\r\nTYPE\tDECO\r\nFILE\t\"gfx\\floor.x\"\r\nSCALING\t100\r\nROTATION\t90\r\n"

var assets: OriginalAssets


func before_each() -> void:
	var lvl := StreamPeerBuffer.new()
	lvl.put_u32(2)
	for rec: Array in [["Rectform FULL", Vector3(-1, 0, 0), 0], ["HAUS A", Vector3(20, 0, 5), 1]]:
		var n := (rec[0] as String).to_ascii_buffer()
		n.resize(32)
		lvl.put_data(n)
		var p: Vector3 = rec[1]
		for v in [p.x, p.y, p.z, 0.0, 0.0, 0.0]:
			lvl.put_float(v)
		lvl.put_u32(rec[2])
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_buffer(XpkArchive.build({
		"data\\elements.txt": ELEMENTS.to_ascii_buffer(),
		"gfx\\floor.x": XFormat.x_file_mszip(),
		"levels\\000.dat": lvl.data_array,
	}))
	f.close()
	var a := XpkArchive.new()
	a.open(PATH)
	assets = OriginalAssets.new(a, "sc1")


func after_each() -> void:
	DirAccess.remove_absolute(PATH)


func test_builds_level_with_transforms() -> void:
	var level := OriginalLevelBuilder.build(assets, "levels\\000.dat")
	assert_true(level != null, "fase montada")
	if level == null:
		return
	world.add_child(level)
	assert_eq(level.level_id, &"sc1:000", "identificador")
	var plat := level.get_node("Platforms").get_child(0) as StaticBody3D
	assert_true(plat != null, "plataforma sólida")
	assert_eq(plat.get_meta(&"original_element"), "Rectform FULL", "elemento registrado")
	var deco := level.get_node("Decoration").get_child(0) as MeshInstance3D
	assert_true(deco != null, "decoração sem colisão")
	assert_almost(deco.position.z, -5.0, 0.0001, "eixo Z convertido")
	# ROTATION 90 + 1 passo = 180°: no Godot o ângulo fica -180°.
	assert_true(deco.basis.orthonormalized().is_equal_approx(Basis(Vector3.UP, -PI)), "rotação convertida")
	assert_almost(deco.basis.get_scale().x, 1.0, 0.0001, "SCALING em %")
	assert_true(level.spawn_point != null, "ponto inicial")
	# O jogo sintético não tem texturas nem céu; qualquer outro aviso é erro.
	for w in assets.warnings:
		assert_true(w.begins_with("textura ausente") or w.contains("himmel"), "aviso inesperado: %s" % w)


func test_santa_lands_on_original_platform() -> void:
	var level := OriginalLevelBuilder.build(assets, "levels\\000.dat")
	world.add_child(level)
	var santa := add_santa(level.get_spawn_transform().origin)
	await seconds(1.5)
	assert_true(santa.is_on_floor(), "no chão")
	assert_almost(santa.global_position.y, 0.0, 0.05, "sobre a plataforma (escala 3 × 4 m)")
	assert_lt(level.kill_height, -5.0, "altura de queda abaixo da fase")


func test_campaign_skips_levels_without_exit() -> void:
	# A fase sintética não tem saída: não entra na campanha (como menu/cena final).
	assert_eq(Main.campaign_level_list(assets).size(), 0, "fase sem saída excluída")
	assert_false(assets.level_has_exit("levels\\000.dat"), "sem saída")


func test_missing_level_returns_null() -> void:
	assert_true(OriginalLevelBuilder.build(assets, "levels\\999.dat") == null, "fase inexistente")
	assert_gt(assets.warnings.size(), 0.0, "motivo registrado")


func test_launcher_lists_levels_and_plays() -> void:
	var gd_path := GameData.file_path
	GameData.file_path = "user://test_launcher_gamedata.cfg"
	GameData.clear_game_path(GameData.Game.SC2)  # independente da máquina
	assert_eq(GameData.set_game_path(GameData.Game.SC1, ProjectSettings.globalize_path(PATH)), OK, "configurado")
	var launcher := Launcher.new()
	world.add_child(launcher)
	var row: Dictionary = launcher._rows[GameData.Game.SC1]
	var levels: OptionButton = row["levels"]
	assert_eq(levels.item_count, 1, "uma fase listada")
	assert_false((row["play"] as Button).disabled, "botão Jogar ativo")
	assert_true((launcher._rows[GameData.Game.SC2]["play"] as Button).disabled, "SC2 sem arquivo: desativado")
	var got := []
	launcher.play_original_requested.connect(func(g: int, f: String) -> void: got.append([g, f]))
	(row["play"] as Button).pressed.emit()
	assert_eq(got, [[GameData.Game.SC1, "levels\\000.dat"]], "pedido de jogo emitido")
	GameData.clear_game_path(GameData.Game.SC1)
	DirAccess.remove_absolute(GameData.file_path)
	GameData.file_path = gd_path
	GameData.load_config()
