extends TestCase
## Física do Papai Noel simulada quadro a quadro com o motor real (Jolt).

var santa: Santa
var intent: PlayerIntent


func before_each() -> void:
	add_block(Vector3.ZERO, Vector3(60, 1, 60))


func _spawn(pos: Vector3 = Vector3(0, 0.05, 0)) -> void:
	santa = add_santa(pos)
	intent = santa.scripted_intent
	await seconds(0.25)


func test_lands_and_rests_on_floor() -> void:
	await _spawn(Vector3(0, 3, 0))
	await seconds(1.0)
	assert_true(santa.is_on_floor(), "no chão")
	assert_almost(santa.global_position.y, 0.0, 0.05, "pés na superfície")
	assert_eq(santa.state_machine.get_state_name(), &"Idle", "estado Idle")


func test_walk_reaches_walk_speed_without_overshoot() -> void:
	await _spawn()
	intent.move = Vector2(1, 0)
	var max_speed := 0.0
	for i in 72:
		await physics_frames(1)
		max_speed = maxf(max_speed, santa.get_horizontal_speed())
	assert_almost(santa.get_horizontal_speed(), santa.profile.walk_speed, 0.05, "velocidade de caminhada")
	assert_lt(max_speed, santa.profile.walk_speed + 0.02, "sem ultrapassar o limite")
	assert_gt(santa.velocity.x, 4.0, "direção +X")
	assert_eq(santa.state_machine.get_state_name(), &"Move", "estado Move")


func test_run_is_faster() -> void:
	await _spawn()
	intent.move = Vector2(1, 0)
	intent.run_held = true
	await seconds(1.2)
	assert_almost(santa.get_horizontal_speed(), santa.profile.run_speed, 0.05, "velocidade de corrida")
	assert_true(santa.is_running, "flag de corrida")


func test_analog_partial_tilt_scales_speed() -> void:
	await _spawn()
	intent.move = Vector2(0.5, 0)
	await seconds(1.0)
	assert_almost(santa.get_horizontal_speed(), santa.profile.walk_speed * 0.5, 0.1, "meia inclinação = meia velocidade")


func test_stops_when_input_released() -> void:
	await _spawn()
	intent.move = Vector2(1, 0)
	await seconds(1.0)
	intent.move = Vector2.ZERO
	await seconds(0.3)
	assert_lt(santa.get_horizontal_speed(), 0.01, "parou")
	assert_eq(santa.state_machine.get_state_name(), &"Idle", "voltou a Idle")


func test_full_jump_height() -> void:
	await _spawn()
	intent.jump_held = true
	var max_y := 0.0
	for i in 70:
		await physics_frames(1)
		max_y = maxf(max_y, santa.global_position.y)
	assert_almost(max_y, santa.profile.jump_height, 0.15, "altura do pulo completo")
	assert_true(santa.is_on_floor(), "voltou ao chão")


func test_short_hop_is_lower() -> void:
	await _spawn()
	intent.jump_held = true
	await physics_frames(1)
	intent.jump_held = false
	var max_y := 0.0
	for i in 60:
		await physics_frames(1)
		max_y = maxf(max_y, santa.global_position.y)
	assert_lt(max_y, santa.profile.jump_height * 0.6, "toque curto = pulo baixo")
	assert_gt(max_y, 0.4, "mas ainda pula")


func test_coyote_time_allows_late_jump() -> void:
	await _walk_off_edge_then_jump(3)
	assert_eq(santa.state_machine.get_state_name(), &"Jump", "pulou dentro do coyote time")
	assert_gt(santa.velocity.y, 5.0, "velocidade de pulo aplicada")


func test_no_jump_after_coyote_time() -> void:
	await _walk_off_edge_then_jump(15)
	assert_eq(santa.state_machine.get_state_name(), &"Fall", "não pula no ar após o coyote time")


func _walk_off_edge_then_jump(frames_after_edge: int) -> void:
	world.get_child(0).queue_free()  # remove o chão grande
	add_block(Vector3.ZERO, Vector3(4, 1, 4))
	await _spawn(Vector3(1.0, 0.05, 0))
	intent.move = Vector2(1, 0)
	for i in 120:
		await physics_frames(1)
		if not santa.is_on_floor():
			break
	await physics_frames(frames_after_edge)
	intent.jump_held = true
	await physics_frames(2)


func test_jump_buffer_triggers_on_landing() -> void:
	await _spawn(Vector3(0, 3, 0))
	santa.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 3, 0)))
	for i in 120:
		await physics_frames(1)
		if santa.global_position.y < 0.9:
			break
	assert_false(santa.is_on_floor(), "ainda no ar ao apertar")
	intent.jump_held = true
	var jumped := false
	for i in 20:
		await physics_frames(1)
		if santa.state_machine.is_in(&"Jump") and santa.velocity.y > 0.0:
			jumped = true
			break
	assert_true(jumped, "pulo guardado executado ao pousar")


