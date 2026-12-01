extends TestCase
## Uma fase personalizada é jogável de ponta a ponta na GameSession real.


func test_play_custom_level_to_exit() -> void:
	var l := CustomLevel.create("Jogável")
	l.add_object("custom:floor", Vector3.ZERO, 0.0, 1.0, {"size": Vector3(30, 1, 30), "surface": 6})
	l.add_object("custom:present", Vector3(4, 0, 0))
	l.add_object("custom:exit", Vector3(10, 0.05, 0))  # rente ao chão, como o editor posiciona
	l.spawn_pos = Vector3(0, 0.2, 0)
	var s := GameSession.new()
	s.level_instance = CustomLevelBuilder.build(l, {})
	s.rules = CustomLevelBuilder.make_rules(l)
	world.add_child(s)
	await seconds(0.6)
	assert_true(s.player.is_on_floor(), "Papai Noel no chão da fase personalizada")
	var done := [false]
	s.level_completed.connect(func(_x: int) -> void: done[0] = true)
	var intent := PlayerIntent.new()
	s.player.scripted_intent = intent
	intent.move = Vector2(1, 0)
	await seconds(3.0)
	assert_eq(s.rules.presents_collected, 1, "pegou o presente no caminho")
	assert_true(done[0], "chegou à saída andando")


func test_sideways_input_walks_straight_with_auto_camera() -> void:
	# Regressão: com a câmera automática, andar para o lado virava um círculo.
	var l := CustomLevel.create("Aberta")
	l.add_object("custom:floor", Vector3.ZERO, 0.0, 1.0, {"size": Vector3(80, 1, 80), "surface": 6})
	l.spawn_pos = Vector3(0, 0.2, 0)
	var s := GameSession.new()
	s.level_instance = CustomLevelBuilder.build(l, {})
	world.add_child(s)
	await seconds(0.5)
	var was: bool = GameSettings.auto_camera
	GameSettings.auto_camera = true
	s.player.scripted_intent = PlayerIntent.new()
	var start := s.player.global_position
	s.player.scripted_intent.move = Vector2(1, 0)
	await seconds(2.5)
	GameSettings.auto_camera = was
	var d := s.player.global_position - start
	var travelled := Vector2(d.x, d.z).length()
	assert_gt(travelled, 10.0, "andou em linha reta (%.1f m em 2,5 s)" % travelled)


func test_rubber_block_bounces() -> void:
	var cat := EditorCatalog.build({})
	assert_true(cat.get_entry("custom:rubber") != null, "bloco de borracha na biblioteca")
	assert_eq(cat.get_entry("custom:rubber").category, "Objetos interativos", "categoria")
	var l := CustomLevel.create("Borracha")
	l.add_object("custom:floor", Vector3.ZERO, 0.0, 1.0, {"size": Vector3(30, 1, 30), "surface": 6})
	l.add_object("custom:rubber", Vector3(20, 0, 0), 0.0, 1.0, {"size": Vector3(3, 1, 3), "bounce": 0.8})
	l.spawn_pos = Vector3(0, 0.2, 0)
	var s := GameSession.new()
	s.level_instance = CustomLevelBuilder.build(l, {})
	s.rules = CustomLevelBuilder.make_rules(l)
	world.add_child(s)
	await seconds(0.5)
	s.player.scripted_intent = PlayerIntent.new()
	var rubber_top: float = (s.level.find_children("*", "SnowBlock", true, false).filter(
		func(n: Node) -> bool: return n.has_meta(&"bounce"))[0] as SnowBlock).get_top_y()
	var bounces := []
	s.player.bounced.connect(func(v: float) -> void: bounces.append(v))
	s.player.teleport(Transform3D(Basis.IDENTITY, Vector3(20, rubber_top + 6.0, 0)))
	var peak := -INF
	for i in 150:
		await physics_frames(1)
		if not bounces.is_empty():
			peak = maxf(peak, s.player.global_position.y - rubber_top)
	assert_false(bounces.is_empty(), "quicou na borracha")
	assert_gt(peak, 2.5, "subiu de volta (%.2f m)" % peak)
	assert_lt(peak, 6.0, "sem ganhar energia")
	# Salva e recarrega mantendo a elasticidade.
	var again := CustomLevel.from_dict(l.to_dict())
	assert_almost(float(again.objects[1]["props"]["bounce"]), 0.8, 0.001, "elasticidade salva")


func test_editor_enemy_behaviors_map_to_runtime() -> void:
	# Cada opção do editor tem um comportamento real (índices fixos: fases salvas).
	assert_eq(CustomLevelBuilder.BEHAVIOR_MAP.size(), EditorCatalog.BEHAVIORS.size(), "uma entrada por opção")
	assert_eq(CustomLevelBuilder.BEHAVIOR_MAP[1], OriginalEnemy.Behavior.PATROL)
	assert_eq(CustomLevelBuilder.BEHAVIOR_MAP[2], OriginalEnemy.Behavior.CHASER, "Perseguir o jogador")
	assert_eq(CustomLevelBuilder.BEHAVIOR_MAP[3], OriginalEnemy.Behavior.FLYER)
	assert_eq(CustomLevelBuilder.BEHAVIOR_MAP[4], OriginalEnemy.Behavior.SHUTTLE)
	assert_eq(CustomLevelBuilder.BEHAVIOR_MAP[5], OriginalEnemy.Behavior.HOPPER, "Pular de bloco em bloco")
	assert_eq(CustomLevelBuilder.BEHAVIOR_MAP[6], OriginalEnemy.Behavior.STATIC, "Parado")
