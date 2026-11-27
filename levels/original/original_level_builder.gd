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
	for p in data.placements:
		var el := assets.elements.get_element(p.element)
		if el == null:
			assets.warnings.append("elemento desconhecido: %s" % p.element)
			continue
		var mesh := assets.get_mesh(el.file)
		if mesh == null:
			continue
		var group_name: String = GROUP_NAMES.get(el.type, "Other")
		if not groups.has(group_name):
			var g := Node3D.new()
			g.name = group_name
			level.add_child(g)
			groups[group_name] = g
		var xform := element_transform(el, p)
		var node: Node3D
		if el.type in SOLID_TYPES:
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = assets.get_collision_shape(el.file)
			cs.scale = Vector3.ONE * el.get_scale()
			body.add_child(cs)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.scale = Vector3.ONE * el.get_scale()
			body.add_child(mi)
			body.transform = Transform3D(xform.basis.orthonormalized(), xform.origin)
			node = body
			lowest = minf(lowest, xform.origin.y)
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.transform = xform
			node = mi
		node.set_meta(&"original_element", p.element)
		node.set_meta(&"original_type", el.type)
		node.set_meta(&"original_pos_b", OriginalLevel.to_godot(p.pos_b))
		(groups[group_name] as Node3D).add_child(node)

	_add_sky(level, assets)
	_add_lighting(level)
	var spawn := Marker3D.new()
	spawn.name = "PlayerSpawn"
	spawn.transform = Transform3D(Basis(Vector3.UP, SPAWN_YAW), SPAWN)
	level.add_child(spawn)
	level.spawn_point = spawn
	level.kill_height = (lowest if lowest != INF else 0.0) - 15.0
	return level


## Transformação de um objeto: escala · rotação Y · posição, convertida para o Godot.
static func element_transform(el: ElementDefinitions.Element, p: OriginalLevel.Placement) -> Transform3D:
	var angle := deg_to_rad(el.rotation + p.rot_steps * 90.0)
	var basis := Basis(Vector3.UP, -angle).scaled(Vector3.ONE * el.get_scale())
	return Transform3D(basis, OriginalLevel.to_godot(p.pos_a))


static func _add_sky(level: Level, assets: OriginalAssets) -> void:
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


static func _add_lighting(level: Level) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.8)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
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
