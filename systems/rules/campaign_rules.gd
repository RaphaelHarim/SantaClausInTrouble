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
const POINTS_PER_PRESENT := 10
const POINTS_PER_SECOND_LEFT := 2
const AIR_JUMP_TIME_PENALTY := 5.0

var difficulty: Difficulty
var config: Dictionary
var lives := 0
var level_time := 0.0
var elapsed := 0.0
var presents_total := 0
var presents_collected := 0
var total_score := 0
var level_index := 0


func _init(p_difficulty: Difficulty = Difficulty.NORMAL) -> void:
	difficulty = p_difficulty
	config = PRESETS[p_difficulty].duplicate()
	lives = config["lives"]


func begin_level(present_count: int) -> void:
	presents_total = present_count
	presents_collected = 0
	elapsed = 0.0
	level_time = config["time"]


func get_time_left() -> float:
	return maxf(level_time - elapsed, 0.0)


## Avança o relógio. Retorna false quando o tempo acabou.
func tick(delta: float) -> bool:
	elapsed += delta
	return elapsed < level_time


func collect_present() -> void:
	presents_collected = mini(presents_collected + 1, presents_total)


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


func level_score() -> int:
	return presents_collected * POINTS_PER_PRESENT + int(get_time_left()) * POINTS_PER_SECOND_LEFT
