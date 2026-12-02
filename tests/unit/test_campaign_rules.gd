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


func test_sc2_present_tiers_score() -> void:
	# Executável do SC2: A = 10, B = 40, C = 90 × número da fase; segundo = 2 × fase.
	var r := CampaignRules.new(CampaignRules.Difficulty.NORMAL)
	r.level_number = 2
	r.begin_level(100, [60, 30, 10])
	assert_true(r.has_tiers(), "fase com três tipos")
	r.collect_present(0)
	r.collect_present(1)
	r.collect_present(2)
	r.collect_present(2)
	assert_eq(r.tier_collected, [1, 1, 2])
	assert_eq(r.presents_collected, 4)
	assert_eq(r.presents_score(), 1 * 20 + 1 * 80 + 2 * 180)
	r.elapsed = r.level_time - 10.0
	assert_eq(r.level_score(), 460 + 10 * 4)


func test_present_tier_from_misc() -> void:
	var defs := ElementDefinitions.parse("ELEMENT \"PRESENT C\"\nFILE \"gfx\\\\p.x\"\nTYPE BONUS\nMISC 0 2\n\nELEMENT \"P\"\nFILE \"gfx\\\\p.x\"\nTYPE BONUS\n")
	assert_eq(OriginalLevelBuilder.present_tier(defs.get_element("PRESENT C")), 2, "MISC 0 2 = tipo C")
	assert_eq(OriginalLevelBuilder.present_tier(defs.get_element("P")), 0, "sem MISC = tipo A (SC1)")
	var sc1 := CampaignRules.new()
	sc1.begin_level(5)
	assert_false(sc1.has_tiers(), "SC1: um tipo só")
	sc1.collect_present()
	assert_eq(sc1.presents_score(), 10, "presente do SC1 vale 10 × fase")


func test_hd_extra_life_for_each_complete_tier() -> void:
	# Ajuda do HD: todos os 60 roxos, 30 amarelos ou 10 coloridos = vida extra.
	var r := CampaignRules.new(CampaignRules.Difficulty.NORMAL)
	r.begin_level(6, [3, 2, 1])
	var lives := r.lives
	assert_false(r.collect_present(0))
	assert_false(r.collect_present(0))
	assert_true(r.collect_present(0), "último roxo")
	assert_eq(r.lives, lives + 1)
	assert_true(r.collect_present(2), "único colorido")
	assert_eq(r.lives, lives + 2)
	var sc1 := CampaignRules.new()
	sc1.begin_level(1)
	var l1 := sc1.lives
	assert_false(sc1.collect_present(), "SC1 sem tipos: sem vida extra")
	assert_eq(sc1.lives, l1)


func test_sc2_level_time_from_exe_table() -> void:
	assert_almost(CampaignRules.sc2_level_time(0), 720.0, 0.01, "fase 000: 12 min")
	assert_almost(CampaignRules.sc2_level_time(10), 1500.0, 0.01, "fase 010: 25 min")
	assert_eq(CampaignRules.sc2_level_time(99), -1.0, "fora da tabela")
	var normal := CampaignRules.new(CampaignRules.Difficulty.NORMAL)
	normal.begin_level(1, [], 720.0)
	assert_almost(normal.level_time, 720.0, 0.01)
	var easy := CampaignRules.new(CampaignRules.Difficulty.EASY)
	easy.begin_level(1, [], 720.0)
	assert_almost(easy.level_time, 720.0 * 600.0 / 420.0, 0.01, "fácil escala o tempo")


func test_best_times() -> void:
	var old := BestTimes.file_path
	BestTimes.file_path = "user://test_best_times.cfg"
	DirAccess.remove_absolute(BestTimes.file_path)
	assert_eq(BestTimes.get_best("sc2:000", 1), -1.0)
	assert_true(BestTimes.submit("sc2:000", 1, 300.0), "primeiro tempo")
	assert_false(BestTimes.submit("sc2:000", 1, 320.0), "mais lento não vale")
	assert_true(BestTimes.submit("sc2:000", 1, 250.0), "mais rápido")
	assert_almost(BestTimes.get_best("sc2:000", 1), 250.0, 0.01)
	assert_eq(BestTimes.get_best("sc2:000", 2), -1.0, "por dificuldade")
	DirAccess.remove_absolute(BestTimes.file_path)
	BestTimes.file_path = old


func test_tier_count_is_capped() -> void:
	var r := CampaignRules.new()
	r.begin_level(3, [1, 1, 1])
	r.collect_present(1)
	assert_false(r.collect_present(1), "não passa do total do tipo")
	assert_eq(r.tier_collected, [0, 1, 0])
	assert_eq(r.presents_collected, 1)
