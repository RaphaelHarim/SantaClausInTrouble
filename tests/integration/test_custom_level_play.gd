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
