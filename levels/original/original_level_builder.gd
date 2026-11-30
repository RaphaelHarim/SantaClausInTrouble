class_name OriginalLevelBuilder
extends RefCounted
## Monta uma fase original (levels\NNN.dat) como um nó Level jogável pela
## mesma GameSession da campanha e do editor.
##
## Regras portadas do ReverseSanta (MIT): transformação dos objetos
## (escala · rotação Y · translação), ponto inicial (0, 1, 0) virado para +X,
## céu "gfx\himmel.x" em (0, -100, 0) com escala 10, e quais tipos são chão.
## Diferença intencional: colisão pela malha real (o ReverseSanta usa só a
## caixa do modelo, sem rotação e sem paredes).

const T := ElementDefinitions.Type
## Tipos sobre os quais o Papai Noel pode andar.
const SOLID_TYPES := [T.PLATFORM, T.RECTFORM, T.ELEVATOR, T.MOVER, T.JUMPER, T.EXIT]
const SPAWN := Vector3(0, 1, 0)
const SANTA_MODEL := "gfx\\weihnachtsman_000.ani"
const SC1_PROFILE := preload("res://characters/santa/santa_movement_sc1.tres")
const SPAWN_YAW := -PI * 0.5  # olhando para +X (ReverseSanta: rotação -90° no DirectX)

const GROUP_NAMES := {
	T.PLATFORM: "Platforms", T.RECTFORM: "Platforms", T.EXIT: "Platforms", T.JUMPER: "Platforms",
	T.ELEVATOR: "Movers", T.MOVER: "Movers", T.DECO: "Decoration",
	T.ENEMY: "Enemies", T.ELEVATOR_ENEMY: "Enemies",
	T.BONUS: "Items", T.EXTRALIFE: "Items", T.SAVEPOINT: "Items",
}


## Retorna null se a fase não puder ser lida (motivo em assets.warnings).
static func build(assets: OriginalAssets, level_file: String) -> Level:
	var data := OriginalLevel.parse(assets.archive.read_file(level_file))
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
		var node := make_element(assets, el, OriginalLevel.to_godot(p.pos_a), OriginalLevel.to_godot(p.pos_b),
			Basis(xform.basis.orthonormalized()))
		if node == null:
			continue
		if node is StaticBody3D or node is AnimatableBody3D:
			lowest = minf(lowest, xform.origin.y)
		if el.type == T.BONUS:
			present_count += 1
		node.set_meta(&"original_element", p.element)
		node.set_meta(&"original_type", el.type)
		node.set_meta(&"original_pos_b", OriginalLevel.to_godot(p.pos_b))
		(groups[group_name] as Node3D).add_child(node)

	add_sky(level, assets)
	add_lighting(level)
	var spawn := Marker3D.new()
	spawn.name = "PlayerSpawn"
	spawn.transform = Transform3D(Basis(Vector3.UP, SPAWN_YAW), SPAWN)
	level.add_child(spawn)
	level.spawn_point = spawn
	level.kill_height = (lowest if lowest != INF else 0.0) - 15.0
	level.set_meta(&"present_count", present_count)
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
static func make_element(assets: OriginalAssets, el: ElementDefinitions.Element, pos_a: Vector3, pos_b: Vector3, rot: Basis) -> Node3D:
	var node := _make_element_node(assets, el, pos_a, pos_b, rot)
	if node and el.effect != "" and not el.effect.contains("fire"):
		var fx := OriginalEffect.create(assets, el.effect, el.radius * 0.6)
		if fx:
			var mesh := assets.get_mesh(el.file)
			fx.position = Vector3(0, mesh.get_aabb().end.y * el.get_scale() + 0.2 if mesh else 0.5, 0)
			if node is OriginalPickup:
				(node as OriginalPickup).effect = fx
			node.add_child(fx)
	return node


static func _make_element_node(assets: OriginalAssets, el: ElementDefinitions.Element, pos_a: Vector3, pos_b: Vector3, rot: Basis) -> Node3D:
	var mesh := assets.get_mesh(el.file)
	if mesh == null:
		return null
	var scale := Vector3.ONE * el.get_scale()
	match el.type:
		T.PLATFORM, T.RECTFORM:
			var body := StaticBody3D.new()
			_add_solid(body, assets, el, mesh, scale)
			body.transform = Transform3D(rot, pos_a)
			if el.friction > 0.0:
				body.set_meta(&"friction", el.friction)
			return body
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
		T.ENEMY, T.ELEVATOR_ENEMY:
			if el.name.to_upper().contains("FIRE"):
				var fire := OriginalPlatformTrigger.new()
				fire.kind = OriginalPlatformTrigger.Kind.FIRE
				_add_solid(fire, assets, el, mesh, scale)
				fire.transform = Transform3D(rot, pos_a)
				var aabb := mesh.get_aabb()
				fire.add_flames(aabb.end.y * scale.y + 0.1, maxf(aabb.size.x, aabb.size.z) * scale.x)
				return fire
			return _make_enemy(assets, el, pos_a, pos_b, rot, mesh, scale)
		T.BONUS, T.EXTRALIFE, T.SAVEPOINT:
			var pick := OriginalPickup.new()
			pick.kind = {T.BONUS: OriginalPickup.Kind.PRESENT, T.EXTRALIFE: OriginalPickup.Kind.EXTRA_LIFE,
				T.SAVEPOINT: OriginalPickup.Kind.SAVEPOINT}[el.type]
			pick.radius = maxf(el.radius, 0.6)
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


static func _add_solid(body: CollisionObject3D, assets: OriginalAssets, el: ElementDefinitions.Element, mesh: ArrayMesh, scale: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = assets.get_collision_shape(el.file)
	cs.scale = scale
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = scale
	body.add_child(mi)


static func _make_enemy(assets: OriginalAssets, el: ElementDefinitions.Element, pos_a: Vector3, pos_b: Vector3, rot: Basis, mesh: ArrayMesh, scale: Vector3) -> OriginalEnemy:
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
	elif upper.begins_with("RABE"):
		e.behavior = OriginalEnemy.Behavior.FLYER
	elif upper.begins_with("SCHNEEMANN"):
		e.behavior = OriginalEnemy.Behavior.HOPPER
	else:
		e.behavior = OriginalEnemy.Behavior.PATROL
	if upper.begins_with("RABE"):
		e.sound_paths = PackedStringArray(["sfx\\crow01.wav", "sfx\\crow02.wav", "sfx\\crow03.wav"])
	elif upper.begins_with("TROLL"):
		e.sound_paths = PackedStringArray(["sfx\\goblin01.wav", "sfx\\goblin02.wav", "sfx\\goblin03.wav"])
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
	env.background_color = Color(0.05, 0.07, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.8)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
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
	sun.light_energy = 0.9
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	sun.rotation_degrees = Vector3(-55, -30, 0)
	level.add_child(sun)
