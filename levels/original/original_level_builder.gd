class_name OriginalLevelBuilder
extends RefCounted
## Monta uma fase original (levels\NNN.dat do SC1 ou levels\NNN.lvl do SC2)
## como um nó Level jogável pela mesma GameSession da campanha e do editor.
##
## Regras portadas do ReverseSanta (MIT): transformação dos objetos
## (escala · rotação Y · translação), ponto inicial (0, 1, 0) virado para +X,
## céu "gfx\himmel.x" em (0, -100, 0) com escala 10, e quais tipos são chão.
## Diferença intencional: colisão pela malha real (o ReverseSanta usa só a
## caixa do modelo, sem rotação e sem paredes).

const T := ElementDefinitions.Type
## Tipos sobre os quais o Papai Noel pode andar.
const SOLID_TYPES := [T.PLATFORM, T.RECTFORM, T.ELEVATOR, T.MOVER, T.JUMPER, T.EXIT,
	T.WALL, T.PILLAR, T.SELF_ROTATING, T.SELF_MOVING, T.DYNAMIC]
## Tipos de inimigo (SC1 + SC2).
const ENEMY_TYPES := [T.ENEMY, T.ELEVATOR_ENEMY, T.ENEMY_WALKER, T.ENEMY_SHOOTER, T.ENEMY_CHASER]
## Atrito estático dos materiais do SC2 (data\materials.txt) até onde o chão
## deixa de escorregar; abaixo disso vira "escorregamento" 0..1 (gelo = 1).
const GRIP_FRICTION := 1.1
## Restituição do quique: o PhysX combina a do chão com a do Papai Noel (0) pela
## média e limita a 1; usamos um pouco abaixo de 1 para o quique ir morrendo.
const MAX_BOUNCE := 0.9
const SPAWN := Vector3(0, 1, 0)
const SANTA_MODEL := "gfx\\weihnachtsman_000.ani"
const SC1_PROFILE := preload("res://characters/santa/santa_movement_sc1.tres")
const SPAWN_YAW := -PI * 0.5  # olhando para +X (ReverseSanta: rotação -90° no DirectX)

const GROUP_NAMES := {
	T.PLATFORM: "Platforms", T.RECTFORM: "Platforms", T.EXIT: "Platforms", T.JUMPER: "Platforms",
	T.ELEVATOR: "Movers", T.MOVER: "Movers", T.DECO: "Decoration",
	T.ENEMY: "Enemies", T.ELEVATOR_ENEMY: "Enemies",
	T.BONUS: "Items", T.EXTRALIFE: "Items", T.SAVEPOINT: "Items",
	T.WALL: "Platforms", T.PILLAR: "Platforms", T.SELF_ROTATING: "Movers", T.SELF_MOVING: "Movers",
	T.DYNAMIC: "Movers", T.ENEMY_WALKER: "Enemies", T.ENEMY_SHOOTER: "Enemies", T.ENEMY_CHASER: "Enemies",
}


