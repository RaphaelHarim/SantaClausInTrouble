@tool
class_name SantaVisual
extends Node3D
## Modelo PROVISÓRIO do Papai Noel (Etapa 1), montado com primitivas e animado
## proceduralmente.
##
## Contrato público (qualquer modelo definitivo — ex.: um .glb feito no Blender
## com AnimationTree — deve implementar os mesmos métodos para ser trocado sem
## mexer no controlador):
##   animate(delta, horizontal_speed, max_speed, vertical_speed, grounded, skidding)
##   play_jump(is_double)
##   play_land(strength)   # 0 = suave, 1+ = pesado
##
## Todas as poses são misturadas de forma suave (interpolação exponencial +
## mola para squash/stretch), evitando transições robóticas.

const COAT := Color(0.74, 0.05, 0.07)
const COAT_DARK := Color(0.55, 0.04, 0.06)
const FUR := Color(0.96, 0.95, 0.91)
const SKIN := Color(0.98, 0.76, 0.64)
const NOSE := Color(0.95, 0.52, 0.5)
const BLACK := Color(0.06, 0.05, 0.05)
const GOLD := Color(1.0, 0.78, 0.25)
const SACK := Color(0.47, 0.31, 0.16)

var _rig: Node3D
var _torso: Node3D
var _head: Node3D
var _hat: Node3D
var _sack: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D

# Estado da animação
var _time := 0.0
var _phase := 0.0
var _walk_amp := 0.0
var _air := 0.0
var _rise := 0.0
var _lean_fwd := 0.0
var _lean_side := 0.0
var _squash := 0.0
var _squash_vel := 0.0
var _twirl := 1.0
var _last_yaw := 0.0


func _ready() -> void:
	_build()


# --- API pública ----------------------------------------------------------------

func animate(delta: float, h_speed: float, max_speed: float, v_speed: float, grounded: bool, skidding: bool) -> void:
	if _rig == null or delta <= 0.0:
		return
	_time += delta
	var ratio := clampf(h_speed / maxf(max_speed, 0.01), 0.0, 1.2)
	var k := 1.0 - exp(-14.0 * delta)

	# --- Alvos ---
	var t_walk := 0.0
	var t_lean := 0.0
	if grounded and h_speed > 0.15:
		t_walk = clampf(0.3 + ratio * 0.8, 0.0, 1.0)
		_phase += delta * lerpf(7.0, 12.5, clampf(ratio, 0.0, 1.0))
		t_lean = -0.06 - ratio * 0.24
	if skidding:
		t_walk = 0.0
		t_lean = 0.38
	var t_air := 0.0 if grounded else 1.0
	var t_rise := 1.0 if v_speed > 0.5 else 0.0

	var yaw_rate := wrapf(rotation.y - _last_yaw, -PI, PI) / delta
	_last_yaw = rotation.y
	var t_side := clampf(-yaw_rate * 0.06 * ratio, -0.3, 0.3) if grounded else 0.0

	_walk_amp = lerpf(_walk_amp, t_walk, k)
	_air = lerpf(_air, t_air, 1.0 - exp(-18.0 * delta))
	_rise = lerpf(_rise, t_rise, 1.0 - exp(-10.0 * delta))
	_lean_fwd = lerpf(_lean_fwd, t_lean, 1.0 - exp(-9.0 * delta))
	_lean_side = lerpf(_lean_side, t_side, 1.0 - exp(-6.0 * delta))

	# --- Pernas ---
	var s := sin(_phase)
	var ground_w := 1.0 - _air
	var leg_walk := s * 0.85 * _walk_amp
	_leg_l.rotation.x = leg_walk * ground_w + _air * lerpf(0.2, 0.8, _rise)
	_leg_r.rotation.x = -leg_walk * ground_w + _air * lerpf(-0.15, -0.35, _rise)

	# --- Braços ---
	var flail := sin(_time * 15.0) * 0.18 * _air * (1.0 - _rise)
	var arm_walk := -leg_walk * 0.9
	var arm_up := _air * _rise
	var spread := 0.2 + _air * (1.0 - _rise) * 1.0
	_arm_l.rotation = Vector3(
		arm_walk * ground_w + arm_up * 0.6 + flail,
		0.0,
		-(spread + 0.05 * sin(_time * 2.2) * (1.0 - _walk_amp)))
	_arm_r.rotation = Vector3(
		-arm_walk * ground_w + arm_up * 2.7 - flail,
		0.0,
		spread + 0.05 * sin(_time * 2.2) * (1.0 - _walk_amp) - arm_up * 0.15)

	# --- Tronco / cabeça ---
	var idle := (1.0 - _walk_amp) * ground_w
	_torso.rotation = Vector3(_lean_fwd + _air * -0.1, s * 0.12 * _walk_amp, _lean_side)
	_torso.scale = Vector3(1.0, 1.0 + sin(_time * 2.2) * 0.018 * idle, 1.0)
	_head.rotation = Vector3(-_lean_fwd * 0.5 + sin(_time * 1.1) * 0.04 * idle, sin(_time * 0.55) * 0.3 * idle, 0.0)
	_hat.rotation = Vector3(
		0.35 - _lean_fwd * 0.6 + clampf(-v_speed * 0.025, -0.3, 0.35),
		0.0,
		-_lean_side * 1.2 + s * 0.08 * _walk_amp)
	_sack.rotation.x = 0.22 + absf(s) * 0.12 * _walk_amp - _air * 0.1 * (1.0 - _rise)

	# --- Quique da passada + squash & stretch (mola amortecida) ---
	var accel := -220.0 * _squash - 16.0 * _squash_vel
	_squash_vel += accel * delta
	_squash += _squash_vel * delta
	var sq := clampf(_squash, -0.3, 0.35)
	_rig.scale = Vector3(1.0 + sq * 0.6, 1.0 - sq, 1.0 + sq * 0.6)
	_rig.position.y = absf(s) * 0.07 * _walk_amp * ground_w

	# --- Pirueta do pulo duplo ---
	if _twirl < 1.0:
		_twirl = minf(_twirl + delta / 0.42, 1.0)
		_rig.rotation.y = TAU * ease(_twirl, 0.45)
	else:
		_rig.rotation.y = 0.0


