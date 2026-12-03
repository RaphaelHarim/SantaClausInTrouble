extends TestCase
## Fases "SC2 da comunidade" (tools/make_community_levels.py): campanha e
## exemplos editáveis.


func test_community_levels_are_valid() -> void:
	var files := Main.community_levels()
	assert_eq(files.size(), 6, "seis fases")
	for f in files:
		var l := CustomLevel.from_json(FileAccess.get_file_as_string(f))
		assert_true(l != null, "%s: %s" % [f, CustomLevel.last_error])
		if l == null:
			continue
		var tiers := [0, 0, 0]
		var exits := 0
		for o in l.objects:
			var t: String = o["type"]
			if t.begins_with("sc2:PRESENT "):
				tiers["ABC".find(t.right(1))] += 1
			elif t == "sc2:Plattform EXIT":
				exits += 1
		assert_eq(tiers, [60, 30, 10], "%s: 60 roxos, 30 amarelos, 10 coloridos" % l.name)
		assert_eq(exits, 1, "%s: uma saída" % l.name)
		assert_eq(l.required_games(), PackedStringArray(["sc2"]), "%s: só peças do SC2" % l.name)
		assert_eq(l.environment, "sc2", "%s: céu e sons do SC2" % l.name)


func test_install_examples_once() -> void:
	var dir := LevelStore.directory
	var rec := LevelStore.examples_record
	var total := Main.community_levels().size()
	LevelStore.directory = "user://test_examples_levels"
	LevelStore.examples_record = "user://test_examples_installed.cfg"
	DirAccess.remove_absolute(LevelStore.examples_record)
	LevelStore.ensure_dir()
	for f in DirAccess.get_files_at(LevelStore.directory):
		DirAccess.remove_absolute(LevelStore.directory.path_join(f))
	assert_eq(LevelStore.install_examples(), total, "instala todas")
	assert_eq(LevelStore.list().size(), total)
	assert_eq(LevelStore.install_examples(), 0, "não duplica")
	var first := LevelStore.list()[0]
	LevelStore.delete(first.path)
	assert_eq(LevelStore.install_examples(), 0, "apagada pelo jogador não volta")
	assert_eq(LevelStore.list().size(), total - 1)
	for f in DirAccess.get_files_at(LevelStore.directory):
		DirAccess.remove_absolute(LevelStore.directory.path_join(f))
	DirAccess.remove_absolute(LevelStore.directory)
	DirAccess.remove_absolute(LevelStore.examples_record)
	LevelStore.directory = dir
	LevelStore.examples_record = rec


func test_custom_present_tier() -> void:
	var p := CustomLevelBuilder.build_object({"type": "custom:present", "pos": Vector3.ZERO, "yaw": 0.0,
		"scale": 1.0, "uid": 1, "props": {"tier": 2}}, {}) as OriginalPickup
	assert_eq(p.tier, 2, "presente colorido")
	p.free()
