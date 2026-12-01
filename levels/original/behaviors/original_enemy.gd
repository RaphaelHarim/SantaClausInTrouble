class_name OriginalEnemy
extends Node3D
## Inimigos das fases originais com IA por comportamento.
##
##  - PATROL (Troll): portado do ReverseSanta (level.cc, MIT): anda em frente
##    enquanto houver chão e nenhum obstáculo 1,5 m adiante; senão testa as
##    direções em passos de 90°.
##  - HOPPER (Boneco de neve): como no original (vídeo + executável), anda de
##    bloco em bloco em SALTOS com arco de JUMPHEIGHT, reiniciando a animação
##    de pulo e tocando snow01.wav a cada salto; arremessa bolas de neve quando
##    a dificuldade ativa essa regra.
##  - FLYER: circula no ar sobre o ponto inicial (opção do editor).
##  - SHUTTLE (variantes "ELEVATOR"): vai e volta entre A e B (como elevador);
##    o corvo grasna nas pontas do trajeto.
##
## Sons (SC1, como no executável 0x409940–0x4099f3): ligados aos passos, não a
## um relógio. Troll: a cada bloco andado, 3 em 8 de chance de goblin01–03;
## boneco de neve: snow01 em todo salto; corvo: crow01–03 (1 em 2) nas pontas
## do trajeto. Alcance 3D da tabela sfx.txt.
##  - PATH (SC2): segue em laço o trajeto gravado na fase (pinguins, corvos…).
##  - SHOOTER (SC2, ENEMY_SHOOT): parado, vira para o jogador ao alcance e
##    arremessa o projétil (CHILD) a cada MISC 0 segundos.
##  - CHASER (SC2, ENEMY_HEDGEHOG): persegue o jogador dentro de RANGE sem
##    sair do chão.
##  - STATIC (SC2, ENEMY sem velocidade): espinhos — só ferem ao tocar.
## Tocar no inimigo fere o Papai Noel (o ReverseSanta não tem dano; o original tem).

enum Behavior { PATROL, HOPPER, FLYER, SHUTTLE, PATH, SHOOTER, CHASER, STATIC }

const LOOKAHEAD := 1.5
const ANIM_SPEED := 0.5
const WORLD_MASK := 1

var behavior: Behavior = Behavior.PATROL
var speed := 2.0
var radius := 1.6
var hop_height := 0.0
var vertical_offset := 0.0
var point_a := Vector3.ZERO
var point_b := Vector3.ZERO
var throws_snowballs := false
## Distância em que o boneco de neve percebe o jogador (configurável no editor).
var detection_range := 14.0
## Trajeto (PATH), em coordenadas do Godot.
var path := PackedVector3Array()
## Intervalo entre arremessos (SHOOTER).
var shoot_interval := 2.0
var sound_paths: PackedStringArray = []
var sound_source: Object
## Sons ligados a eventos (passo, salto, ponta do trajeto), como no SC1.
## false = sons de ambiente em intervalos aleatórios (SC2).
var event_sounds := false
## Chance de tocar o som em cada evento.
var sound_chance := 0.375
## Alcance do som 3D (m), da tabela sfx.txt.
var sound_range := 60.0
## Tamanho de um "bloco" (passo da patrulha e distância de cada salto).
var step_length := 3.0
## Quantos sons de evento já foram disparados (diagnóstico e testes).
var sound_events := 0
var model: Node3D
## Modelo animado (se houver .ani): anda com walk_clip, parado com idle_clip.
var animated: OriginalModel
var walk_clip := 0
var idle_clip := 0

var _dir := Vector3.FORWARD
var _walking := false
var _hopping := false
var _t := 0.75
var _time := 0.0
var _throw_timer := 2.0
var _sound_timer := 3.0
var _audio: AudioStreamPlayer3D
var _hurt_area: Area3D
var _path_index := 1
var _step_dist := 0.0
var _hop_t := -1.0
var _hop_dur := 1.0
var _hop_from := Vector3.ZERO
var _hop_to := Vector3.ZERO
var _hop_wait := 0.0
var _shuttle_dir := 0.0


func _ready() -> void:
	position = point_a
	if behavior == Behavior.PATH and path.size() >= 2:
		# Começa no ponto do trajeto mais próximo de onde foi colocado.
		var best := 0
		for i in path.size():
			if path[i].distance_squared_to(point_a) < path[best].distance_squared_to(point_a):
				best = i
		position = path[best]
		_path_index = (best + 1) % path.size()
	_time = randf() * 10.0
	_dir = (-basis.z).normalized()
	basis = Basis.IDENTITY
	if model:
		# Modelos originais olham para +Z: looking_at alinha -Z, então usa -d.
		model.basis = Basis.looking_at(-_dir).scaled(model.basis.get_scale())
	_hurt_area = Area3D.new()
	_hurt_area.collision_layer = 1 << 4  # hazards
	_hurt_area.collision_mask = 1 << 1   # player
	_hurt_area.monitorable = false
	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = radius * 0.55
	cs.shape = shape
	cs.position = Vector3(0, radius * 0.55, 0)
	_hurt_area.add_child(cs)
	_hurt_area.body_entered.connect(_on_body_entered)
	add_child(_hurt_area)
	if not sound_paths.is_empty() and sound_source:
		_audio = AudioStreamPlayer3D.new()
		_audio.bus = &"SFX"
		_audio.max_distance = sound_range
		_audio.unit_size = 8.0
		add_child(_audio)
	_sound_timer = randf_range(2.0, 8.0)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(&"player"):
		Events.player_hurt.emit(&"enemy")


