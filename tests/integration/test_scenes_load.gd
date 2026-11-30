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


func test_main_scene_shows_launcher() -> void:
	var main: Main = load("res://game/main.tscn").instantiate()
	world.add_child(main)
	await physics_frames(10)
	assert_true(main.launcher != null and main.launcher.visible, "tela inicial visível")
	main.queue_free()
	await physics_frames(2)
	ScreenFader.fade_in(0.0)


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
