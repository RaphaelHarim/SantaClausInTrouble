class_name OriginalRotator
extends AnimatableBody3D
## Peças giratórias do SC2 (TYPE SELFROTATING modo ax ay az k p6).
## No original são corpos do PhysX presos por uma junta REVOLUTE e movidos por
## motor; aqui o movimento é cinemático, com a mesma leitura dos parâmetros:
##  - modo 0: gira sem parar, (ax, ay, az) × k graus/s
##    (ex.: troncos "0 0 0 60 1 0", árvores "0 0 -100 0 0.1 0");
##  - modo 1: vira (ax, ay, az) graus a cada p6 s, levando 1/k s (alçapões);
##  - modo 2: pêndulo de amplitude (ax, ay, az) graus e período k s.
## A interpretação de k e p6 é nossa (deduzida dos valores); ver relatório.

var mode := 0
## Vetor em graus no espaço do Godot (já convertido do DirectX).
var amount := Vector3.ZERO
var k := 1.0
var hold := 0.0

var _base: Basis
var _time := 0.0
var _angle := 0.0
var _flips := 0


static func from_args(args: PackedFloat32Array) -> OriginalRotator:
	var r := OriginalRotator.new()
	var a := args.duplicate()
	a.resize(6)
	r.mode = int(a[0])
	# Espelhar o eixo Z (mão esquerda -> direita) inverte o sentido do giro.
	r.amount = Vector3(-a[1], -a[2], a[3])
	r.k = a[4] if a[4] != 0.0 else 1.0
	r.hold = a[5]
	return r


func _ready() -> void:
	sync_to_physics = true
	_base = basis
	_time = 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	var axis := amount.normalized() if amount.length_squared() > 0.0 else Vector3.UP
	var deg := 0.0
	match mode:
		0:
			deg = amount.length() * k * _time
		1:
			var turn := 1.0 / maxf(k, 0.05)
			var cycle := maxf(hold, 0.1) + turn
			var n := floori(_time / cycle)
			var f := clampf((fmod(_time, cycle) - maxf(hold, 0.1)) / turn, 0.0, 1.0)
			deg = amount.length() * (n + smoothstep(0.0, 1.0, f))
		2:
			deg = amount.length() * sin(TAU * _time / maxf(k, 0.1))
	basis = _base * Basis(axis, deg_to_rad(fmod(deg, 360.0) if mode == 0 else deg))
