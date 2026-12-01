class_name Santa
extends CharacterBody3D
## Controlador do Papai Noel.
##
## Ordem de cada tick de física (determinística):
##   1. lê a intenção (Input ou script)      -> _read_intent
##   2. atualiza coyote time / buffer de pulo -> _update_timers
##   3. estado atual decide a velocidade      -> StateMachine
##   4. move_and_slide + detecção de pouso
##   5. orientação e animação do visual
##
## Os estados (states/*.gd) usam os métodos auxiliares públicos daqui, então a
## física fica em um só lugar e os estados cuidam apenas das transições.

signal jumped(is_double: bool)
signal landed(impact_speed: float)
## Quicou num chão elástico (velocidade de saída).
signal bounced(speed: float)
signal state_changed(previous: StringName, current: StringName)
signal launched

@export var profile: MovementProfile

## Nó cuja rotação Y define "para frente" (normalmente o pivô da câmera).
## Sem ele, o movimento usa os eixos globais (-Z = frente).
var view_reference: Node3D

## Quando definido, substitui o Input (testes automatizados, cutscenes, replays).
var scripted_intent: PlayerIntent
var input_enabled := true

var intent := PlayerIntent.new()
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var double_jump_available := false
var air_jumps_used := 0
var _launched := false  # subida de trampolim: soltar o botão não corta a altura
var is_running := false
var is_skidding := false
var facing_yaw := 0.0
## Controle clássico (tanque): velocidade de giro atual (rad/s) e giro pedido
## pelo mouse neste quadro (rad).
var turn_velocity := 0.0
var _pending_turn := 0.0

var _was_on_floor := false
var _prev_velocity := Vector3.ZERO
var _prev_scripted_jump := false

## Visual com o contrato animate()/play_jump()/play_land(): o provisório
## (SantaVisual) ou o modelo original (OriginalSantaVisual).
@onready var visual = $Visual
@onready var state_machine: StateMachine = $StateMachine


func _ready() -> void:
	if profile == null:
		profile = MovementProfile.new()
	state_machine.setup(self)
	state_machine.state_changed.connect(func(a: StringName, b: StringName) -> void: state_changed.emit(a, b))
	state_machine.start()
	facing_yaw = visual.rotation.y


func _physics_process(delta: float) -> void:
	_read_intent()
	_update_timers(delta)
	state_machine.physics_update(delta)
	_prev_velocity = velocity
	move_and_slide()
	_after_move()
	_update_facing(delta)
	visual.animate(delta, get_horizontal_speed(), profile.run_speed, velocity.y, is_on_floor(), is_skidding)


# --- Entrada -----------------------------------------------------------------

func _read_intent() -> void:
	if scripted_intent:
		intent.move = scripted_intent.move.limit_length(1.0)
		intent.jump_held = scripted_intent.jump_held
		intent.jump_pressed = scripted_intent.jump_pressed or (scripted_intent.jump_held and not _prev_scripted_jump)
		intent.run_held = scripted_intent.run_held
		intent.interact_pressed = scripted_intent.interact_pressed
		_prev_scripted_jump = scripted_intent.jump_held
		scripted_intent.jump_pressed = false
		scripted_intent.interact_pressed = false
		return
	if not input_enabled:
		intent.clear()
		return
	intent.move = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	intent.jump_pressed = Input.is_action_just_pressed(&"jump")
	intent.jump_held = Input.is_action_pressed(&"jump")
	intent.run_held = Input.is_action_pressed(&"run")
	intent.interact_pressed = Input.is_action_just_pressed(&"interact")


func _update_timers(delta: float) -> void:
	if is_on_floor():
		coyote_timer = profile.coyote_time
		air_jumps_used = 0
		double_jump_available = profile.get_max_air_jumps() > 0
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)
	if intent.jump_pressed:
		jump_buffer_timer = profile.jump_buffer_time
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)


# --- API usada pelos estados ----------------------------------------------------

## Controle clássico ativo? (perfil dos jogos originais + opção ligada)
func uses_tank_controls() -> bool:
	return profile.tank_controls and GameSettings.classic_controls


## Giro extra pedido pelo mouse no controle clássico (como no original, o
## mouse gira o Papai Noel e a câmera vai atrás).
func add_turn(radians: float) -> void:
	_pending_turn += radians


