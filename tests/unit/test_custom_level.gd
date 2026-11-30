extends TestCase
## Formato .sclvl, armazenamento e montagem de fases personalizadas.

const DIR := "user://test_levels"


func before_each() -> void:
	LevelStore.directory = DIR
	_clear()


func after_each() -> void:
	_clear()
	LevelStore.directory = "user://levels"


func _clear() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(f))


func _sample() -> CustomLevel:
	var l := CustomLevel.create("Teste")
	l.add_object("custom:floor", Vector3.ZERO, 0.0, 1.0, {"size": Vector3(20, 1, 20), "surface": 6})
	l.add_object("custom:present", Vector3(3, 0, 0))
	l.add_object("custom:mover", Vector3(-4, 0.5, 0), 90.0, 1.0, {"offset": Vector3(0, 0, 6), "speed": 2.0, "mode": 1, "size": Vector3(3, 0.5, 3)})
	l.add_object("custom:exit", Vector3(8, 0.5, 0))
	l.spawn_pos = Vector3(0, 0.5, 0)
	return l


func test_json_roundtrip() -> void:
	var l := _sample()
	l.description = "Uma fase"
	l.difficulty = 2
	var back := CustomLevel.from_json(l.to_json())
	assert_true(back != null, "lida: %s" % CustomLevel.last_error)
	assert_eq(back.id, l.id, "id")
	assert_eq(back.objects.size(), 4, "objetos")
	assert_eq(back.difficulty, 2, "dificuldade")
	var mover := back.find(3)
	assert_eq(mover["props"]["offset"], Vector3(0, 0, 6), "vetor em propriedade")
	assert_almost(float(mover["yaw"]), 90.0, 0.001, "rotação")
	assert_eq(back.next_uid, 5, "próximo uid")


func test_rejects_invalid_files() -> void:
	assert_true(CustomLevel.from_json("isto não é json") == null, "texto inválido")
	assert_true(CustomLevel.from_json('{"format":"outro"}') == null, "formato errado")
	assert_true(CustomLevel.from_json('{"format":"sclvl","version":99}') == null, "versão futura")
	assert_true(CustomLevel.from_json('{"format":"sclvl","version":1,"spawn":{"pos":[0,0,0]},"objects":[{"uid":1,"type":"semdoispontos","pos":[0,0,0]}]}') == null, "tipo inválido")


func test_required_games() -> void:
	var l := _sample()
	assert_eq(l.required_games().size(), 0, "só objetos do projeto")
	l.add_object("sc1:TROLL", Vector3.ZERO)
	assert_eq(l.required_games(), PackedStringArray(["sc1"]), "exige SC1")


func test_store_operations() -> void:
	var l := _sample()
	assert_eq(LevelStore.save(l), OK, "salvar")
	var list := LevelStore.list()
	assert_eq(list.size(), 1, "listada")
	var path := list[0].path
	assert_eq(LevelStore.rename(path, "Nova"), OK, "renomear")
	assert_eq(LevelStore.load_level(path).name, "Nova", "nome alterado")
	var copy := LevelStore.duplicate_level(path)
	assert_true(copy != null and copy.id != l.id, "duplicada com novo id")
	assert_eq(LevelStore.list().size(), 2, "duas fases")
	var exported := DIR.path_join("exportada_externa")
	assert_eq(LevelStore.export_to(path, exported), OK, "exportar")
	var imported := LevelStore.import_from(exported + ".sclvl")
	assert_true(imported != null and imported.id != l.id, "importada sem sobrescrever")
	DirAccess.remove_absolute(exported + ".sclvl")
	assert_eq(LevelStore.delete(path), OK, "excluir")
	assert_eq(LevelStore.list().size(), 2, "restam duas")


func test_builder_creates_playable_level() -> void:
	var level := CustomLevelBuilder.build(_sample(), {})
	world.add_child(level)
	assert_eq(level.get_meta(&"present_count"), 1, "presentes contados")
	assert_true(level.spawn_point != null, "ponto inicial")
	var kinds := {}
	for n in level.get_node("Objects").get_children():
		kinds[n.get_class() if n.get_script() == null else n.get_script().get_global_name()] = true
	assert_true(kinds.has("OriginalMover"), "plataforma móvel")
	assert_true(kinds.has("OriginalPickup"), "presente")
	assert_true(kinds.has("OriginalPlatformTrigger"), "saída")
	var rules := CustomLevelBuilder.make_rules(_sample())
	assert_eq(rules.lives, 3, "regras da dificuldade")
