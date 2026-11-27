extends TestCase
## Fórmulas do pulo derivadas de altura/tempo.


func test_jump_velocity_reaches_configured_height() -> void:
	var p := MovementProfile.new()
	var v := p.get_jump_velocity()
	var g := p.get_jump_gravity()
	assert_almost(v * v / (2.0 * g), p.jump_height, 0.0001, "altura analítica do pulo")
	assert_almost(v / g, p.jump_time_to_apex, 0.0001, "tempo até o ápice")


func test_double_jump_height() -> void:
	var p := MovementProfile.new()
	var v := p.get_double_jump_velocity()
	assert_almost(v * v / (2.0 * p.get_jump_gravity()), p.double_jump_height, 0.0001, "altura do pulo duplo")


func test_profile_resource_loads() -> void:
	var p := load("res://characters/santa/santa_movement.tres") as MovementProfile
	assert_true(p != null, "santa_movement.tres deve carregar como MovementProfile")
	assert_gt(p.run_speed, p.walk_speed, "correr deve ser mais rápido que andar")
