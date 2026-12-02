extends TestCase
## Fumaça: toda cena do projeto carrega e instancia sem erro.

const SKIP_DIRS := ["res://.godot", "res://tests", "res://addons", "res://scripts"]


func test_all_scenes_instantiate() -> void:
	var scenes := _find("res://")
	assert_gt(scenes.size(), 3, "cenas encontradas")
	for path in scenes:
		if path == "res://game/main.tscn":
			continue  # testado via GameSession (inicia transições globais)
		var packed := load(path) as PackedScene
		assert_true(packed != null, "carrega: %s" % path)
		if packed == null:
			continue
		var inst := packed.instantiate()
		assert_true(inst != null, "instancia: %s" % path)
		if inst:
			world.add_child(inst)
			await physics_frames(2)
			inst.queue_free()
	await physics_frames(2)


func _find(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if dir in SKIP_DIRS:
		return out
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".tscn"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out.append_array(_find(dir.path_join(sub)))
	return out


func test_all_scripts_compile() -> void:
	var scripts := _find_ext("res://", ".gd")
	assert_gt(scripts.size(), 20, "scripts encontrados")
	for path in scripts:
		var script := load(path) as GDScript
		assert_true(script != null and script.can_instantiate(), "script compila: %s" % path)


func test_main_scene_shows_main_menu_and_navigates() -> void:
	# Independente dos arquivos configurados nesta máquina: sem SC2.
	var gd_path := GameData.file_path
	GameData.file_path = "user://test_menu_gamedata.cfg"
	GameData.clear_game_path(GameData.Game.SC2)
	var main: Main = load("res://game/main.tscn").instantiate()
	world.add_child(main)
	await physics_frames(10)
	assert_true(main.main_menu != null and main.main_menu.is_inside_tree(), "menu principal visível")
	assert_true(main.launcher == null or not main.launcher.visible, "tela de arquivos escondida")
	# Sobreposições do menu
	for kind in ["settings", "credits", "scores"]:
		main.main_menu._show_overlay(kind)
		await physics_frames(2)
		assert_true(main.main_menu._overlay != null and main.main_menu._overlay.is_inside_tree(), "abre %s" % kind)
		main.main_menu._overlay.call(&"close")
		await physics_frames(2)
	# Campanha sem arquivos: explica em vez de falhar
	main.main_menu._on_campaign(GameData.Game.SC2)
	assert_true(main.main_menu._message.visible, "aviso de arquivos ausentes")
	main.main_menu._message.hide()
	main.main_menu._on_campaign(GameData.CAMPAIGN_BOTH)
	assert_true(main.main_menu._message.visible, "as duas aventuras pedem os dois jogos")
	main.main_menu._message.hide()
	# Arquivos dos jogos e volta
	main.main_menu.files_requested.emit()
	await seconds(0.8)
	assert_true(main.launcher != null and main.launcher.visible, "arquivos dos jogos")
	assert_true(main.main_menu == null, "menu liberado")
	main.launcher.quit_requested.emit()
	await seconds(1.0)
	assert_true(main.main_menu != null and main.main_menu.is_inside_tree(), "voltou ao menu")
	assert_false(main.launcher.visible, "arquivos escondidos")
	main.queue_free()
	await physics_frames(2)
	ScreenFader.fade_in(0.0)
	DirAccess.remove_absolute(GameData.file_path)
	GameData.file_path = gd_path
	GameData.load_config()


func _find_ext(dir: String, ext: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if dir == "res://.godot" or dir == "res://addons":
		return out
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(ext):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out.append_array(_find_ext(dir.path_join(sub), ext))
	return out


func test_result_screen_name_entry() -> void:
	var r := ResultScreen.new()
	r.title = "Campanha concluída!"
	r.name_prompt = "Novo recorde!"
	r.entered_name = "Rudolph"
	r.buttons = [[&"menu", "Voltar"]]
	var got := []
	r.chosen.connect(func(id: StringName) -> void: got.append([id, r.entered_name]))
	world.add_child(r)
	await physics_frames(2)
	r._name_edit.text = "Noel"
	r._name_edit.text_submitted.emit("Noel")
	assert_eq(got, [[&"menu", "Noel"]], "Enter confirma com o nome digitado")
