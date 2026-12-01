extends TestCase
## Jogabilidade dos elementos originais com um "jogo" sintético (elements.txt,
## malhas .x e fase gerados aqui) rodando na GameSession real.

const PATH := "user://test_gameplay.xpk"
const XFormat := preload("res://tests/unit/test_x_format.gd")

## Malha sintética: quadrado de x ∈ [-1, 3], z ∈ [-2, 2] (antes da escala).
const ELEMENTS := """
ELEMENT	"FLOOR"
TYPE	RECTFORM
FILE	"gfx\\q.x"
SCALING	1000

ELEMENT	"ICE"
TYPE	RECTFORM
FILE	"gfx\\q.x"
SCALING	1000
FRICTION	1.0

ELEMENT	"PRESENT A"
TYPE	BONUS
FILE	"gfx\\q.x"
RADIUS	1.0
SCALING	10

ELEMENT	"SAVEPOINT"
TYPE	SAVEPOINT
FILE	"gfx\\q.x"
RADIUS	1.0
SCALING	0.1

ELEMENT	"EXTRA LIFE"
TYPE	EXTRALIFE
FILE	"gfx\\q.x"
RADIUS	1.0
SCALING	10

ELEMENT	"JUMPER"
TYPE	JUMPER
FILE	"gfx\\q.x"
SCALING	100

ELEMENT	"Plattform EXIT"
TYPE	EXIT
FILE	"gfx\\q.x"
SCALING	100

ELEMENT	"TROLL"
TYPE	ENEMY
FILE	"gfx\\q.x"
RADIUS	1.6
SPEED	1.9
SCALING	0.1

ELEMENT	"SCHNEEMANN"
TYPE	ENEMY
FILE	"gfx\\q.x"
RADIUS	1.6
SPEED	2.0
JUMPHEIGHT	4.0
SCALING	0.1

ELEMENT	"RABE ELEVATOR"
TYPE	ELEVATORENEMY
FILE	"gfx\\q.x"
RADIUS	1.0
SPEED	4.0
SCALING	0.1

ELEMENT	"Mover LARGE"
TYPE	MOVER
FILE	"gfx\\q.x"
SCALING	100
SPEED	3.3
"""

var session: GameSession


## [nome, pos_a (DirectX), pos_b] -> fase; o chão grande fica sempre em (0,0,0).
func _start(objects: Array, difficulty: CampaignRules.Difficulty = CampaignRules.Difficulty.NORMAL) -> void:
	var lvl := StreamPeerBuffer.new()
	var all := [["FLOOR", Vector3.ZERO, Vector3.ZERO]] + objects
	lvl.put_u32(all.size())
	for o: Array in all:
		var n := (o[0] as String).to_ascii_buffer()
		n.resize(32)
		lvl.put_data(n)
		for v: Vector3 in [o[1], o[2]]:
			lvl.put_float(v.x); lvl.put_float(v.y); lvl.put_float(v.z)
		lvl.put_u32(0)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_buffer(XpkArchive.build({"data\\elements.txt": ELEMENTS.to_ascii_buffer(),
		"gfx\\q.x": XFormat.x_file_bin(), "levels\\000.dat": lvl.data_array}))
	f.close()
	var a := XpkArchive.new()
	a.open(PATH)
	var level := OriginalLevelBuilder.build(OriginalAssets.new(a, "sc1"), "levels\\000.dat")
	session = GameSession.new()
	session.level_instance = level
	session.rules = CampaignRules.new(difficulty)
	world.add_child(session)
	await seconds(0.6)
	session.player.scripted_intent = PlayerIntent.new()


var _classic_was := true


func before_each() -> void:
	# Estes testes andam em direções do mundo: controle moderno (relativo à câmera).
	_classic_was = GameSettings.classic_controls
	GameSettings.classic_controls = false


func after_each() -> void:
	GameSettings.classic_controls = _classic_was
	DirAccess.remove_absolute(PATH)
	ScreenFader.fade_in(0.0)


func _place_player(p: Vector3) -> void:
	session.player.teleport(Transform3D(Basis.IDENTITY, p))


func _find(kind_class: Variant) -> Node:
	for g in session.level.get_children():
		for c in g.get_children():
			if is_instance_of(c, kind_class):
				return c
	return null


