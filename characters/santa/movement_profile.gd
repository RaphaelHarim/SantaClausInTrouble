class_name MovementProfile
extends Resource
## Parâmetros de movimentação do personagem, separados da lógica.
##
## O pulo é definido por ALTURA e TEMPO até o ápice (mais intuitivo para design
## de fases); gravidade e velocidade inicial são derivadas:
##   gravidade = 2h / t²      velocidade = 2h / t

@export_group("Solo")
@export var walk_speed := 5.0
@export var run_speed := 8.5
@export var ground_acceleration := 38.0
@export var ground_deceleration := 48.0
## Desaceleração ao inverter a direção bruscamente (derrapagem).
@export var skid_deceleration := 75.0
## Velocidade com que a direção do movimento acompanha o analógico (rad/s aprox.).
@export var ground_turn_rate := 14.0
## Velocidade de rotação visual do personagem.
@export var rotation_speed := 14.0

@export_group("Ar")
@export var air_acceleration := 16.0
@export var air_deceleration := 5.0

@export_group("Pulo")
@export var jump_height := 2.4
@export var jump_time_to_apex := 0.38
## Gravidade extra na descida (queda mais "firme", menos flutuante).
@export var fall_gravity_multiplier := 1.7
## Gravidade extra ao soltar o botão durante a subida (pulo variável).
@export var jump_release_gravity_multiplier := 2.8
@export var max_fall_speed := 30.0
## Tempo após sair de uma borda em que ainda é possível pular.
@export var coyote_time := 0.12
## Tempo que um aperto de pulo "fica guardado" antes de tocar o chão.
@export var jump_buffer_time := 0.13

@export_group("Pulos no ar")
@export var double_jump_enabled := false
@export var double_jump_height := 1.6
## Nº de pulos no ar. Se > 0, substitui double_jump_enabled.
@export var air_jumps := 0
## Regra do jogo original: com N pulos no total, o k-ésimo pulo tem impulso
## (N - k) / N do pulo do chão (ex.: 2 pulos -> 100% e 50%).
@export var air_jump_decay := false

@export_group("Controle clássico (tanque)")
## Controle dos jogos originais: esquerda/direita giram o Papai Noel e
## frente/trás andam na direção para onde ele olha (a câmera vai atrás).
## Só vale com a opção "Controles e câmera clássicos" ligada.
@export var tank_controls := false
## Giro máximo, aceleração e desaceleração do giro (graus/s, graus/s²).
@export var turn_speed_deg := 110.0
@export var turn_acceleration_deg := 3000.0
@export var turn_deceleration_deg := 2000.0

@export_group("Gelo")
## Fator de controle sobre gelo (atrito 1.0 no elements.txt): 0 = patina muito.
@export var ice_control := 0.12

@export_group("Aterrissagem")
## Velocidade de queda a partir da qual a aterrissagem é considerada "pesada".
@export var hard_landing_speed := 16.0


func get_jump_gravity() -> float:
	return 2.0 * jump_height / (jump_time_to_apex * jump_time_to_apex)


func get_jump_velocity() -> float:
	return 2.0 * jump_height / jump_time_to_apex


func get_double_jump_velocity() -> float:
	return sqrt(2.0 * get_jump_gravity() * double_jump_height)


func get_max_air_jumps() -> int:
	if air_jumps > 0:
		return air_jumps
	return 1 if double_jump_enabled else 0


## Velocidade do [param index]-ésimo pulo no ar (1 = primeiro pulo no ar).
func get_air_jump_velocity(index: int) -> float:
	if air_jump_decay:
		var total := get_max_air_jumps() + 1
		return get_jump_velocity() * float(total - index) / float(total)
	return get_double_jump_velocity()