func _physics_process(delta: float) -> void:
	_time += delta
	var prev := position
	match behavior:
		Behavior.PATROL:
			_patrol(delta)
		Behavior.HOPPER:
			_hopper(delta)
		Behavior.FLYER:
			_flyer(delta)
		Behavior.SHUTTLE:
			_shuttle(delta)
		Behavior.PATH:
			_follow_path(delta)
		Behavior.SHOOTER:
			_shooter(delta)
		Behavior.CHASER:
			_chase(delta)
	if not event_sounds or behavior in [Behavior.STATIC, Behavior.SHOOTER]:
		_ambient_sound(delta)
	elif behavior in [Behavior.FLYER, Behavior.PATH, Behavior.CHASER]:
		# Sem passos discretos: um evento de som a cada dois blocos percorridos.
		_step_dist += position.distance_to(prev)
		if _step_dist >= step_length * 2.0:
			_step_dist = 0.0
			_event_sound()
	if animated:
		var moving := _walking if behavior == Behavior.PATROL else true
		if behavior == Behavior.HOPPER:
			moving = _hop_t >= 0.0
		elif behavior == Behavior.CHASER:
			moving = _hopping
		elif behavior == Behavior.STATIC:
			moving = false
		# O original toca as animações dos inimigos a 0,5× (0x4095d7).
		animated.play(walk_clip if moving else idle_clip, 0.2, ANIM_SPEED)


func _patrol(delta: float) -> void:
	if not _walking:
		for i in 4:
			var d := _dir.rotated(Vector3.UP, i * PI * 0.5)
			if _can_walk(d):
				_dir = d
				_walking = true
				break
		return
	if not _can_walk(_dir):
		_walking = false
		return
	position += _dir * speed * delta
	_face(_dir, delta)
	_step_dist += speed * delta
	if _step_dist >= step_length:
		_step_dist -= step_length
		_event_sound()


## Boneco de neve: saltos de um bloco ao seguinte, com arco de hop_height.
func _hopper(delta: float) -> void:
	if _hop_t >= 0.0:
		_hop_t = minf(_hop_t + delta / _hop_dur, 1.0)
		var f := _hop_t
		position = _hop_from.lerp(_hop_to, f) + Vector3.UP * (4.0 * hop_height * f * (1.0 - f))
		_face(_hop_to - _hop_from, delta)
		if f >= 1.0:
			_hop_t = -1.0
			_hop_wait = 0.12
		return
	var player := _player()
	if throws_snowballs and player:
		var to := player.global_position - global_position
		if to.length() < detection_range:
			_face(to, delta)
			_throw_timer -= delta
			if _throw_timer <= 0.0:
				_throw_timer = 3.0
				_throw_snowball(player)
	_hop_wait -= delta
	if _hop_wait > 0.0:
		return
	# Como o original: a próxima peça na mesma altura a até 4 m.
	for dist: float in [step_length, step_length * 0.67, step_length * 1.33]:
		for i in 4:
			var d := _dir.rotated(Vector3.UP, i * PI * 0.5)
			var target: Variant = _hop_target(d, dist)
			if target != null:
				_dir = d
				_start_hop(target)
				return
	_hop_wait = 0.5  # sem para onde pular: espera e tenta de novo


func _start_hop(target: Vector3) -> void:
	_hop_from = position
	_hop_to = target
	_hop_dur = maxf(_hop_from.distance_to(_hop_to) / maxf(speed, 0.3), 0.35)
	_hop_t = 0.0
	if animated:
		animated.restart(walk_clip, 0.05, ANIM_SPEED)
	_event_sound()


## Destino de um salto na direção [param d]: o chão a um bloco de distância,
## na mesma altura (como o original, que só passa entre peças de mesma altura).
func _hop_target(d: Vector3, dist: float) -> Variant:
	if not is_inside_tree():
		return null
	var space := get_world_3d().direct_space_state
	var ahead := global_position + d * dist
	var top := maxf(hop_height, 1.0) + 1.0
	var q := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * top, ahead + Vector3.DOWN * 1.5, WORLD_MASK)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return null
	var p: Vector3 = hit["position"]
	if absf(p.y - global_position.y) > 1.0:
		return null
	return get_parent().to_local(p) if get_parent() is Node3D else p


func _flyer(delta: float) -> void:
	var r := maxf(radius * 2.0, 2.5)
	var ang := _time * speed / r
	var offset := Vector3(cos(ang) * r, vertical_offset + sin(_time * 1.7) * 0.4, sin(ang) * r)
	var prev := position
	position = point_a + offset
	_face(position - prev, delta)


