class_name CampaignRules
extends RefCounted
## Regras de uma partida de campanha: vidas, tempo, presentes, pontuação e
## dificuldade. Presets e fórmula de pontos portados do ReverseSanta
## (walkthrough.cc, MIT). O ReverseSanta é uma estimativa do original; os
## valores devem ser conferidos contra o jogo original jogado.

enum Difficulty { EASY, NORMAL, HARD, VERY_HARD }

const DIFFICULTY_NAMES := ["Fácil", "Normal", "Difícil", "Muito difícil"]

const PRESETS := {
	Difficulty.EASY: {"lives": 4, "time": 600.0, "savepoints": true, "snowballs": false, "air_jumps": 2, "all_presents": false, "air_jump_penalty": false},
	Difficulty.NORMAL: {"lives": 3, "time": 420.0, "savepoints": true, "snowballs": false, "air_jumps": 1, "all_presents": false, "air_jump_penalty": false},
	Difficulty.HARD: {"lives": 2, "time": 320.0, "savepoints": false, "snowballs": true, "air_jumps": 1, "all_presents": true, "air_jump_penalty": false},
	Difficulty.VERY_HARD: {"lives": 1, "time": 200.0, "savepoints": false, "snowballs": true, "air_jumps": 1, "all_presents": true, "air_jump_penalty": true},
}
## Pontos do original (conferidos no vídeo da campanha): cada presente vale
## 10 × número da fase e cada segundo restante 2 × número da fase
## (fase 1: 80 × 10 + 235 s × 2 = 1270; fase 2: × 20 e × 4; fase 3: × 30 e × 6).
const POINTS_PER_PRESENT := 10
## Presentes do SC2 por tipo (executável da demo, tela de resultado 0x401030):
## A = 10, B = 40 e C = 90 × número da fase. O SC1 só tem o tipo A.
const TIER_POINTS := [10, 40, 90]
const POINTS_PER_SECOND_LEFT := 2
const AIR_JUMP_TIME_PENALTY := 5.0

var difficulty: Difficulty
var config: Dictionary
var lives := 0
var level_time := 0.0
var elapsed := 0.0
var presents_total := 0
var presents_collected := 0
## Por tipo (A, B, C): quantos há na fase e quantos foram pegos.
var tier_totals := [0, 0, 0]
var tier_collected := [0, 0, 0]
var total_score := 0
var level_index := 0
## Número da fase para os multiplicadores de pontos (0 = level_index + 1).
var level_number := 0


func _init(p_difficulty: Difficulty = Difficulty.NORMAL) -> void:
	difficulty = p_difficulty
	config = PRESETS[p_difficulty].duplicate()
	lives = config["lives"]


func begin_level(present_count: int, tiers: Array = []) -> void:
	presents_total = present_count
	presents_collected = 0
	tier_totals = tiers.duplicate() if tiers.size() == 3 else [present_count, 0, 0]
	tier_collected = [0, 0, 0]
	elapsed = 0.0
	level_time = config["time"]


func get_time_left() -> float:
	return maxf(level_time - elapsed, 0.0)


## Avança o relógio. Retorna false quando o tempo acabou.
func tick(delta: float) -> bool:
	elapsed += delta
	return elapsed < level_time


func collect_present(tier: int = 0) -> void:
	if presents_collected >= presents_total:
		return
	presents_collected += 1
	tier = clampi(tier, 0, 2)
	tier_collected[tier] += 1


func collect_life() -> void:
	lives += 1


func savepoints_enabled() -> bool:
	return config["savepoints"]


func snowballs_enabled() -> bool:
	return config["snowballs"]


func air_jumps() -> int:
	return config["air_jumps"]


## Muito difícil: cada pulo no ar custa 5 segundos.
func on_air_jump() -> void:
	if config["air_jump_penalty"]:
		elapsed += AIR_JUMP_TIME_PENALTY


## Perde uma vida. Retorna true se acabou o jogo.
func lose_life() -> bool:
	lives -= 1
	return lives < 1


## Retorna false se a fase exige todos os presentes e ainda faltam.
func can_finish() -> bool:
	return not config["all_presents"] or presents_collected >= presents_total


## Pontos da fase (presentes + bônus de tempo); soma ao total.
func finish_level() -> int:
	var score := level_score()
	total_score += score
	level_index += 1
	return score


## Número da fase atual (1, 2, 3...).
func current_level_number() -> int:
	return level_number if level_number > 0 else level_index + 1


## Valor de cada presente (tipo A por padrão) nesta fase.
func present_value(tier: int = 0) -> int:
	return TIER_POINTS[clampi(tier, 0, 2)] * current_level_number()


## Há presentes de mais de um tipo nesta fase (SC2)?
func has_tiers() -> bool:
	return tier_totals[1] + tier_totals[2] > 0


func presents_score() -> int:
	var s := 0
	for t in 3:
		s += tier_collected[t] * present_value(t)
	return s


## Valor de cada segundo restante nesta fase.
func second_value() -> int:
	return POINTS_PER_SECOND_LEFT * current_level_number()


func level_score() -> int:
	return presents_score() + int(get_time_left()) * second_value()