## Retorna null se a fase não puder ser lida (motivo em assets.warnings).
static func build(assets: OriginalAssets, level_file: String) -> Level:
	var data := assets.read_level(level_file)
	if data == null:
		assets.warnings.append("fase ilegível: %s" % level_file)
		return null
	var level := Level.new()
	level.name = "OriginalLevel_%s" % level_file.get_file().get_basename()
	level.level_id = StringName("%s:%s" % [assets.game_id, level_file.get_file().get_basename()])
	level.display_name = "%s — fase %s" % [assets.game_id.to_upper(), level_file.get_file().get_basename()]

	var groups := {}
	var lowest := INF
	var present_count := 0
	var present_tiers := [0, 0, 0]
	for p in data.placements:
		var el := assets.elements.get_element(p.element)
		if el == null:
			assets.warnings.append("elemento desconhecido: %s" % p.element)
			continue
		var group_name: String = GROUP_NAMES.get(el.type, "Other")
		if not groups.has(group_name):
			var g := Node3D.new()
			g.name = group_name
			level.add_child(g)
			groups[group_name] = g
		var xform := element_transform(el, p)
		var path := PackedVector3Array()
		if p.path_id >= 0 and data.paths.has(p.path_id):
			for v: Vector3 in data.paths[p.path_id]:
				path.append(OriginalLevel.to_godot(v))
		var node := make_element(assets, el, OriginalLevel.to_godot(p.pos_a), OriginalLevel.to_godot(p.pos_b),
			Basis(xform.basis.orthonormalized()), path)
		if node == null:
			continue
		if node is StaticBody3D or node is AnimatableBody3D:
			lowest = minf(lowest, xform.origin.y)
		if el.type == T.BONUS:
			present_count += 1
			present_tiers[present_tier(el)] += 1
		node.set_meta(&"original_element", p.element)
		node.set_meta(&"original_type", el.type)
		node.set_meta(&"original_pos_b", OriginalLevel.to_godot(p.pos_b))
		(groups[group_name] as Node3D).add_child(node)

	add_sky(level, assets)
	add_lighting(level)
	var spawn := Marker3D.new()
	spawn.name = "PlayerSpawn"
	var spawn_pos := spawn_for(assets, data)
	spawn.transform = Transform3D(Basis(Vector3.UP, spawn_yaw_for(assets, data, spawn_pos)), spawn_pos)
	level.add_child(spawn)
	level.spawn_point = spawn
	level.kill_height = (lowest if lowest != INF else 0.0) - 15.0
	# Original: o grito e a queda começam 1 m abaixo do chão da fase (y < −1).
	level.void_height = (lowest if lowest != INF else 0.0) - 1.0
	level.set_meta(&"present_count", present_count)
	level.set_meta(&"present_tiers", present_tiers)
	var base := level_file.get_file().get_basename()
	if assets.game_id == "sc2" and base.is_valid_int():
		level.set_meta(&"time_limit", CampaignRules.sc2_level_time(base.to_int()))
	level.movement_profile = SC1_PROFILE
	level.sound_source = assets
	level.music_source = assets
	var santa_model := assets.instantiate_model(SANTA_MODEL)
	if santa_model:
		var v := OriginalSantaVisual.new()
		v.setup(santa_model)
		level.player_visual = v
	return level


## Cria o nó jogável de um elemento original. Posições/rotação já no espaço
## do Godot. Usado pelas campanhas, pelas fases personalizadas e pelo editor.
static func make_element(assets: OriginalAssets, el: ElementDefinitions.Element, pos_a: Vector3, pos_b: Vector3, rot: Basis,
		path: PackedVector3Array = PackedVector3Array()) -> Node3D:
	var node := _make_element_node(assets, el, pos_a, pos_b, rot, path)
	if node and el.effect != "" and not el.effect.contains("fire"):
		var fx := OriginalEffect.create(assets, el.effect, el.radius * 0.6)
		if fx:
			var mesh := assets.get_mesh(el.file)
			fx.position = Vector3(0, mesh.get_aabb().end.y * el.get_scale() + 0.2 if mesh else 0.5, 0)
			if node is OriginalPickup:
				(node as OriginalPickup).effect = fx
			node.add_child(fx)
	return node


