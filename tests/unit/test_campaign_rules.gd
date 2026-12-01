extends TestCase
## Regras da campanha (presets e pontuação portados do ReverseSanta).


func test_presets() -> void:
	var easy := CampaignRules.new(CampaignRules.Difficulty.EASY)
	assert_eq(easy.lives, 4, "fácil: 4 vidas")
	assert_eq(easy.air_jumps(), 2, "fácil: pulo triplo")
	var normal := CampaignRules.new()
	assert_eq(normal.lives, 3, "normal: 3 vidas")
	normal.begin_level(10)
	assert_almost(normal.get_time_left(), 420.0, 0.001, "normal: 7 minutos")
	assert_true(normal.savepoints_enabled(), "normal: savepoints")
	var hard := CampaignRules.new(CampaignRules.Difficulty.HARD)
	assert_false(hard.savepoints_enabled(), "difícil: sem savepoints")
	assert_true(hard.snowballs_enabled(), "difícil: bolas de neve")


func test_scoring() -> void:
	var r := CampaignRules.new()
	r.begin_level(5)
	for i in 3:
		r.collect_present()
	r.tick(20.4)
	# 3 presentes × 10 + 399 s restantes × 2
	assert_eq(r.level_score(), 30 + 399 * 2, "pontos da fase")
	var s := r.finish_level()
	assert_eq(r.total_score, s, "somado ao total")
	assert_eq(r.level_index, 1, "avança de fase")


func test_lives_and_game_over() -> void:
	var r := CampaignRules.new(CampaignRules.Difficulty.HARD)
	assert_false(r.lose_life(), "ainda resta 1 vida")
	assert_true(r.lose_life(), "fim de jogo")


func test_all_presents_requirement() -> void:
	var r := CampaignRules.new(CampaignRules.Difficulty.HARD)
	r.begin_level(2)
	r.collect_present()
	assert_false(r.can_finish(), "falta presente")
	r.collect_present()
	assert_true(r.can_finish(), "todos coletados")
	var n := CampaignRules.new()
	n.begin_level(2)
	assert_true(n.can_finish(), "normal não exige todos")


func test_time_runs_out_and_air_jump_penalty() -> void:
	var r := CampaignRules.new(CampaignRules.Difficulty.VERY_HARD)
	r.begin_level(0)
	r.on_air_jump()
	assert_almost(r.get_time_left(), 195.0, 0.001, "pulo no ar custa 5 s")
	assert_false(r.tick(196.0), "tempo esgotado")


func test_sc1_profile_matches_original_executable() -> void:
	# Valores lidos do SantaClausInTrouble.exe (ver relatório técnico).
	var p := load("res://characters/santa/santa_movement_sc1.tres") as MovementProfile
	assert_almost(p.get_jump_gravity(), 12.5, 0.01, "gravidade 12,5")
	assert_almost(p.get_jump_velocity(), 7.5, 0.01, "impulso do pulo 7,5")
	assert_almost(p.get_air_jump_velocity(1), 5.5, 0.01, "pulo no ar 5,5")
	assert_almost(p.walk_speed, 5.0, 0.001, "velocidade máxima 5")
	assert_almost(p.turn_speed_deg, 110.0, 0.001, "giro 110°/s")
	assert_true(p.tank_controls, "controle clássico")
	p = p.duplicate()
	p.air_jumps = 2
	assert_almost(p.get_air_jump_velocity(2), 5.5, 0.01, "fácil: cada pulo no ar com o impulso do original")

func test_original_score_multiplies_by_level_number() -> void:
	# Fase 1 do vídeo original: 80 presentes, 235 s restantes = 800 + 470 = 1270.
	var r := CampaignRules.new()
	r.begin_level(80)
	for i in 80:
		r.collect_present()
	r.tick(r.level_time - 235.0)
	assert_eq(r.level_score(), 1270, "fase 1: ×10 e ×2")
	assert_eq(r.finish_level(), 1270, "soma ao total")
	r.begin_level(96)
	for i in 96:
		r.collect_present()
	r.tick(r.level_time - 289.0)
	assert_eq(r.present_value(), 20, "fase 2: presente ×20")
	assert_eq(r.level_score(), 96 * 20 + 289 * 4, "fase 2 do vídeo: 1920 + 1156 = 3076")
