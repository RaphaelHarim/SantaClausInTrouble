extends Node
## Executor de testes. Uso (na raiz do projeto):
##   godot --headless --fixed-fps 60 res://tests/run_tests.tscn
## Opcional: --filtro=<texto> para rodar só arquivos/testes cujo nome contenha o texto
## (passado após "--", ex.: `... run_tests.tscn -- --filtro=movement`).
## Sai com código 0 se tudo passou, 1 se houve falha.

const TEST_DIRS := ["res://tests/unit", "res://tests/integration"]


func _ready() -> void:
	await get_tree().process_frame
	var filter := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--filtro="):
			filter = arg.trim_prefix("--filtro=")

	var total := 0
	var failed := 0
	var started := Time.get_ticks_msec()
	for dir in TEST_DIRS:
		for path in _collect(dir):
			var script: GDScript = load(path)
			for method in script.get_script_method_list():
				var name: String = method["name"]
				if not name.begins_with("test_"):
					continue
				if filter != "" and not (path.contains(filter) or name.contains(filter)):
					continue
				var test: TestCase = script.new()
				test.name = name
				add_child(test)
				test.world = Node3D.new()
				test.world.name = "World"
				test.add_child(test.world)
				await test.before_each()
				await test.call(name)
				await test.after_each()
				total += 1
				var label := "%s :: %s" % [path.get_file().get_basename(), name]
				if test.failures.is_empty():
					print("  ok    ", label)
				else:
					failed += 1
					print("  FALHA ", label)
					for f in test.failures:
						print("          - ", f)
				test.queue_free()
				await get_tree().process_frame

	var secs := (Time.get_ticks_msec() - started) / 1000.0
	print("")
	print("%d testes, %d falhas (%.1fs)" % [total, failed, secs])
	get_tree().quit(1 if failed > 0 or total == 0 else 0)


func _collect(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out.append_array(_collect(dir.path_join(sub)))
	out.sort()
	return out