static func _make_element_node(assets: OriginalAssets, el: ElementDefinitions.Element, pos_a: Vector3, pos_b: Vector3, rot: Basis,
		path: PackedVector3Array) -> Node3D:
	if el.type == T.BULLET:
		return null  # projéteis só existem quando arremessados
	var mesh := assets.get_mesh(el.file)
	if mesh == null:
		return null
	var scale := Vector3.ONE * el.get_scale()
	var solid_deco := el.type == T.DECO and el.physic != ""
	match el.type:
		T.PLATFORM, T.RECTFORM, T.WALL, T.PILLAR, T.DECO when el.type != T.DECO or solid_deco:
			var body := StaticBody3D.new()
			_add_solid(body, assets, el, mesh, scale)
			body.transform = Transform3D(rot, pos_a)
			var slip := _slipperiness(assets, el)
			if slip > 0.0:
				body.set_meta(&"friction", slip)
			return body
		T.SELF_ROTATING:
			var r := OriginalRotator.from_args(el.type_args)
			_add_solid(r, assets, el, mesh, scale)
			r.transform = Transform3D(rot, pos_a)
			return r
		T.SELF_MOVING:
			var pu := OriginalPusher.from_args(el.type_args)
			_add_solid(pu, assets, el, mesh, scale)
			pu.transform = Transform3D(rot, pos_a)
			return pu
		T.DYNAMIC:
			var sw := OriginalSeesaw.new()
			var body_def: ElementDefinitions.PhysicBody = assets.elements.bodies.get(el.physic)
			if body_def and body_def.joint == "REVOLUTE":
				sw.axis = Vector3(body_def.joint_axis.x, body_def.joint_axis.y, -body_def.joint_axis.z).normalized()
				if body_def.joint_limits != Vector2.ZERO:
					sw.limit = maxf(absf(body_def.joint_limits.x), absf(body_def.joint_limits.y))
			_add_solid(sw, assets, el, mesh, scale)
			sw.transform = Transform3D(rot, pos_a)
			return sw
		T.ELEVATOR, T.MOVER:
			var mover := OriginalMover.new()
			_add_solid(mover, assets, el, mesh, scale)
			mover.basis = rot
			mover.setup(pos_a, pos_b, el.speed, OriginalMover.Mode.LOOP if el.type == T.ELEVATOR else OriginalMover.Mode.ROUND_TRIP)
			return mover
		T.JUMPER, T.EXIT:
			var trig := OriginalPlatformTrigger.new()
			trig.kind = OriginalPlatformTrigger.Kind.JUMPER if el.type == T.JUMPER else OriginalPlatformTrigger.Kind.EXIT
			_add_solid(trig, assets, el, mesh, scale)
			trig.transform = Transform3D(rot, pos_a)
			return trig
		T.ENEMY, T.ELEVATOR_ENEMY, T.ENEMY_WALKER, T.ENEMY_SHOOTER, T.ENEMY_CHASER:
			if el.type == T.ENEMY and el.name.to_upper().contains("FIRE"):
				var fire := OriginalPlatformTrigger.new()
				fire.kind = OriginalPlatformTrigger.Kind.FIRE
				_add_solid(fire, assets, el, mesh, scale)
				fire.transform = Transform3D(rot, pos_a)
				var aabb := mesh.get_aabb()
				fire.add_flames(aabb.end.y * scale.y + 0.1, maxf(aabb.size.x, aabb.size.z) * scale.x)
				return fire
			return _make_enemy(assets, el, pos_a, pos_b, rot, mesh, scale, path)
		T.BONUS, T.EXTRALIFE, T.SAVEPOINT:
			var pick := OriginalPickup.new()
			pick.kind = {T.BONUS: OriginalPickup.Kind.PRESENT, T.EXTRALIFE: OriginalPickup.Kind.EXTRA_LIFE,
				T.SAVEPOINT: OriginalPickup.Kind.SAVEPOINT}[el.type]
			pick.radius = maxf(el.radius, 0.6)
			if el.type == T.BONUS:
				pick.tier = present_tier(el)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.scale = scale
			pick.add_child(mi)
			pick.visual = mi
			pick.transform = Transform3D(rot, pos_a)
			return pick
	var deco := MeshInstance3D.new()
	deco.mesh = mesh
	deco.transform = Transform3D(rot.scaled(scale), pos_a)
	return deco


## Tipo do presente: o executável do SC2 lê o valor de "MISC 0 n" (0 = A, 1 = B, 2 = C) para
## escolher o som (present_01/02/03) e o contador; vale 10, 40 ou 90 × fase.
static func present_tier(el: ElementDefinitions.Element) -> int:
	return clampi(int(el.misc.get(0, 0.0)), 0, 2)


static func _add_solid(body: CollisionObject3D, assets: OriginalAssets, el: ElementDefinitions.Element, mesh: ArrayMesh, scale: Vector3) -> void:
	var bounce := bounciness(assets, el)
	if bounce > 0.0:
		body.set_meta(&"bounce", bounce)
	var cs := CollisionShape3D.new()
	cs.shape = assets.get_collision_shape(el.file)
	cs.scale = scale
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = scale
	body.add_child(mi)


## Quique 0..MAX_BOUNCE do chão pelo material do PHYSIC_BODY (SC2, ex.: "Gummi").
static func bounciness(assets: OriginalAssets, el: ElementDefinitions.Element) -> float:
	var mat := assets.elements.get_material(el)
	if mat == "":
		return 0.0
	return clampf(assets.material_elasticity(mat) * 0.5, 0.0, MAX_BOUNCE)


## Escorregamento 0..1 do chão: FRICTION do SC1 ou material do PHYSIC_BODY do SC2.
static func _slipperiness(assets: OriginalAssets, el: ElementDefinitions.Element) -> float:
	if el.friction > 0.0:
		return el.friction
	var mat := assets.elements.get_material(el)
	if mat == "":
		return 0.0
	var mu: float = assets.material_friction(mat)
	return clampf(1.0 - mu / GRIP_FRICTION, 0.0, 1.0)