func play_jump(is_double: bool = false) -> void:
	_squash = -0.18
	_squash_vel = -1.5
	if is_double:
		_twirl = 0.0


func play_land(strength: float) -> void:
	_squash_vel += 2.5 + strength * 5.0


# --- Construção do modelo ----------------------------------------------------------

func _build() -> void:
	var old := get_node_or_null(^"Rig")
	if old:
		old.free()
	var m_coat := _mat(COAT, 0.75)
	var m_coat_dark := _mat(COAT_DARK, 0.8)
	var m_fur := _mat(FUR, 1.0)
	var m_skin := _mat(SKIN, 0.7)
	var m_nose := _mat(NOSE, 0.6)
	var m_black := _mat(BLACK, 0.35)
	var m_gold := _mat(GOLD, 0.3, 0.9)
	var m_sack := _mat(SACK, 0.95)

	_rig = _pivot(self, "Rig", Vector3.ZERO)

	# Tronco (pivô no quadril)
	_torso = _pivot(_rig, "Torso", Vector3(0, 0.72, 0))
	_mesh(_torso, _sphere(0.42), m_coat, Vector3(0, 0.36, 0), Vector3.ZERO, Vector3(1.0, 1.02, 0.92))
	_mesh(_torso, _cyl(0.36, 0.45, 0.3), m_coat, Vector3(0, 0.06, 0))
	_mesh(_torso, _cyl(0.46, 0.46, 0.09), m_fur, Vector3(0, -0.09, 0))
	_mesh(_torso, _box(Vector3(0.13, 0.5, 0.06)), m_fur, Vector3(0, 0.34, -0.37))
	_mesh(_torso, _cyl(0.43, 0.43, 0.1), m_black, Vector3(0, 0.24, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.94))
	_mesh(_torso, _box(Vector3(0.18, 0.14, 0.05)), m_gold, Vector3(0, 0.24, -0.41))
	_mesh(_torso, _box(Vector3(0.09, 0.06, 0.06)), m_black, Vector3(0, 0.24, -0.42))
	_mesh(_torso, _torus(0.12, 0.25), m_fur, Vector3(0, 0.7, 0))

	# Cabeça
	_head = _pivot(_torso, "Head", Vector3(0, 0.74, 0))
	_mesh(_head, _sphere(0.2), m_skin, Vector3(0, 0.17, 0))
	_mesh(_head, _sphere(0.055), m_nose, Vector3(0, 0.16, -0.2))
	for side: float in [-1.0, 1.0]:
		_mesh(_head, _sphere(0.028), m_black, Vector3(0.075 * side, 0.225, -0.172))
		_mesh(_head, _box(Vector3(0.085, 0.028, 0.035)), m_fur, Vector3(0.075 * side, 0.272, -0.168), Vector3(0, 0, -10.0 * side))
		_mesh(_head, _sphere(0.07), m_fur, Vector3(0.065 * side, 0.115, -0.19), Vector3(0, 0, 18.0 * side), Vector3(1.4, 0.7, 0.8))
		_mesh(_head, _sphere(0.1), m_fur, Vector3(0.17 * side, 0.12, 0.03))
	_mesh(_head, _sphere(0.21), m_fur, Vector3(0, 0.02, -0.07), Vector3.ZERO, Vector3(1.05, 1.18, 0.85))
	_mesh(_head, _torus(0.14, 0.23), m_fur, Vector3(0, 0.29, 0))
	_hat = _pivot(_head, "Hat", Vector3(0, 0.3, 0.0))
	_hat.rotation.x = 0.35
	_mesh(_hat, _cyl(0.0, 0.19, 0.44, 20), m_coat, Vector3(0, 0.22, 0))
	_mesh(_hat, _sphere(0.075), m_fur, Vector3(0, 0.45, 0))

	# Saco de presentes nas costas
	_sack = _pivot(_torso, "Sack", Vector3(0, 0.4, 0.36))
	_sack.rotation.x = 0.22
	_mesh(_sack, _sphere(0.34), m_sack, Vector3(0, 0.12, 0.08), Vector3.ZERO, Vector3(1.05, 1.2, 0.78))
	_mesh(_sack, _cyl(0.06, 0.11, 0.14), m_sack, Vector3(0, 0.52, 0.1))
	_mesh(_sack, _torus(0.05, 0.09), m_gold, Vector3(0, 0.49, 0.1))

	# Braços (pivô no ombro)
	_arm_r = _limb_arm(_torso, "ArmR", 1.0, m_coat, m_fur, m_black)
	_arm_l = _limb_arm(_torso, "ArmL", -1.0, m_coat, m_fur, m_black)

	# Pernas (pivô no quadril)
	_leg_r = _limb_leg(_rig, "LegR", 1.0, m_coat_dark, m_fur, m_black)
	_leg_l = _limb_leg(_rig, "LegL", -1.0, m_coat_dark, m_fur, m_black)


