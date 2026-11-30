extends TestCase
## Sessão de jogo completa: spawn, queda no vazio, reaparecimento e pausa.

var session: GameSession


func before_each() -> void:
	session = GameSession.new()
	session.level_scene = load("res://levels/prototype/rooftops_prototype.tscn")
	world.add_child(session)
	await seconds(0.5)
	session.player.scripted_intent = PlayerIntent.new()


func after_each() -> void:
	get_tree().paused = false


func test_player_spawns_at_level_spawn() -> void:
	var spawn := session.level.get_spawn_transform().origin
	var p := session.player.global_position
	assert_almost(Vector2(p.x, p.z).distance_to(Vector2(spawn.x, spawn.z)), 0.0, 0.05, "posição horizontal do spawn")
	assert_true(session.player.is_on_floor(), "no chão")
	assert_true(session.camera_rig.camera.current, "câmera ativa")


func test_fall_into_void_respawns() -> void:
	var died := [0]
	var respawned := [0]
	var on_died := func(_p: Node3D, _c: StringName) -> void: died[0] += 1
	var on_resp := func(_p: Node3D) -> void: respawned[0] += 1
	Events.player_died.connect(on_died)
	Events.player_respawned.connect(on_resp)
	session.player.teleport(Transform3D(Basis.IDENTITY, Vector3(0, -5, -40)))
	await seconds(2.0)
	Events.player_died.disconnect(on_died)
	Events.player_respawned.disconnect(on_resp)
	assert_eq(died[0], 1, "uma morte por queda")
	assert_eq(respawned[0], 1, "um reaparecimento")
	var spawn := session.level.get_spawn_transform().origin
	assert_lt(session.player.global_position.distance_to(spawn), 0.6, "voltou ao início")
	assert_true(session.player.input_enabled, "controle devolvido")
	assert_false(ScreenFader.is_opaque(), "tela visível novamente")


func test_pause_and_resume() -> void:
	session.set_paused(true)
	assert_true(get_tree().paused, "árvore pausada")
	assert_true(session.pause_menu.visible, "menu visível")
	session.set_paused(false)
	assert_false(get_tree().paused, "retomado")
	assert_false(session.pause_menu.visible, "menu oculto")


func test_restart_signal_from_pause_menu() -> void:
	var asked := [false]
	session.restart_requested.connect(func() -> void: asked[0] = true)
	session.set_paused(true)
	session.pause_menu.restart_requested.emit()
	assert_true(asked[0], "pedido de reinício propagado")
	assert_false(get_tree().paused, "despausa ao reiniciar")