func test_present_count_and_collection() -> void:
	await _start([["PRESENT A", Vector3(6, 0, 0), Vector3.ZERO], ["PRESENT A", Vector3(12, 0, 0), Vector3.ZERO]])
	assert_eq(session.rules.presents_total, 2, "presentes contados na fase")
	_place_player(Vector3(6, 0.05, 0))
	await seconds(0.3)
	assert_eq(session.rules.presents_collected, 1, "um presente coletado")
	_place_player(Vector3(6, 0.05, 0))
	await seconds(0.3)
	assert_eq(session.rules.presents_collected, 1, "presente consumido não conta de novo")


func test_exit_completes_level_with_score() -> void:
	await _start([["Plattform EXIT", Vector3(10, 0.5, 0), Vector3.ZERO]])
	var got := [-1]
	session.level_completed.connect(func(s: int) -> void: got[0] = s)
	_place_player(Vector3(11, 1.0, 0))
	await seconds(0.6)
	assert_true(session.finished, "fase concluída")
	assert_gt(got[0], 800.0, "pontuação com bônus de tempo")


func test_hard_requires_all_presents_to_exit() -> void:
	await _start([["Plattform EXIT", Vector3(10, 0.5, 0), Vector3.ZERO], ["PRESENT A", Vector3(-5, 0, 0), Vector3.ZERO]],
		CampaignRules.Difficulty.HARD)
	_place_player(Vector3(11, 1.0, 0))
	await seconds(0.6)
	assert_false(session.finished, "saída recusada sem todos os presentes")
	_place_player(Vector3(-5, 0.05, 0))
	await seconds(0.3)
	_place_player(Vector3(11, 1.0, 0))
	await seconds(0.6)
	assert_true(session.finished, "saída liberada")


func test_enemy_touch_costs_life_and_respawns() -> void:
	await _start([["TROLL", Vector3(8, 0, 0), Vector3.ZERO]])
	var enemy := _find(OriginalEnemy) as OriginalEnemy
	_place_player(enemy.global_position + Vector3.UP * 0.1)
	await seconds(1.2)
	assert_eq(session.rules.lives, 2, "perdeu uma vida")
	assert_lt(session.player.global_position.distance_to(Vector3(0, 0, 0)), 1.2, "voltou ao início")


func test_game_over_on_last_life() -> void:
	await _start([], CampaignRules.Difficulty.VERY_HARD)
	var over := [&""]
	session.game_over.connect(func(r: StringName) -> void: over[0] = r)
	_place_player(Vector3(0, -40, 0))
	await seconds(1.0)
	assert_eq(over[0], &"lives", "fim de jogo por vidas")


func test_savepoint_sets_respawn() -> void:
	await _start([["SAVEPOINT", Vector3(15, 0, 4), Vector3.ZERO]])
	_place_player(Vector3(15, 0.05, -4))
	await seconds(0.3)
	_place_player(Vector3(0, -40, 0))
	await seconds(1.2)
	var p := session.player.global_position
	assert_lt(Vector2(p.x, p.z).distance_to(Vector2(15, -4)), 0.6, "reaparece no savepoint")
	assert_eq(session.rules.lives, 2, "a queda custou uma vida")


func test_savepoint_disabled_on_hard() -> void:
	await _start([["SAVEPOINT", Vector3(15, 0, 4), Vector3.ZERO]], CampaignRules.Difficulty.HARD)
	_place_player(Vector3(15, 0.05, -4))
	await seconds(0.3)
	var sp := _find(OriginalPickup) as OriginalPickup
	assert_false(sp.consumed, "savepoint não é usado no difícil")


func test_jumper_launches_high() -> void:
	await _start([["JUMPER", Vector3(10, 0.5, 0), Vector3.ZERO]])
	_place_player(Vector3(11, 1.0, 0))
	var max_y := 0.0
	for i in 120:
		await physics_frames(1)
		max_y = maxf(max_y, session.player.global_position.y)
	assert_gt(max_y, 6.5, "trampolim lança bem acima do pulo normal (3,4 m)")


func test_mover_round_trip_on_step() -> void:
	await _start([["Mover LARGE", Vector3(-6, 0.5, -10), Vector3(-6, 0.5, -16)]])
	var mover := _find(OriginalMover) as OriginalMover
	assert_false(mover.is_moving(), "parado até alguém subir")
	_place_player(mover.global_position + Vector3.UP * 0.5)
	await seconds(0.8)
	assert_true(mover.is_moving(), "ativado ao pisar")
	assert_gt(mover.global_position.distance_to(Vector3(-6, 0.5, 10)), 0.3, "saiu de A")
	# Quem continua em cima reativa o mover (como no ReverseSanta): desce dele.
	_place_player(Vector3(5, 0.05, 0))
	await seconds(4.5)
	assert_false(mover.is_moving(), "parou após ida e volta")
	assert_lt(mover.global_position.distance_to(Vector3(-6, 0.5, 10)), 0.05, "voltou a A")