func _limb_arm(parent: Node3D, n: String, side: float, coat: Material, fur: Material, black: Material) -> Node3D:
	var p := _pivot(parent, n, Vector3(0.4 * side, 0.58, 0))
	_mesh(p, _capsule(0.1, 0.5), coat, Vector3(0, -0.2, 0))
	_mesh(p, _cyl(0.108, 0.108, 0.07), fur, Vector3(0, -0.42, 0))
	_mesh(p, _sphere(0.1), black, Vector3(0, -0.51, 0), Vector3.ZERO, Vector3(1.0, 1.1, 1.0))
	return p


func _limb_leg(parent: Node3D, n: String, side: float, pants: Material, fur: Material, black: Material) -> Node3D:
	var p := _pivot(parent, n, Vector3(0.17 * side, 0.72, 0))
	_mesh(p, _capsule(0.12, 0.5), pants, Vector3(0, -0.27, 0))
	_mesh(p, _cyl(0.135, 0.135, 0.08), fur, Vector3(0, -0.47, 0))
	_mesh(p, _box(Vector3(0.22, 0.2, 0.34)), black, Vector3(0, -0.6, -0.05))
	return p


# --- Utilitários -----------------------------------------------------------------

static func _mat(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	return m


static func _pivot(parent: Node3D, n: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = pos
	parent.add_child(p)
	return p


static func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 24
	m.rings = 12
	return m


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 16
	m.rings = 6
	return m


static func _cyl(top: float, bottom: float, h: float, segments: int = 24) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = segments
	m.rings = 1
	return m


static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _torus(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 24
	m.ring_segments = 10
	return m
