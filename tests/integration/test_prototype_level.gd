extends TestCase
## Garante que a fase protótipo é COMPLETÁVEL com a física real: um "bot"
## percorre o caminho principal até a praça final apenas com entradas de
## controle (correr, andar, pular), sem teletransporte.

const LEVEL := "res://levels/prototype/rooftops_prototype.tscn"

var level: Level
var santa: Santa


func before_each() -> void:
	level = load(LEVEL).instantiate()
	world.add_child(level)


func test_level_has_spawn_and_kill_height() -> void:
	assert_true(level.spawn_point != null, "PlayerSpawn ligado")
	assert_lt(level.kill_height, level.get_spawn_transform().origin.y - 3.0, "altura de queda abaixo do início")


func test_main_route_is_completable() -> void:
	santa = add_santa(level.get_spawn_transform().origin)
	await seconds(0.3)
	# [direção (x, z do mundo), correr?, condição de pulo (eixo, limite), parar quando (eixo, limite)]
	var steps: Array[Dictionary] = [
		{"dir": Vector2(0, -1), "run": true, "jump": ["z<", -13.4]},   # B -> C
		{"dir": Vector2(0, -1), "run": true, "jump": ["z<", -19.4]},   # C -> D (sobe 1,2 m)
		{"dir": Vector2(0, -1), "run": false, "until": ["z<", -24.8]},
		{"dir": Vector2(1, 0), "run": false, "jump": ["x>", 11.5]},    # E -> chaminé 1
		{"dir": Vector2(1, 0), "run": false, "jump": ["x>", 15.5]},    # -> chaminé 2
		{"dir": Vector2(1, 0), "run": false, "jump": ["x>", 19.1]},    # -> chaminé 3
		{"dir": Vector2(1, 0), "run": false, "jump": ["x>", 22.6]},    # -> praça final
		{"dir": Vector2(1, 0), "run": false, "until": ["x>", 27.0]},
	]
	var intent := santa.scripted_intent
	for i in steps.size():
		var step := steps[i]
		intent.move = step["dir"]
		intent.run_held = step["run"]
		var done := false
		for frame in 600:
			await physics_frames(1)
			if santa.global_position.y < level.kill_height:
				failures.append("caiu no vazio na etapa %d em %s" % [i, santa.global_position])
				return
			if step.has("until") and _check(step["until"]):
				done = true
				break
			if step.has("jump") and santa.is_on_floor() and _check(step["jump"]):
				# Segura o botão até o ápice (pulo completo), como um jogador faria.
				intent.jump_held = true
				await physics_frames(2)
				for f in 60:
					await physics_frames(1)
					if santa.velocity.y <= 0.0:
						break
				intent.jump_held = false
				# Espera pousar
				for f in 240:
					await physics_frames(1)
					if santa.is_on_floor() or santa.global_position.y < level.kill_height:
						break
				done = santa.is_on_floor()
				break
		if not done:
			failures.append("etapa %d não concluída (pos %s)" % [i, santa.global_position])
			return
	var p := santa.global_position
	assert_gt(p.x, 25.0, "chegou à praça final (x)")
	assert_almost(p.y, 2.6, 0.1, "em cima da praça final (y)")


func _check(cond: Array) -> bool:
	var p := santa.global_position
	match cond[0]:
		"z<":
			return p.z < cond[1]
		"x>":
			return p.x > cond[1]
	return false
