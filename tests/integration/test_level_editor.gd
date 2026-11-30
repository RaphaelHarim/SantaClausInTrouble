extends TestCase
## Editor de fases: operações, desfazer/refazer, grupos, propriedades,
## salvar/abrir e testar (PLAY) voltando ao mesmo estado.

const DIR := "user://test_editor_levels"
var editor: LevelEditor


func before_each() -> void:
	LevelStore.directory = DIR
	editor = LevelEditor.new()
	editor.setup(null, {})
	world.add_child(editor)
	await physics_frames(2)


func after_each() -> void:
	get_tree().paused = false
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(f))
	LevelStore.directory = "user://levels"
	ScreenFader.fade_in(0.0)


func test_catalog_has_every_category_entry_type() -> void:
	var cat := editor.catalog
	for c in ["Plataformas", "Chão", "Paredes", "Pontes", "Rampas", "Obstáculos", "Armadilhas", "Colecionáveis", "Presentes", "Checkpoints", "Objetos interativos", "Decorações"]:
		assert_gt(cat.in_category(c).size(), 0.0, "categoria com objetos: %s" % c)
	assert_eq(cat.in_category("Inimigos (SC1)").size(), 0, "sem SC1 configurado, sem inimigos SC1")


func test_place_snaps_and_selects() -> void:
	var uid := editor.place("custom:block", Vector3(1.3, 0.1, -2.7))
	assert_gt(uid, 0.0, "colocado")
	assert_eq(editor.level.find(uid)["pos"], Vector3(1, 0, -3), "encaixado na grade")
	assert_eq(editor.selection, [uid] as Array[int], "selecionado após colocar")
	assert_true(editor.get_node_for(uid) is SnowBlock, "objeto visível na cena")
	assert_true(editor.dirty, "marcado como alterado")


func test_undo_redo() -> void:
	var uid := editor.place("custom:block", Vector3.ZERO)
	editor.move_selected(Vector3(2, 0, 0))
	assert_eq(editor.level.find(uid)["pos"], Vector3(2, 0, 0), "movido")
	editor.undo()
	assert_eq(editor.level.find(uid)["pos"], Vector3.ZERO, "desfeito")
	editor.undo()
	assert_true(editor.level.find(uid).is_empty(), "colocação desfeita")
	editor.redo()
	editor.redo()
	assert_eq(editor.level.find(uid)["pos"], Vector3(2, 0, 0), "refeito")


func test_duplicate_copy_paste_delete() -> void:
	var a := editor.place("custom:present", Vector3(0, 0, 0))
	editor.duplicate_selected()
	assert_eq(editor.level.objects.size(), 2, "duplicado")
	assert_false(editor.selection.has(a), "seleção passa para a cópia")
	editor.select([a])
	editor.copy_selected()
	editor.paste(Vector3(10, 0, 10))
	assert_eq(editor.level.objects.size(), 3, "colado")
	assert_eq(editor.level.find(editor.selection[0])["pos"], Vector3(10, 0, 10), "colado no ponto indicado")
	editor.delete_selected()
	assert_eq(editor.level.objects.size(), 2, "excluído")


func test_group_selects_together_and_rotates_around_center() -> void:
	var a := editor.place("custom:block", Vector3(-2, 0, 0))
	var b := editor.place("custom:block", Vector3(2, 0, 0))
	editor.select([a, b])
	editor.group_selected()
	editor.select([a])
	assert_eq(editor.selection.size(), 2, "clicar em um seleciona o grupo")
	editor.rotate_selected(90.0)
	var pa: Vector3 = editor.level.find(a)["pos"]
	assert_true(pa.is_equal_approx(Vector3(0, 0, 2)), "girou em volta do centro (%s)" % pa)
	assert_almost(float(editor.level.find(a)["yaw"]), 90.0, 0.001, "rotação própria")
	editor.ungroup_selected()
	editor.select([a])
	assert_eq(editor.selection.size(), 1, "desagrupado")


func test_scale_and_properties() -> void:
	var uid := editor.place("custom:mover", Vector3.ZERO)
	editor.scale_selected(2.0)
	assert_almost(float(editor.level.find(uid)["scale"]), 2.0, 0.001, "escala")
	editor.set_object_value(uid, "speed", 7.5)
	editor.set_object_value(uid, "offset", Vector3(0, 4, 0))
	var node := editor.get_node_for(uid) as OriginalMover
	assert_true(node != null, "plataforma móvel recriada")
	assert_almost(node.speed, 7.5, 0.001, "velocidade aplicada")
	assert_eq(node.point_b, Vector3(0, 4, 0), "destino aplicado")
	assert_eq(node.process_mode, Node.PROCESS_MODE_DISABLED, "congelada durante a edição")


func test_save_and_reopen() -> void:
	editor.place("custom:floor", Vector3.ZERO)
	editor.place("custom:exit", Vector3(5, 0, 0))
	editor.set_level_value("name", "Minha fase")
	assert_eq(editor.save(), OK, "salva")
	assert_false(editor.dirty, "sem alterações pendentes")
	var list := LevelStore.list()
	assert_eq(list.size(), 1, "aparece em Fases personalizadas")
	var back := LevelStore.load_level(list[0].path)
	assert_eq(back.name, "Minha fase", "nome")
	assert_eq(back.objects.size(), 2, "objetos")


func test_mouse_click_places_and_selects() -> void:
	editor.place_entry = editor.catalog.get_entry("custom:block")
	var center := get_viewport().get_visible_rect().size * 0.5
	var target := editor.cursor_point(center)
	_click(center)
	assert_eq(editor.level.objects.size(), 1, "clique colocou um bloco")
	assert_true((editor.level.objects[0]["pos"] as Vector3).is_equal_approx(target), "no ponto sob o cursor")
	editor.place_entry = null
	editor.select([])
	await physics_frames(2)
	_click(center)
	assert_eq(editor.selection.size(), 1, "clique no bloco seleciona")


func _click(pos: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = pos
		editor._unhandled_input(e)


func test_play_and_return_preserves_state() -> void:
	editor.place("custom:floor", Vector3(0, 0, 0))
	editor.level.spawn_pos = Vector3(0, 0.5, 0)
	var uid := editor.place("custom:present", Vector3(3, 0, 0))
	var cam := editor.camera.transform
	editor.test_play()
	await seconds(0.8)
	assert_true(editor.testing, "em teste")
	assert_true(editor._session.player.is_on_floor(), "Papai Noel jogando a fase criada")
	assert_false(editor.ui.visible, "painéis escondidos")
	await editor.end_test()
	assert_false(editor.testing, "voltou ao editor")
	assert_true(editor.ui.visible, "painéis de volta")
	assert_true(editor.camera.current, "câmera do editor ativa")
	assert_true(editor.camera.transform.is_equal_approx(cam), "câmera no mesmo lugar")
	assert_eq(editor.selection, [uid] as Array[int], "mesma seleção")
	assert_eq(editor.level.objects.size(), 2, "fase intacta")
	editor.undo()
	assert_eq(editor.level.objects.size(), 1, "histórico preservado")
