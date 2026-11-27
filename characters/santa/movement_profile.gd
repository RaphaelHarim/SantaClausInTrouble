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

@export_group("Pulo duplo")
@export var double_jump_enabled := false
@export var double_jump_height := 1.6

@export_group("Aterrissagem")
## Velocidade de queda a partir da qual a aterrissagem é considerada "pesada".
@export var hard_landing_speed := 16.0


func get_jump_gravity() -> float:
	return 2.0 * jump_height / (jump_time_to_apex * jump_time_to_apex)


func get_jump_velocity() -> float:
	return 2.0 * jump_height / jump_time_to_apex


func get_double_jump_velocity() -> float:
	return sqrt(2.0 * get_jump_gravity() * double_jump_height)
