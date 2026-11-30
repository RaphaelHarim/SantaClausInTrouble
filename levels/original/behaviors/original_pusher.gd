class_name OriginalPusher
extends AnimatableBody3D
## Empurradores e "buffers" do SC2 (TYPE SELFMOVING modo dx dy dz intervalo força).
## No original é um corpo do PhysX numa junta PRISMATIC que recebe um impulso
## (força) a cada intervalo. Aqui: avança rápido na direção, espera, volta.
## Curso = |d| × 3 m (um ladrilho) quando |d| ≤ 1, senão |d| m — aproximação nossa.

var direction := Vector3.RIGHT   ## espaço local do Godot
var travel := 3.0
var interval := 2.6

var _origin: Vector3
var _time := 0.0


static func from_args(args: PackedFloat32Array) -> OriginalPusher:
	var p := OriginalPusher.new()
	var a := args.duplicate()
	a.resize(6)
	var d := Vector3(a[1], a[2], -a[3])
	var l := d.length()
	p.direction = d / l if l > 0.0 else Vector3.RIGHT
	p.travel = l * 3.0 if l <= 1.0 else l
	p.interval = maxf(a[4], 0.5)
	return p


func _ready() -> void:
	sync_to_physics = true
	_origin = position
	_time = randf() * interval


func _physics_process(delta: float) -> void:
	_time = fmod(_time + delta, interval)
	var f := _time / interval
	var m := 0.0
	if f < 0.15:
		m = smoothstep(0.0, 1.0, f / 0.15)
	elif f < 0.5:
		m = 1.0
	elif f < 0.85:
		m = 1.0 - smoothstep(0.0, 1.0, (f - 0.5) / 0.35)
	position = _origin + basis.orthonormalized() * direction * travel * m
