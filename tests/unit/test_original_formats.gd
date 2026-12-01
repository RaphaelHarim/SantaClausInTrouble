extends TestCase
## Leitores dos formatos originais com dados SINTÉTICOS (o repositório não
## contém arquivos dos jogos). A validação com o jogo real é feita na máquina
## do jogador pela ferramenta de inventário.

const PATH := "user://test_archive.xpk"

const ELEMENTS := "// comentário\r\nELEMENT\t\t\t\"TROLL\"\r\nTYPE\t\t\tENEMY\r\nFILE\t\t\t\"gfx\\winter_troll_000.ani\"\r\nSCALING\t\t\t1.4\r\nSPEED\t\t\t2.5\r\n\r\nELEMENT\t\t\t\"Rectform FULL\"\r\nTYPE\t\t\tRECTFORM\r\nFILE\t\t\t\"gfx\\platt_full.x\"\r\nSCALING\t\t\t100\r\nFRICTION\t\t0.3\r\nROTATION\t\t90\r\n"


func after_each() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func _level_bytes(records: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(records.size())
	for r: Array in records:
		var name := (r[0] as String).to_ascii_buffer()
		name.resize(32)
		b.put_data(name)
		for v: Vector3 in [r[1], r[2]]:
			b.put_float(v.x); b.put_float(v.y); b.put_float(v.z)
		b.put_u32(r[3])
	return b.data_array


func _write_archive(files: Dictionary) -> XpkArchive:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_buffer(XpkArchive.build(files, 1700000000))
	f.close()
	var a := XpkArchive.new()
	assert_eq(a.open(PATH), OK, "abrir xpk sintético")
	return a


func test_xpk_roundtrip() -> void:
	var a := _write_archive({
		"data\\elements.txt": ELEMENTS.to_ascii_buffer(),
		"levels\\000.dat": _level_bytes([["TROLL", Vector3(1, 2, 3), Vector3.ZERO, 1]]),
		"sfx\\jump01.wav": PackedByteArray([1, 2, 3, 4, 5]),
	})
	assert_eq(a.get_file_count(), 3, "3 arquivos")
	assert_true(a.has_file("SFX/JUMP01.WAV"), "busca sem diferenciar maiúsculas e com /")
	assert_eq(a.read_file("sfx\\jump01.wav"), PackedByteArray([1, 2, 3, 4, 5]), "conteúdo íntegro")
	assert_eq(a.list_files("levels"), PackedStringArray(["levels\\000.dat"]), "listar pasta")
	assert_eq(a.get_entries()[0].date, 1700000000, "data preservada")
	var inv := a.inventory()
	assert_eq(inv["folders"]["sfx"], 1, "inventário por pasta")


func test_xpk_rejects_garbage() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_buffer(PackedByteArray([255, 255, 255, 127, 0, 0, 0, 0, 9, 9]))
	f.close()
	assert_eq(XpkArchive.new().open(PATH), ERR_FILE_CORRUPT, "arquivo inválido recusado")


func test_xpk_rejects_truncated() -> void:
	var data := XpkArchive.build({"a.txt": "hello world".to_ascii_buffer()})
	data.resize(data.size() - 4)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()
	assert_eq(XpkArchive.new().open(PATH), ERR_FILE_CORRUPT, "arquivo truncado recusado")


func test_elements_parse() -> void:
	var defs := ElementDefinitions.parse(ELEMENTS)
	assert_eq(defs.elements.size(), 2, "2 elementos")
	assert_true(defs.warnings.is_empty(), "sem avisos: %s" % ", ".join(defs.warnings))
	var troll := defs.get_element("TROLL")
	assert_eq(troll.type, ElementDefinitions.Type.ENEMY, "tipo ENEMY")
	assert_eq(troll.file, "gfx\\winter_troll_000.ani", "arquivo do modelo")
	assert_almost(troll.get_scale(), 1.4, 0.0001, "inimigo com velocidade: escala absoluta")
	var plat := defs.get_element("Rectform FULL")
	assert_eq(plat.type, ElementDefinitions.Type.RECTFORM, "tipo RECTFORM")
	assert_almost(plat.get_scale(), 1.0, 0.0001, "escala em %")
	assert_almost(plat.friction, 0.3, 0.0001, "atrito")
	assert_almost(plat.rotation, 90.0, 0.0001, "rotação base")


func test_level_parse_and_validation() -> void:
	var bytes := _level_bytes([
		["Rectform FULL", Vector3(0, 0, 0), Vector3.ZERO, 0],
		["TROLL", Vector3(4, 1, -2), Vector3(4, 1, 6), 3],
		["NAO EXISTE", Vector3.ZERO, Vector3.ZERO, 0],
	])
	var lvl := OriginalLevel.parse(bytes)
	assert_true(lvl != null, "fase lida")
	assert_eq(lvl.placements.size(), 3, "3 objetos")
	var t := lvl.placements[1]
	assert_eq(t.element, "TROLL", "nome")
	assert_eq(t.pos_a, Vector3(4, 1, -2), "posição A")
	assert_eq(t.pos_b, Vector3(4, 1, 6), "posição B")
	assert_eq(t.rot_steps, 3, "rotação")
	assert_eq(OriginalLevel.to_godot(t.pos_a), Vector3(4, 1, 2), "conversão de eixo Z")
	var defs := ElementDefinitions.parse(ELEMENTS)
	assert_eq(lvl.missing_elements(defs), PackedStringArray(["NAO EXISTE"]), "elemento ausente detectado")


func test_level_rejects_truncated() -> void:
	var bytes := _level_bytes([["TROLL", Vector3.ZERO, Vector3.ZERO, 0]])
	bytes.resize(bytes.size() - 1)
	assert_true(OriginalLevel.parse(bytes) == null, "fase truncada recusada")


func test_game_data_locator() -> void:
	_write_archive({"data\\elements.txt": ELEMENTS.to_ascii_buffer(),
		"levels\\000.dat": _level_bytes([["TROLL", Vector3.ZERO, Vector3.ZERO, 0]])})
	var gd: Node = load("res://systems/gamedata/game_data.gd").new()
	gd.file_path = "user://test_gamedata.cfg"
	assert_eq(gd.set_game_path(0, ProjectSettings.globalize_path(PATH)), OK, "caminho aceito")
	assert_true(gd.is_available(0), "SC1 disponível")
	assert_false(gd.is_available(1), "SC2 não configurado")
	var report: String = gd.build_inventory_report(0)
	assert_true(report.contains("levels\\000.dat: 1 objetos"), "relatório inclui a fase")
	var other: Node = load("res://systems/gamedata/game_data.gd").new()
	other.file_path = "user://test_gamedata.cfg"
	other.load_config()
	assert_true(other.is_available(0), "caminho persistido")
	assert_eq(gd.set_game_path(1, "/caminho/inexistente"), ERR_FILE_NOT_FOUND, "caminho inválido recusado")
	gd.free()
	other.free()
	DirAccess.remove_absolute("user://test_gamedata.cfg")


func test_duplicate_element_merges_fields() -> void:
	var text := ELEMENTS + "ELEMENT\t\t\t\"TROLL\"\r\nSPEED\t\t\t4.0\r\n"
	var defs := ElementDefinitions.parse(text)
	assert_eq(defs.elements.size(), 2, "sem entrada nova")
	assert_eq(defs.duplicates, PackedStringArray(["TROLL"]), "duplicata registrada")
	var troll := defs.get_element("TROLL")
	assert_almost(troll.speed, 4.0, 0.0001, "campo repetido sobrescrito")
	assert_eq(troll.type, ElementDefinitions.Type.ENEMY, "demais campos preservados")


func test_effect_definition_parse() -> void:
	var p := OriginalEffect.parse("Emmision_Speed\t0.05\nFirst_Frame\t\t8\nStart_Color_ARGB\t128 255 0 0\nGravitation\t0 -1 2\n")
	assert_eq(p["Emmision_Speed"], "0.05", "valor com tab")
	assert_eq(p["First_Frame"], "8", "tabs repetidos")
	var c := OriginalEffect._argb(p["Start_Color_ARGB"])
	assert_almost(c.a, 128.0 / 255.0, 0.001, "alfa primeiro")
	assert_almost(c.r, 1.0, 0.001, "vermelho")
	assert_eq(OriginalEffect._vec(p["Gravitation"]), Vector3(0, -1, -2), "z invertido para o Godot")


func test_original_bitmap_font() -> void:
	var page := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	page.fill(Color(1, 0.8, 0.2))
	var def := "Number 2\nCharRange 65 66\nChar 0 65 0.0 0.0 0.0625 0.101563 0.0 0.5 0.1\nChar 0 66 0.0625 0.0 0.125 0.101563 0.1 0.5 0.0\n"
	var font := OriginalFont.build(def, func(_p: int) -> Image: return page)
	assert_true(font != null, "fonte montada")
	assert_eq(font.fixed_size, 52, "altura da célula (0,1016 × 512)")
	assert_true(font.has_char(65) and font.has_char(66), "glifos A e B")
	assert_gt(font.get_string_size("AB", HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x, 50.0, "avanço dos glifos")


static func _ico_8bpp() -> PackedByteArray:
	# Ícone 4×4, 8 bits, paleta de 2 cores (0 = vermelho, 1 = azul); máscara
	# AND deixa o pixel do canto (0, 0) transparente.
	var dib := StreamPeerBuffer.new()
	dib.put_u32(40); dib.put_32(4); dib.put_32(8); dib.put_u16(1); dib.put_u16(8)
	dib.put_u32(0); dib.put_u32(0); dib.put_32(0); dib.put_32(0); dib.put_u32(2); dib.put_u32(0)
	dib.put_data(PackedByteArray([0, 0, 255, 0, 255, 0, 0, 0]))  # BGRA: vermelho, azul
	for y in 4:  # de baixo para cima: linha de cima (y=3 na leitura) é a última
		dib.put_data(PackedByteArray([0, 1, 0, 0]) if y == 3 else PackedByteArray([0, 0, 0, 0]))
	for y in 4:
		dib.put_data(PackedByteArray([0x80, 0, 0, 0]) if y == 3 else PackedByteArray([0, 0, 0, 0]))
	var body := dib.data_array
	var ico := StreamPeerBuffer.new()
	ico.put_u16(0); ico.put_u16(1); ico.put_u16(1)
	ico.put_u8(4); ico.put_u8(4); ico.put_u8(0); ico.put_u8(0); ico.put_u16(1); ico.put_u16(8)
	ico.put_u32(body.size()); ico.put_u32(22)
	ico.put_data(body)
	return ico.data_array


func test_ico_reader() -> void:
	var img := IcoFile.load_largest(_ico_8bpp())
	assert_true(img != null, "ícone lido")
	assert_eq(img.get_size(), Vector2i(4, 4), "tamanho")
	assert_almost(img.get_pixel(0, 0).a, 0.0, 0.01, "máscara AND: transparente")
	assert_almost(img.get_pixel(1, 0).b, 1.0, 0.01, "linha de cima: azul (índice 1)")
	assert_almost(img.get_pixel(1, 3).r, 1.0, 0.01, "demais: vermelho (índice 0)")
	assert_true(IcoFile.load_largest(PackedByteArray([1, 2, 3])) == null, "lixo recusado")
