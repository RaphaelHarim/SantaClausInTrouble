class_name OriginalMover
extends AnimatableBody3D
## Elevadores e plataformas móveis das fases originais.
##
## Movimento portado do ReverseSanta (level.cc, MIT): posição = A + (B - A) * m,
## com m = 0.5 * (1 + sin(2πt)), começando em t = 0.75 (m = 0, parado em A).
##  - LOOP (ELEVATOR): vai e volta continuamente.
##  - ROUND_TRIP (MOVER): parado até o jogador subir; faz A -> B -> A e para.
## Velocidade média = SPEED do elements.txt (ciclo completo em 2·|AB| / SPEED).

enum Mode { LOOP, ROUND_TRIP }

var point_a := Vector3.ZERO
var point_b := Vector3.ZERO
var speed := 3.3
var mode: Mode = Mode.LOOP

var _t := 0.75
var _mult := 0.0
var _active := false
var _stage := 0


func setup(a: Vector3, b: Vector3, p_speed: float, p_mode: Mode) -> void:
	point_a = a
	point_b = b
	speed = maxf(p_speed, 0.1)
	mode = p_mode


func _ready() -> void:
	sync_to_physics = true
	position = point_a
	_active = mode == Mode.LOOP
	_stage = 1 if _active else 0


func is_moving() -> bool:
	return _active


## Chamado pela GameSession quando o jogador está apoiado aqui.
func on_player_stand(_player: Node3D) -> void:
	if mode == Mode.ROUND_TRIP and not _active:
		_active = true
		_stage = 1


func _physics_process(delta: float) -> void:
	if not _active:
		return
	var length := point_a.distance_to(point_b)
	if length < 0.01:
		return
	var prev := _mult
	_t += delta * speed / (2.0 * length)
	_mult = 0.5 * (1.0 + sin(TAU * _t))
	if mode == Mode.ROUND_TRIP:
		# Estágio 1: indo para B; 2: voltando; ao começar a subir de novo, para.
		if (_stage % 2 == 1 and _mult < prev) or (_stage % 2 == 0 and _mult > prev):
			_stage += 1
		if _stage >= 3:
			_active = false
			_stage = 0
			_t = 0.75
			_mult = 0.0
	position = point_a.lerp(point_b, _mult)
