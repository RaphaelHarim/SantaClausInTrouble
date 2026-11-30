class_name OriginalSeesaw
extends AnimatableBody3D
## Rampas basculantes do SC2 (TYPE DYNAMIC com junta REVOLUTE e limites,
## ex.: "Ramp_Large_X": eixo X, ±0,75 rad). No original o PhysX inclina a
## rampa pelo peso; aqui uma simulação simples de um grau de liberdade:
## o Papai Noel em cima gera torque proporcional à distância do eixo.

var axis := Vector3.RIGHT        ## espaço local do Godot
var limit := 0.75                ## rad

var _base: Basis
var _angle := 0.0
var _vel := 0.0
var _load := 0.0                 ## braço de alavanca do jogador neste quadro


func _ready() -> void:
	sync_to_physics = true
	_base = basis


## Chamado pela GameSession quando o jogador está apoiado aqui.
func on_player_stand(player: Node3D) -> void:
	var local := global_transform.affine_inverse() * player.global_position
	# Alavanca: distância ao eixo, no plano horizontal da peça.
	var side := axis.cross(Vector3.UP).normalized()
	_load = local.dot(side)


func _physics_process(delta: float) -> void:
	var torque := _load * 1.4 - _angle * 0.8 - _vel * 1.6
	_load = 0.0
	_vel += torque * delta
	_angle += _vel * delta
	if absf(_angle) > limit:
		_angle = clampf(_angle, -limit, limit)
		_vel = 0.0
	basis = _base * Basis(axis, _angle)