static func _make_enemy(assets: OriginalAssets, el: ElementDefinitions.Element, pos_a: Vector3, pos_b: Vector3, rot: Basis,
		mesh: ArrayMesh, scale: Vector3, path: PackedVector3Array = PackedVector3Array()) -> OriginalEnemy:
	var e := OriginalEnemy.new()
	var upper := el.name.to_upper()
	e.speed = maxf(el.speed, 0.5)
	e.radius = maxf(el.radius, 0.8)
	e.hop_height = el.jump_height
	e.vertical_offset = el.vertical_offset
	e.point_a = pos_a
	e.point_b = pos_b
	e.sound_source = assets
	if el.type == T.ELEVATOR_ENEMY:
		e.behavior = OriginalEnemy.Behavior.SHUTTLE
	elif el.type == T.ENEMY_SHOOTER:
		e.behavior = OriginalEnemy.Behavior.SHOOTER
		e.shoot_interval = maxf(float(el.misc.get(0, 2.0)), 0.5)
		e.detection_range = el.attack_range
	elif el.type == T.ENEMY_CHASER:
		e.behavior = OriginalEnemy.Behavior.CHASER
		e.detection_range = el.attack_range if el.attack_range > 0.0 else 14.0
	elif el.format == 2 and el.type == T.ENEMY:
		e.behavior = OriginalEnemy.Behavior.STATIC
	elif path.size() >= 2:
		e.behavior = OriginalEnemy.Behavior.PATH
		e.path = path
	elif el.jump_height > 0.0 and el.format == 2:
		e.behavior = OriginalEnemy.Behavior.HOPPER
	elif upper.begins_with("RAVEN"):
		e.behavior = OriginalEnemy.Behavior.FLYER
	elif upper.begins_with("SCHNEEMANN") or (el.jump_height > 0.0 and el.format != 2):
		# Executável: inimigo com JUMPHEIGHT anda de bloco em bloco em saltos.
		e.behavior = OriginalEnemy.Behavior.HOPPER
		e.hop_height = el.jump_height if el.jump_height > 0.0 else 4.0
	else:
		# Troll e corvo (RABE: VERTICAL_OFFSET 1) andam de bloco em bloco.
		e.behavior = OriginalEnemy.Behavior.PATROL
	# Sons do SC1 ligados a eventos (passo, salto, ponta do trajeto), como no
	# executável: troll 3/8 por bloco; boneco de neve sempre no salto; corvo 1/2
	# nas pontas do trajeto de elevador.
	if el.format != 2:
		e.event_sounds = true
		if upper.begins_with("RABE"):
			e.sound_paths = PackedStringArray(["sfx\\crow01.wav", "sfx\\crow02.wav", "sfx\\crow03.wav"])
			e.sound_chance = 0.5 if e.behavior == OriginalEnemy.Behavior.SHUTTLE else 0.375
		elif e.behavior == OriginalEnemy.Behavior.HOPPER or upper.begins_with("SCHNEEMANN"):
			e.sound_paths = PackedStringArray(["sfx\\snow01.wav"])
			e.sound_chance = 1.0 if e.behavior == OriginalEnemy.Behavior.HOPPER else 0.5
		else:
			e.sound_paths = PackedStringArray(["sfx\\goblin01.wav", "sfx\\goblin02.wav", "sfx\\goblin03.wav"])
			e.sound_chance = 0.375 if e.behavior == OriginalEnemy.Behavior.PATROL else 0.5
		e.sound_range = assets.get_sound_range_for_path(e.sound_paths[0], 60.0)
	if not el.sounds.is_empty():
		# SC2: SOUND evento id valor, com id da tabela sfx.txt (evento 0 = ambiente).
		var paths: PackedStringArray = []
		for snd: Vector3 in el.sounds:
			var sp := assets.get_sound_path(int(snd.y))
			if int(snd.x) == 0 and sp != "" and not paths.has(sp):
				paths.append(sp)
		if not paths.is_empty():
			e.sound_paths = paths
	var anim_model := assets.instantiate_model(el.file) if el.file.get_extension().to_lower() == "ani" else null
	if anim_model:
		anim_model.scale = scale
		e.add_child(anim_model)
		e.model = anim_model
		e.animated = anim_model
		e.walk_clip = el.walk_anim if el.walk_anim < anim_model.animation_count else 0
		e.idle_clip = assets.static_animation_index(el.file)
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.scale = scale
		e.add_child(mi)
		e.model = mi
	e.basis = rot
	e.set_meta(&"friction", 0.0)
	return e