func test_jump_buffer_expires() -> void:
	await _spawn()
	santa.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 6, 0)))
	for i in 120:
		await physics_frames(1)
		if santa.global_position.y < 5.5:
			break
	intent.jump_held = true
	var jumped := false
	for i in 60:
		await physics_frames(1)
		if santa.state_machine.is_in(&"Jump"):
			jumped = true
	assert_false(jumped, "aperto antigo demais não gera pulo")


func test_double_jump_disabled_by_default() -> void:
	await _spawn()
	intent.jump_held = true
	await seconds(0.3)
	intent.jump_held = false
	await physics_frames(2)
	intent.jump_held = true
	await physics_frames(2)
	assert_lt(santa.velocity.y, santa.profile.get_jump_velocity() * 0.6, "sem segundo impulso")


func test_double_jump_when_enabled() -> void:
	await _spawn()
	santa.profile = santa.profile.duplicate()
	santa.profile.double_jump_enabled = true
	var count := [0]
	santa.jumped.connect(func(is_double: bool) -> void: count[0] += 1 if is_double else 0)
	intent.jump_held = true
	await seconds(0.3)
	intent.jump_held = false
	await physics_frames(2)
	intent.jump_held = true
	await physics_frames(2)
	assert_eq(count[0], 1, "um pulo duplo")
	assert_gt(santa.velocity.y, santa.profile.get_double_jump_velocity() * 0.8, "impulso do pulo duplo")
	intent.jump_held = false
	await physics_frames(2)
	intent.jump_held = true
	await physics_frames(2)
	assert_eq(count[0], 1, "não há terceiro pulo")


func test_movement_is_camera_relative() -> void:
	await _spawn()
	var ref := Node3D.new()
	world.add_child(ref)
	ref.rotation.y = PI * 0.5
	santa.view_reference = ref
	intent.move = Vector2(0, -1)  # "para frente"
	await seconds(1.0)
	assert_lt(santa.velocity.x, -4.5, "frente da câmera girada 90° = -X")
	assert_almost(santa.velocity.z, 0.0, 0.1, "sem desvio lateral")


func test_wall_blocks_movement() -> void:
	add_block(Vector3(3, 3, 0), Vector3(1, 3, 6))
	await _spawn()
	intent.move = Vector2(1, 0)
	intent.run_held = true
	await seconds(2.0)
	assert_lt(santa.global_position.x, 2.5 - 0.38 + 0.03, "não atravessa a parede")


func test_can_walk_up_ramp() -> void:
	add_block(Vector3(7, 1.1, 0), Vector3(6.39, 0.5, 3), rad_to_deg(atan2(2.2, 6.0)))
	await _spawn(Vector3(2, 0.05, 0))
	intent.move = Vector2(1, 0)
	var max_y := 0.0
	for i in 150:
		await physics_frames(1)
		max_y = maxf(max_y, santa.global_position.y)
	assert_gt(max_y, 2.0, "subiu a rampa de 20°")


func test_skid_on_sharp_reverse() -> void:
	await _spawn()
	intent.move = Vector2(1, 0)
	intent.run_held = true
	await seconds(1.0)
	intent.move = Vector2(-1, 0)
	var skidded := false
	for i in 30:
		await physics_frames(1)
		skidded = skidded or santa.is_skidding
	assert_true(skidded, "derrapou ao inverter")
	await seconds(1.0)
	assert_lt(santa.velocity.x, -7.0, "depois corre na nova direção")


func test_landing_emits_signal_with_impact() -> void:
	await _spawn()
	var impacts: Array[float] = []
	santa.landed.connect(func(v: float) -> void: impacts.append(v))
	santa.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 4, 0)))
	await seconds(1.0)
	assert_eq(impacts.size(), 1, "um pouso")
	if impacts.size() == 1:
		assert_gt(impacts[0], 10.0, "velocidade de impacto registrada")


func test_teleport_resets_state() -> void:
	await _spawn()
	intent.move = Vector2(1, 0)
	await seconds(0.5)
	santa.teleport(Transform3D(Basis.IDENTITY, Vector3(5, 0.05, 5)))
	assert_eq(santa.velocity, Vector3.ZERO, "velocidade zerada")
	var p := santa.global_position
	assert_almost(Vector2(p.x, p.z).distance_to(Vector2(5, 5)), 0.0, 0.001, "posição horizontal")
	assert_almost(p.y, 0.0, 0.06, "encaixado no chão próximo")
	assert_true(santa.is_on_floor(), "contato com o chão atualizado na hora")


func test_teleport_into_air_has_no_coyote_time() -> void:
	await _spawn()
	santa.teleport(Transform3D(Basis.IDENTITY, Vector3(0, 8, 0)))
	assert_false(santa.is_on_floor(), "no ar imediatamente após teleporte")
	await physics_frames(1)
	assert_eq(santa.coyote_timer, 0.0, "sem coyote time herdado da posição antiga")
