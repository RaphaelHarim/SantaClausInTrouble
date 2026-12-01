class_name CameraRig
extends Node3D
## Câmera orbital de terceira pessoa para plataforma 3D.
##
## - Mouse (capturado) e analógico direito; sensibilidade e inversão vêm de GameSettings.
## - SpringArm3D evita que a câmera atravesse paredes.
## - Segue a posição INTERPOLADA do alvo (física a 60 Hz, render em qualquer taxa)
##   com interpolação de física desligada no próprio rig -> sem tremor.
## - Altura "de plataforma": no ar, a câmera mantém a altura do último chão até
##   o jogador cair abaixo dela ou subir demais. Evita sobe-e-desce a cada pulo.
## - Alinhamento automático suave atrás do jogador (opcional).

@export var target: Node3D
@export var target_offset := Vector3(0.0, 1.35, 0.0)

@export_group("Distância")
@export var default_distance := 7.0
@export var min_distance := 3.5
@export var max_distance := 12.0
@export var zoom_step := 1.0

@export_group("Inclinação (graus)")
@export var default_pitch_deg := -20.0
@export var min_pitch_deg := -70.0
@export var max_pitch_deg := 28.0

@export_group("Seguimento")
@export var follow_rate := 14.0
@export var vertical_rate_ground := 8.0
@export var vertical_rate_air := 3.5
## Quanto o jogador pode subir no ar antes da câmera acompanhar.
@export var air_dead_zone_up := 2.6

@export_group("Alinhamento automático")
@export var auto_align_delay := 1.3
@export var auto_align_rate := 1.4

## Câmera clássica dos jogos originais (executável do SC1, modo 0): fica num
## deslocamento fixo (0; 3; −6,5) a partir do ponto 1 m acima do Papai Noel,
## acompanha a direção dele (taxa 5/s), inclina mais 25° enquanto ele está no
## ar (40°/s) e usa campo de visão vertical de 0,9 rad. Usada com o controle
## clássico (tanque); o mouse gira o Papai Noel, não a câmera.
const CLASSIC_OFFSET := Vector2(3.0, 6.5)      # altura, distância para trás
const CLASSIC_TARGET_OFFSET := Vector3(0.0, 1.0, 0.0)
const CLASSIC_YAW_RATE := 5.0
const CLASSIC_AIR_TILT_DEG := 25.0
const CLASSIC_TILT_RATE_DEG := 40.0
const CLASSIC_FOV_DEG := 51.566  # 0,9 rad

var classic := false
var _classic_tilt := 0.0
var _modern := {}

var yaw := 0.0
var pitch := 0.0
var distance := 7.0
var _target_distance := 7.0
var _ref_y := 0.0
var _idle_input_time := 0.0
var _reset_active := false

@onready var yaw_node: Node3D = $Yaw
@onready var pitch_node: Node3D = $Yaw/Pitch
@onready var spring_arm: SpringArm3D = $Yaw/Pitch/SpringArm3D
@onready var camera: Camera3D = $Yaw/Pitch/SpringArm3D/Camera3D


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pitch = deg_to_rad(default_pitch_deg)
	distance = default_distance
	_target_distance = default_distance
	if target:
		set_target(target)


func set_target(new_target: Node3D) -> void:
	target = new_target
	spring_arm.clear_excluded_objects()
	if target is CollisionObject3D:
		spring_arm.add_excluded_object((target as CollisionObject3D).get_rid())
	snap_to_target()


## Posiciona instantaneamente (spawn/respawn). Se [param behind_yaw] for
## informado, a câmera fica atrás dessa orientação.
func snap_to_target(behind_yaw: float = NAN) -> void:
	if target == null:
		return
	if not is_nan(behind_yaw):
		yaw = behind_yaw
		pitch = _classic_base_pitch() if classic else deg_to_rad(default_pitch_deg)
		_classic_tilt = 0.0
	var p := target.global_position + target_offset
	_ref_y = p.y
	global_position = p
	_apply_rotation()
	spring_arm.spring_length = distance


## Liga/desliga a câmera clássica (guarda e restaura os ajustes modernos).
func set_classic(on: bool) -> void:
	if on == classic:
		return
	classic = on
	if on:
		_modern = {"fov": camera.fov, "offset": target_offset, "distance": _target_distance}
		camera.fov = CLASSIC_FOV_DEG
		target_offset = CLASSIC_TARGET_OFFSET
		_target_distance = CLASSIC_OFFSET.length()
		distance = _target_distance
		_classic_tilt = 0.0
		pitch = _classic_base_pitch()
	elif not _modern.is_empty():
		camera.fov = _modern["fov"]
		target_offset = _modern["offset"]
		_target_distance = _modern["distance"]
		pitch = deg_to_rad(default_pitch_deg)


static func _classic_base_pitch() -> float:
	return -atan2(CLASSIC_OFFSET.x, CLASSIC_OFFSET.y)