## Ponto inicial. SC1: (0, 1, 0) (ReverseSanta). SC2: sobre a origem, 1 m
## acima do chão mais alto ali (nas 5 fases da demo há chão em (0, 15, 0)).
static func spawn_for(assets: OriginalAssets, data: OriginalLevel) -> Vector3:
	if assets.elements.format != 2 or data == null:
		return SPAWN
	var top := -INF
	for p in data.placements:
		var el := assets.elements.get_element(p.element)
		if el == null or not (el.type in SOLID_TYPES or (el.type == T.DECO and el.physic != "")):
			continue
		if Vector2(p.pos_a.x, p.pos_a.z).length() <= 2.0:
			top = maxf(top, p.pos_a.y)
	return Vector3(0, top + 1.0, 0) if top > -INF else SPAWN


## Direção inicial. SC1: +X (ReverseSanta). SC2: não há marcador de início
## nos arquivos; olha para o lado (dos 4) com mais chão nos 18 m à frente.
static func spawn_yaw_for(assets: OriginalAssets, data: OriginalLevel, spawn_pos: Vector3) -> float:
	if assets.elements.format != 2 or data == null:
		return SPAWN_YAW
	var best := SPAWN_YAW
	var best_count := -1
	for i in 4:
		var yaw := SPAWN_YAW + i * PI * 0.5
		var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
		var count := 0
		for p in data.placements:
			var el := assets.elements.get_element(p.element)
			if el == null or not el.type in SOLID_TYPES:
				continue
			var d := OriginalLevel.to_godot(p.pos_a) - spawn_pos
			var along := d.dot(fwd)
			if along > 1.0 and along < 18.0 and absf(d.dot(fwd.cross(Vector3.UP))) < 4.0 and absf(d.y) < 4.0:
				count += 1
		if count > best_count:
			best_count = count
			best = yaw
	return best


## Transformação de um objeto: escala · rotação Y · posição, convertida para o Godot.
static func element_transform(el: ElementDefinitions.Element, p: OriginalLevel.Placement) -> Transform3D:
	var angle := deg_to_rad(el.rotation + p.rot_steps * 90.0)
	var basis := Basis(Vector3.UP, -angle).scaled(Vector3.ONE * el.get_scale())
	return Transform3D(basis, OriginalLevel.to_godot(p.pos_a))


static func add_sky(level: Level, assets: OriginalAssets) -> void:
	var mesh := assets.get_mesh("gfx\\himmel.x")
	if mesh == null:
		return
	var sky := MeshInstance3D.new()
	sky.name = "Sky"
	sky.mesh = mesh
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 10.0), Vector3(0, -100, 0))
	for i in mesh.get_surface_count():
		var src := mesh.surface_get_material(i) as StandardMaterial3D
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if src:
			m.albedo_texture = src.albedo_texture
		sky.set_surface_override_material(i, m)
	level.add_child(sky)


static func add_lighting(level: Level) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.05)
	# Como no original (vídeo da campanha): laterais das plataformas azuis e
	# topos neutros. A luz ambiente vem de um "céu" azul no horizonte e escuro
	# no alto (só para iluminar; o fundo continua sendo a cor e o céu do jogo).
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.1, 0.1, 0.14)
	sky_mat.sky_horizon_color = Color(0.42, 0.44, 1.0)
	sky_mat.ground_horizon_color = Color(0.42, 0.44, 1.0)
	sky_mat.ground_bottom_color = Color(0.08, 0.08, 0.2)
	sky_mat.sky_curve = 0.25
	sky_mat.ground_curve = 0.25
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# O config.txt original liga a neblina (UseFog 1): neblina por distância.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.09, 0.11, 0.24)
	env.fog_depth_begin = 70.0
	env.fog_depth_end = 260.0
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	level.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Light"
	sun.light_energy = 0.85
	sun.light_color = Color(1.0, 0.98, 0.95)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	sun.rotation_degrees = Vector3(-78, -30, 0)
	level.add_child(sun)