func test_troll_patrol_stays_on_ground() -> void:
	await _start([["TROLL", Vector3(20, 0, 0), Vector3.ZERO]])
	var enemy := _find(OriginalEnemy) as OriginalEnemy
	var start := enemy.global_position
	await seconds(8.0)
	var p := enemy.global_position
	assert_gt(p.distance_to(start), 0.5, "patrulhou")
	assert_true(p.x > -10.0 and p.x < 30.0 and absf(p.z) < 20.0, "continua sobre o chão (%s)" % p)


func test_troll_grunts_on_steps() -> void:
	await _start([["TROLL", Vector3(20, 0, 0), Vector3.ZERO]])
	var enemy := _find(OriginalEnemy) as OriginalEnemy
	assert_eq(enemy.behavior, OriginalEnemy.Behavior.PATROL, "troll anda de bloco em bloco")
	assert_true(enemy.event_sounds, "sons ligados aos passos (SC1)")
	assert_true(String(enemy.sound_paths[0]).contains("goblin"), "grunhido do troll")
	assert_almost(enemy.sound_chance, 0.375, 0.001, "3 em 8 por bloco, como no executável")
	enemy.sound_chance = 1.0
	await seconds(4.0)
	assert_gt(enemy.sound_events, 0, "grunhiu ao andar")


func test_snowman_hops_with_sound() -> void:
	await _start([["SCHNEEMANN", Vector3(20, 0, 0), Vector3.ZERO]])
	var enemy := _find(OriginalEnemy) as OriginalEnemy
	assert_eq(enemy.behavior, OriginalEnemy.Behavior.HOPPER, "boneco de neve pula")
	assert_true(String(enemy.sound_paths[0]).contains("snow01"), "som de neve")
	var ground := 0.0  # o chão sintético fica em y = 0
	var peak := ground
	var landings := 0
	var start := enemy.global_position
	for i in 240:
		await physics_frames(1)
		peak = maxf(peak, enemy.global_position.y)
		if absf(enemy.global_position.y - ground) < 0.05:
			landings += 1
	assert_gt(peak - ground, 2.5, "salto alto (JUMPHEIGHT 4): %.2f m" % (peak - ground))
	assert_gt(landings, 0, "volta ao chão entre os saltos")
	assert_gt(enemy.sound_events, 1, "snow01 a cada salto")
	var moved := enemy.global_position - start
	assert_gt(Vector2(moved.x, moved.z).length(), 2.0, "saiu do lugar")


func test_raven_caws_at_route_ends() -> void:
	await _start([["RABE ELEVATOR", Vector3(0, 3, 10), Vector3(0, 3, 16)]])
	var enemy := _find(OriginalEnemy) as OriginalEnemy
	assert_eq(enemy.behavior, OriginalEnemy.Behavior.SHUTTLE)
	assert_true(String(enemy.sound_paths[0]).contains("crow"), "grasnado do corvo")
	enemy.sound_chance = 1.0
	await seconds(4.0)
	assert_gt(enemy.sound_events, 0, "grasnou na ponta do trajeto")


func test_ice_slides_further() -> void:
	var distances: Array[float] = []
	for floor_name in ["FLOOR", "ICE"]:
		await _start([[floor_name, Vector3(0, 0.2, 0), Vector3.ZERO]])
		var intent := session.player.scripted_intent
		_place_player(Vector3(0, 0.4, 0))
		await seconds(0.4)
		intent.move = Vector2(1, 0)
		await seconds(1.0)
		intent.move = Vector2.ZERO
		var p0 := session.player.global_position
		await seconds(1.5)
		var d := session.player.global_position - p0
		distances.append(Vector2(d.x, d.z).length())
		session.queue_free()
		await physics_frames(2)
	# Original: frenagem 5 + atrito 10 no chão normal, 5 + 1 no gelo (2,5×).
	assert_gt(distances[1], distances[0] * 2.0, "desliza no gelo (%.2f vs %.2f m)" % [distances[1], distances[0]])