func _process_classic(delta: float) -> void:
	var behind := _yaw_behind_target()
	yaw += angle_difference(yaw, behind) * (1.0 - exp(-CLASSIC_YAW_RATE * delta))
	var airborne := target is CharacterBody3D and not (target as CharacterBody3D).is_on_floor()
	var tilt_goal := deg_to_rad(CLASSIC_AIR_TILT_DEG) if airborne else 0.0
	_classic_tilt = move_toward(_classic_tilt, tilt_goal, deg_to_rad(CLASSIC_TILT_RATE_DEG) * delta)
	pitch = _classic_base_pitch() - _classic_tilt
	distance = lerpf(distance, _target_distance, 1.0 - exp(-10.0 * delta))
	spring_arm.spring_length = distance
	_apply_rotation()
	# Preso ao Papai Noel, sem atraso de posição (como no original).
	global_position = target.get_global_transform_interpolated().origin + target_offset


func reset_behind_target() -> void:
	_reset_active = true


func _unhandled_input(event: InputEvent) -> void:
	if classic and event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and target is Santa:
			var rel_x := (event as InputEventMouseMotion).relative.x
			var sens_x := deg_to_rad(GameSettings.mouse_sensitivity)
			(target as Santa).add_turn(-rel_x * sens_x * (-1.0 if GameSettings.invert_camera_x else 1.0))
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel := (event as InputEventMouseMotion).relative
		var sens := deg_to_rad(GameSettings.mouse_sensitivity)
		yaw -= rel.x * sens * (-1.0 if GameSettings.invert_camera_x else 1.0)
		pitch -= rel.y * sens * (-1.0 if GameSettings.invert_camera_y else 1.0)
		_on_manual_input()
	elif event.is_action_pressed(&"camera_zoom_in"):
		_target_distance = clampf(_target_distance - zoom_step, min_distance, max_distance)
	elif event.is_action_pressed(&"camera_zoom_out"):
		_target_distance = clampf(_target_distance + zoom_step, min_distance, max_distance)
	elif event.is_action_pressed(&"camera_reset"):
		reset_behind_target()


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	if classic:
		_process_classic(delta)
		return
	var look := Input.get_vector(&"camera_left", &"camera_right", &"camera_up", &"camera_down")
	if look != Vector2.ZERO:
		var s := GameSettings.stick_sensitivity * delta
		yaw -= look.x * s * (-1.0 if GameSettings.invert_camera_x else 1.0)
		pitch -= look.y * s * 0.7 * (-1.0 if GameSettings.invert_camera_y else 1.0)
		_on_manual_input()
	else:
		_idle_input_time += delta

	if _reset_active:
		var behind := _yaw_behind_target()
		yaw = lerp_angle(yaw, behind, 1.0 - exp(-10.0 * delta))
		pitch = lerpf(pitch, deg_to_rad(default_pitch_deg), 1.0 - exp(-10.0 * delta))
		if absf(angle_difference(yaw, behind)) < 0.01:
			_reset_active = false
	elif GameSettings.auto_camera:
		_auto_align(delta)

	distance = lerpf(distance, _target_distance, 1.0 - exp(-10.0 * delta))
	spring_arm.spring_length = distance
	_apply_rotation()
	_follow(delta)


func _on_manual_input() -> void:
	_idle_input_time = 0.0
	_reset_active = false


func _apply_rotation() -> void:
	pitch = clampf(pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	yaw = wrapf(yaw, -PI, PI)
	yaw_node.rotation.y = yaw
	pitch_node.rotation.x = pitch


func _follow(delta: float) -> void:
	var tp := target.get_global_transform_interpolated().origin + target_offset
	var grounded := true
	if target is CharacterBody3D:
		grounded = (target as CharacterBody3D).is_on_floor()
	if grounded:
		_ref_y = tp.y
	elif tp.y < _ref_y:
		_ref_y = tp.y
	elif tp.y > _ref_y + air_dead_zone_up:
		_ref_y = tp.y - air_dead_zone_up

	var pos := global_position
	var kh := 1.0 - exp(-follow_rate * delta)
	var kv := 1.0 - exp(-(vertical_rate_ground if grounded else vertical_rate_air) * delta)
	pos.x = lerpf(pos.x, tp.x, kh)
	pos.z = lerpf(pos.z, tp.z, kh)
	pos.y = lerpf(pos.y, _ref_y, kv)
	global_position = pos


func _yaw_behind_target() -> float:
	if target is Santa:
		return (target as Santa).facing_yaw
	return target.global_rotation.y


func _auto_align(delta: float) -> void:
	if _idle_input_time < auto_align_delay or not (target is CharacterBody3D):
		return
	var body := target as CharacterBody3D
	var hv := Vector2(body.velocity.x, body.velocity.z)
	if hv.length() < 1.5 or not body.is_on_floor():
		return
	var desired := atan2(-hv.x, -hv.y)
	var diff := angle_difference(yaw, desired)
	if absf(diff) > 0.9:
		# Movimento lateral ou em direção à câmera: não acompanha. Senão, com o
		# controle relativo à câmera, andar para o lado viraria um círculo.
		return
	var strength := clampf(hv.length() / 8.5, 0.0, 1.0)
	yaw = lerp_angle(yaw, desired, 1.0 - exp(-auto_align_rate * strength * delta))