func _shuttle(delta: float) -> void:
	var length := point_a.distance_to(point_b)
	if length < 0.05:
		return
	var prev := position
	_t += delta * speed / (2.0 * length)
	position = point_a.lerp(point_b, 0.5 * (1.0 + sin(TAU * _t)))
	_face(position - prev, delta)
	# Pontas do trajeto: o sentido inverte (o corvo grasna).
	var dir := signf(cos(TAU * _t))
	if _shuttle_dir != 0.0 and dir != _shuttle_dir:
		_event_sound()
	_shuttle_dir = dir


func _follow_path(delta: float) -> void:
	if path.size() < 2:
		return
	var target := path[_path_index]
	var to := target - position
	var step := speed * delta
	if to.length() <= step:
		position = target
		_path_index = (_path_index + 1) % path.size()
		return
	position += to.normalized() * step
	_face(to, delta)


func _shooter(delta: float) -> void:
	var player := _player()
	if player == null:
		return
	var to := player.global_position - global_position
	var reach := detection_range if detection_range > 0.0 else 30.0
	if to.length() > reach:
		_throw_timer = minf(_throw_timer, shoot_interval)
		return
	_face(to, delta)
	_throw_timer -= delta
	if _throw_timer <= 0.0:
		_throw_timer = shoot_interval
		_throw_snowball(player)


func _chase(delta: float) -> void:
	var player := _player()
	_hopping = false
	if player == null:
		return
	var to := player.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < detection_range and dist > 0.5:
		var d := to / dist
		_face(d, delta)
		if _can_walk(d):
			position += d * speed * delta
			_hopping = true
		if throws_snowballs:
			_throw_timer -= delta
			if _throw_timer <= 0.0:
				_throw_timer = 3.0
				_throw_snowball(player)


## Há chão adiante e nada bloqueando? (mesma ideia do CheckForward do ReverseSanta)
func _can_walk(d: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var origin := global_position
	var ahead := origin + d * LOOKAHEAD
	var wall := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 0.5, ahead + Vector3.UP * 0.5, WORLD_MASK)
	if not space.intersect_ray(wall).is_empty():
		return false
	var down := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.6, ahead + Vector3.DOWN * 0.6, WORLD_MASK)
	return not space.intersect_ray(down).is_empty()


func _face(d: Vector3, delta: float) -> void:
	d.y = 0.0
	if model == null or d.length_squared() < 0.0001:
		return
	var target := Basis.looking_at(-d.normalized())
	var s := model.basis.get_scale()
	model.basis = model.basis.orthonormalized().slerp(target, clampf(8.0 * delta, 0.0, 1.0)).scaled(s)


func _player() -> Node3D:
	return get_tree().get_first_node_in_group(&"player") as Node3D


func _throw_snowball(target: Node3D) -> void:
	var ball := Snowball.new()
	var from := global_position + Vector3.UP * radius
	var aim := target.global_position + Vector3.UP * 0.9
	get_parent().add_child(ball)
	ball.global_position = from
	ball.launch_towards(aim)


## Som de um evento (passo, salto, ponta do trajeto) com a chance do original.
func _event_sound() -> void:
	if sound_paths.is_empty() or randf() >= sound_chance:
		return
	sound_events += 1
	if _audio == null:
		return
	_audio.stream = sound_source.get_sound(sound_paths[randi() % sound_paths.size()])
	if _audio.stream:
		_audio.play()


func _ambient_sound(delta: float) -> void:
	if _audio == null:
		return
	_sound_timer -= delta
	if _sound_timer <= 0.0:
		_sound_timer = randf_range(4.0, 10.0)
		var player := _player()
		if player and player.global_position.distance_to(global_position) < _audio.max_distance:
			_audio.stream = sound_source.get_sound(sound_paths[randi() % sound_paths.size()])
			if _audio.stream:
				_audio.play()


class Snowball extends Area3D:
	const GRAVITY := 9.81
	var velocity := Vector3.ZERO
	var life := 4.0

	func _ready() -> void:
		collision_layer = 1 << 4
		collision_mask = 1 | (1 << 1)
		var cs := CollisionShape3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.22
		cs.shape = s
		add_child(cs)
		var mi := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = 0.22
		m.height = 0.44
		mi.mesh = m
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.97, 1.0)
		mi.material_override = mat
		add_child(mi)
		body_entered.connect(_on_hit)

	## Trajetória balística com tempo de voo proporcional à distância.
	func launch_towards(target: Vector3) -> void:
		var delta := target - global_position
		var t := clampf(Vector2(delta.x, delta.z).length() / 9.0, 0.4, 1.6)
		velocity = Vector3(delta.x / t, delta.y / t + 0.5 * GRAVITY * t, delta.z / t)

	func _physics_process(delta: float) -> void:
		velocity.y -= GRAVITY * delta
		global_position += velocity * delta
		life -= delta
		if life <= 0.0:
			queue_free()

	func _on_hit(body: Node3D) -> void:
		if body.is_in_group(&"player"):
			Events.player_hurt.emit(&"snowball")
		queue_free()