func test_classic_controls_and_camera() -> void:
	GameSettings.classic_controls = true
	await _start([])
	var santa := session.player
	var rig := session.camera_rig
	assert_true(santa.uses_tank_controls(), "controle clássico nas fases originais")
	assert_true(rig.classic, "câmera clássica")
	assert_almost(rig.camera.fov, CameraRig.CLASSIC_FOV_DEG, 0.01, "campo de visão 0,9 rad")
	var intent := santa.scripted_intent
	_place_player(Vector3(0, 0.05, 0))
	await seconds(0.3)
	var yaw0 := santa.facing_yaw
	# Esquerda gira no lugar (110°/s, com aceleração de 3000°/s²).
	intent.move = Vector2(-1, 0)
	await seconds(1.0)
	intent.move = Vector2.ZERO
	var turned := rad_to_deg(angle_difference(yaw0, santa.facing_yaw))
	assert_gt(turned, 95.0, "girou para a esquerda (%.1f°)" % turned)
	assert_lt(turned, 115.0, "no máximo 110°/s (%.1f°)" % turned)
	assert_lt(Vector2(santa.velocity.x, santa.velocity.z).length(), 0.5, "girar não anda")
	await seconds(1.2)
	assert_lt(absf(angle_difference(rig.yaw, santa.facing_yaw)), 0.05, "câmera foi para trás do Papai Noel")
	# Frente anda para onde ele olha, a 5 m/s.
	var p0 := santa.global_position
	intent.move = Vector2(0, -1)
	await seconds(1.0)
	intent.move = Vector2.ZERO
	var d := santa.global_position - p0
	var fwd := Vector3(0, 0, -1).rotated(Vector3.UP, santa.facing_yaw)
	assert_gt(d.dot(fwd), 4.0, "andou para a frente (%.2f m)" % d.dot(fwd))
	assert_lt(Vector2(d.x, d.z).length(), 5.2, "velocidade máxima 5 m/s")
	# Pulo do original: 2,25 m; a câmera inclina no ar.
	await seconds(0.6)
	var y0 := santa.global_position.y
	var peak := y0
	intent.jump_held = true
	for i in 50:
		await physics_frames(1)
		peak = maxf(peak, santa.global_position.y)
	intent.jump_held = false
	assert_almost(peak - y0, 2.25, 0.12, "altura do pulo do original")
	assert_lt(rig.pitch, CameraRig._classic_base_pitch() - 0.1, "câmera inclina com ele no ar")


func test_modern_option_keeps_free_camera() -> void:
	GameSettings.classic_controls = false
	await _start([])
	assert_false(session.player.uses_tank_controls(), "controle moderno")
	assert_false(session.camera_rig.classic, "câmera livre")
	GameSettings.classic_controls = true
	Events.settings_changed.emit()
	await physics_frames(2)
	assert_true(session.camera_rig.classic, "ligar a opção troca a câmera na hora")


func test_original_hud_and_result_screen() -> void:
	await _start([["PRESENT A", Vector3(6, 0, 0), Vector3.ZERO]])
	# O jogo sintético não tem gui\\big_font.txt: o HUD cai no visual moderno.
	assert_false(session.hud._original, "sem a fonte do jogo, HUD moderno")
	var r := OriginalResultScreen.new()
	r.assets = session.level.sound_source
	r.title = "Fase concluída!"
	r.buttons = [[&"next", "Próxima fase"]]
	r.tally = {"presents": 80, "presents_total": 80, "present_value": 10, "seconds": 235, "second_value": 2, "previous_total": 0}
	world.add_child(r)
	await physics_frames(2)
	assert_eq(r._values["points"].text, "0", "contagem começa do zero")
	r.finish_tally()
	assert_eq(r._values["points"].text, "1270", "pontos do vídeo original")
	assert_eq(r._details["presents_d"].text, "80 x 10 = 800", "linha de presentes")
	assert_eq(r._details["time_d"].text, "235 s x 2 = 470", "linha de tempo")
	var got := []
	r.chosen.connect(func(id: StringName) -> void: got.append(id))
	r._choose(&"next")
	assert_eq(got, [&"next"], "botão escolhido")


func test_void_fall_screams_then_respawns() -> void:
	await _start([])
	var level := session.level
	assert_almost(level.get_void_height(), -1.0, 0.01, "como no original: 1 m abaixo do chão")
	var lives := session.rules.lives
	# Fora do chão (o chão sintético vai de x −1 a 3): cai no vazio.
	_place_player(Vector3(30, 0.0, 30))
	var started := -1
	for i in 90:
		await physics_frames(1)
		if started < 0 and session._void_time >= 0.0:
			started = i
	assert_gt(started, 0.0, "começou a queda no vazio")
	assert_eq(session.rules.lives, lives, "ainda não perdeu a vida logo no grito")
	await seconds(2.0)
	assert_eq(session.rules.lives, lives - 1, "uma vida a menos")
	assert_lt(session._void_time, 0.0, "estado da queda limpo ao renascer")