## Direção desejada no mundo. Modo moderno: relativa à câmera. Controle
## clássico: para onde o Papai Noel olha (frente/trás). O comprimento preserva
## a intensidade do analógico (0..1).
func get_move_direction() -> Vector3:
	if uses_tank_controls():
		if absf(intent.move.y) < 0.01:
			return Vector3.ZERO
		return Vector3(0, 0, -1).rotated(Vector3.UP, facing_yaw) * -intent.move.y
	if intent.move == Vector2.ZERO:
		return Vector3.ZERO
	var yaw := view_reference.global_rotation.y if view_reference else 0.0
	return Vector3(intent.move.x, 0.0, intent.move.y).rotated(Vector3.UP, yaw)


func has_move_input() -> bool:
	return intent.move.length_squared() > 0.0001


func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func get_target_speed() -> float:
	is_running = intent.run_held
	return profile.run_speed if is_running else profile.walk_speed


func apply_horizontal_movement(delta: float, on_ground: bool) -> void:
	var dir := get_move_direction()
	var strength := minf(dir.length(), 1.0)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horizontal.length()
	is_skidding = false

	var grip := 1.0
	if on_ground:
		grip = lerpf(1.0, profile.ice_control, get_floor_friction())
	if strength < 0.01:
		var decel := profile.ground_deceleration * grip if on_ground else profile.air_deceleration
		horizontal = horizontal.move_toward(Vector3.ZERO, decel * delta)
	elif on_ground:
		var dir_n := dir / dir.length()
		var desired := get_target_speed() * strength
		if not uses_tank_controls() and speed > profile.walk_speed * 0.6 and horizontal.dot(dir_n) < -0.5 * speed:
			# Inversão brusca: derrapa até parar antes de virar.
			is_skidding = true
			horizontal = horizontal.move_toward(Vector3.ZERO, profile.skid_deceleration * delta)
		else:
			var rate := profile.ground_acceleration if desired > speed else profile.ground_deceleration
			speed = move_toward(speed, desired, rate * grip * delta)
			var cur_dir := horizontal / horizontal.length() if horizontal.length() > 0.1 else dir_n
			if cur_dir.dot(dir_n) < -0.7:
				cur_dir = dir_n
			var turn := clampf(profile.ground_turn_rate * grip * delta, 0.0, 1.0)
			var new_dir := cur_dir.slerp(dir_n, turn).normalized()
			horizontal = new_dir * speed
	else:
		# No ar: preserva o embalo (pulo correndo continua rápido), com controle limitado.
		var desired_speed := minf(maxf(get_target_speed() * strength, speed), profile.run_speed)
		horizontal = horizontal.move_toward(dir / dir.length() * desired_speed, profile.air_acceleration * delta)

	velocity.x = horizontal.x
	velocity.z = horizontal.z


func apply_gravity(delta: float) -> void:
	var g := profile.get_jump_gravity()
	if velocity.y < 0.0:
		g *= profile.fall_gravity_multiplier
	elif not intent.jump_held and not _launched:
		g *= profile.jump_release_gravity_multiplier
	if velocity.y <= 0.0:
		_launched = false
	velocity.y = maxf(velocity.y - g * delta, -profile.max_fall_speed)


func wants_jump() -> bool:
	return jump_buffer_timer > 0.0


func can_ground_jump() -> bool:
	return is_on_floor() or coyote_timer > 0.0


func perform_jump(is_double: bool = false) -> void:
	if is_double:
		air_jumps_used += 1
		velocity.y = profile.get_air_jump_velocity(air_jumps_used)
		double_jump_available = air_jumps_used < profile.get_max_air_jumps()
	else:
		velocity.y = profile.get_jump_velocity()
	_launched = false
	jump_buffer_timer = 0.0
	coyote_timer = 0.0
	visual.play_jump(is_double)
	jumped.emit(is_double)
	Events.player_jumped.emit(self, is_double)


## Troca o visual (ex.: Papai Noel original dos arquivos do jogo).
func set_visual(new_visual: Node3D) -> void:
	var old := get_node_or_null(^"Visual")
	if old:
		remove_child(old)
		old.queue_free()
	new_visual.name = "Visual"
	add_child(new_visual)
	visual = new_visual
	visual.rotation.y = facing_yaw


## Lança para cima (trampolins). Restaura os pulos no ar.
func launch(height: float) -> void:
	velocity.y = sqrt(2.0 * profile.get_jump_gravity() * maxf(height, 0.1))
	_launched = true
	air_jumps_used = 0
	double_jump_available = profile.get_max_air_jumps() > 0
	jump_buffer_timer = 0.0
	coyote_timer = 0.0
	visual.play_jump(false)
	launched.emit()
	state_machine.transition(&"Fall")


## Velocidade mínima de queda para quicar (abaixo disso, pousa normalmente).
const MIN_BOUNCE_SPEED := 2.5


## Chão elástico (meta "bounce" = restituição 0..1, ex.: material "Gummi" do
## SC2): devolve parte da velocidade da queda para cima.
func _try_bounce(impact: float) -> void:
	var floor_obj := get_floor_object()
	if floor_obj == null or not floor_obj.has_meta(&"bounce"):
		return
	var r := clampf(float(floor_obj.get_meta(&"bounce")), 0.0, 1.0)
	if impact * r < MIN_BOUNCE_SPEED:
		return
	# Conserva a proporção de energia: a queda usa gravidade maior que a
	# subida (fall_gravity_multiplier), então converte pela altura, não pela
	# velocidade. Altura de volta = r² × altura da queda.
	var fall_height := impact * impact / (2.0 * profile.get_jump_gravity() * profile.fall_gravity_multiplier)
	launch(r * r * fall_height)
	bounced.emit(velocity.y)


## Atrito da superfície sob os pés (0 = normal, 1 = gelo), lido da meta
## "friction" do objeto (definida pelos elementos originais ou pelo editor).
func get_floor_friction() -> float:
	if not is_on_floor():
		return 0.0
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.6:
			var obj := c.get_collider()
			if obj and obj.has_meta(&"friction"):
				return clampf(float(obj.get_meta(&"friction")), 0.0, 1.0)
	return 0.0


## Objeto em que o personagem está apoiado (ou null).
func get_floor_object() -> Object:
	if not is_on_floor():
		return null
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.6:
			return c.get_collider()
	return null


## Giro do controle clássico, com os valores do original: acelera até
## turn_speed_deg e desacelera ao soltar.
func _update_tank_turn(delta: float) -> void:
	var input := -intent.move.x
	var max_rate := deg_to_rad(profile.turn_speed_deg)
	if absf(input) > 0.01:
		turn_velocity = clampf(turn_velocity + input * deg_to_rad(profile.turn_acceleration_deg) * delta,
			-max_rate * absf(input), max_rate * absf(input))
	else:
		turn_velocity = move_toward(turn_velocity, 0.0, deg_to_rad(profile.turn_deceleration_deg) * delta)
	facing_yaw = wrapf(facing_yaw + turn_velocity * delta + _pending_turn, -PI, PI)
	_pending_turn = 0.0
	visual.rotation.y = facing_yaw


## Reposiciona o personagem (spawn, checkpoint, respawn) zerando todo o estado.
func teleport(xform: Transform3D) -> void:
	global_transform = Transform3D(Basis.IDENTITY, xform.origin)
	facing_yaw = xform.basis.get_euler().y
	visual.rotation.y = facing_yaw
	velocity = Vector3.ZERO
	turn_velocity = 0.0
	_pending_turn = 0.0
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	is_skidding = false
	# Atualiza o contato com o chão já na nova posição; sem isso, is_on_floor()
	# refletiria o local antigo no próximo tick (coyote time indevido no ar).
	move_and_slide()
	_was_on_floor = is_on_floor()
	state_machine.transition(&"Fall")
	reset_physics_interpolation()


# --- Pós-movimento -------------------------------------------------------------

func _after_move() -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		var impact := maxf(-_prev_velocity.y, 0.0)
		visual.play_land(clampf(impact / profile.hard_landing_speed, 0.0, 1.5))
		landed.emit(impact)
		Events.player_landed.emit(self, impact)
		_try_bounce(impact)
	_was_on_floor = on_floor


func _update_facing(delta: float) -> void:
	if uses_tank_controls():
		_update_tank_turn(delta)
		return
	if is_skidding:
		return  # continua olhando para a direção antiga enquanto derrapa
	var look := get_move_direction()
	if look.length_squared() < 0.01:
		var h := Vector3(velocity.x, 0.0, velocity.z)
		look = h if h.length() > 0.5 and not is_on_floor() else Vector3.ZERO
	if look != Vector3.ZERO:
		var target_yaw := atan2(-look.x, -look.z)
		facing_yaw = lerp_angle(facing_yaw, target_yaw, 1.0 - exp(-profile.rotation_speed * delta))
	visual.rotation.y = facing_yaw
