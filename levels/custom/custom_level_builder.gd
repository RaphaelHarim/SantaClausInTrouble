class_name CustomLevelBuilder
extends RefCounted
## Monta uma fase personalizada (CustomLevel) como Level jogável.
## Elementos originais usam OriginalLevelBuilder.make_element — exatamente os
## mesmos objetos, física e comportamentos das campanhas.

const PROJECT_ENV := preload("res://worlds/world1_village/village_night_environment.tres")
const Surface := MaterialLibrary.Surface
const RUBBER_COLOR := Color(0.95, 0.32, 0.38)
## Índices de EditorCatalog.BEHAVIORS (fases salvas guardam o índice).
## Cores dos presentes próprios por tipo (roxo, amarelo, colorido).
const TIER_BOX := [Color(0.5, 0.2, 0.75), Color(0.95, 0.8, 0.15), Color(0.1, 0.75, 0.55)]
const TIER_RIBBON := [Color(1.0, 0.82, 0.3), Color(0.2, 0.4, 0.9), Color(0.95, 0.2, 0.3)]
const BEHAVIOR_MAP := [-1, OriginalEnemy.Behavior.PATROL, OriginalEnemy.Behavior.CHASER, OriginalEnemy.Behavior.FLYER,
	OriginalEnemy.Behavior.SHUTTLE, OriginalEnemy.Behavior.HOPPER, OriginalEnemy.Behavior.STATIC]


## [param assets]: {"sc1": OriginalAssets, ...}. [param preview]: objetos
## congelados (modo edição). [param difficulty]: filtra "aparece a partir de".
static func build(data: CustomLevel, assets: Dictionary, preview: bool = false, difficulty: int = -1) -> Level:
	var level := Level.new()
	level.name = "CustomLevel"
	level.level_id = StringName("custom:%s" % data.id)
	level.display_name = data.name
	var diff := data.difficulty if difficulty < 0 else difficulty
	var objects := Node3D.new()
	objects.name = "Objects"
	level.add_child(objects)
	var lowest := data.spawn_pos.y
	var presents := 0
	var tiers := [0, 0, 0]
	for o in data.objects:
		if int(o["props"].get("min_difficulty", 0)) > diff and not preview:
			continue
		var node := build_object(o, assets)
		if node == null:
			continue
		if preview:
			node.process_mode = Node.PROCESS_MODE_DISABLED
		objects.add_child(node)
		lowest = minf(lowest, (o["pos"] as Vector3).y)
		if node is OriginalPickup and (node as OriginalPickup).kind == OriginalPickup.Kind.PRESENT:
			presents += 1
			tiers[(node as OriginalPickup).tier] += 1

	var sc1: OriginalAssets = assets.get("sc1")
	# "sc2": céu, luz, sons e música do SC2 (fases da comunidade); sem o SC2, cai no SC1.
	if data.environment == "sc2" and assets.has("sc2"):
		sc1 = assets["sc2"]
	elif data.environment == "sc2" and sc1 == null:
		sc1 = assets.get("sc2")
	var use_sc1 := sc1 != null and data.environment != "project"
	if use_sc1:
		OriginalLevelBuilder.add_sky(level, sc1)
		OriginalLevelBuilder.add_lighting(level)
		level.movement_profile = OriginalLevelBuilder.SC1_PROFILE
		level.sound_source = sc1
		if data.music:
			level.music_source = sc1
		if not preview:
			var santa := sc1.instantiate_model(OriginalLevelBuilder.SANTA_MODEL)
			if santa:
				var v := OriginalSantaVisual.new()
				v.setup(santa)
				level.player_visual = v
	else:
		var we := WorldEnvironment.new()
		we.environment = PROJECT_ENV
		level.add_child(we)
		var moon := DirectionalLight3D.new()
		moon.light_color = Color(0.62, 0.7, 1.0)
		moon.light_energy = 0.7
		moon.shadow_enabled = true
		moon.rotation_degrees = Vector3(-50, -30, 0)
		level.add_child(moon)
		if sc1:
			level.sound_source = sc1

	var spawn := Marker3D.new()
	spawn.name = "PlayerSpawn"
	spawn.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(data.spawn_yaw)), data.spawn_pos)
	level.add_child(spawn)
	level.spawn_point = spawn
	level.kill_height = lowest - 15.0
	level.void_height = lowest - 1.0
	level.set_meta(&"present_count", presents)
	level.set_meta(&"present_tiers", tiers)
	return level


## Regras da partida de uma fase personalizada.
static func make_rules(data: CustomLevel) -> CampaignRules:
	var r := CampaignRules.new(data.difficulty as CampaignRules.Difficulty)
	r.config["time"] = data.time_limit
	r.config["all_presents"] = data.require_all_presents
	return r


static func build_object(o: Dictionary, assets: Dictionary) -> Node3D:
	var type: String = o["type"]
	var game := type.get_slice(":", 0)
	var kind := type.substr(game.length() + 1)
	var pos: Vector3 = o["pos"]
	var yaw := deg_to_rad(float(o["yaw"]))
	var scale := float(o["scale"])
	var props: Dictionary = o["props"]
	var node: Node3D
	if game == "custom":
		node = _build_custom(kind, pos, yaw, props)
	elif assets.has(game):
		node = _build_original(assets[game], kind, pos, yaw, props)
	if node == null:
		return null
	if not is_equal_approx(scale, 1.0):
		node.scale = Vector3.ONE * scale
	node.set_meta(&"editor_uid", o["uid"])
	return node


static func _build_original(assets: OriginalAssets, element: String, pos: Vector3, yaw: float, props: Dictionary) -> Node3D:
	var el := assets.elements.get_element(element)
	if el == null:
		return null
	var offset: Vector3 = props.get("offset", Vector3.ZERO)
	var node := OriginalLevelBuilder.make_element(assets, el, pos, pos + offset, Basis(Vector3.UP, yaw))
	if node is OriginalMover:
		(node as OriginalMover).speed = float(props.get("speed", el.speed))
	elif node is OriginalEnemy:
		var e := node as OriginalEnemy
		var b := int(props.get("behavior", 0))
		if b > 0 and b < BEHAVIOR_MAP.size():
			e.behavior = BEHAVIOR_MAP[b]
		e.speed = float(props.get("speed", e.speed))
		e.detection_range = float(props.get("detection", 14.0))
		e.throws_snowballs = bool(props.get("snowballs", false))
	return node


static func _block(size: Vector3, surface: int, snow_cap: bool, collide: bool = true) -> SnowBlock:
	var b := SnowBlock.new()
	b.size = size
	b.surface = clampi(surface, 0, Surface.size() - 1) as MaterialLibrary.Surface
	b.snow_cap = snow_cap
	b.collision_enabled = collide
	return b


## Corpo de gatilho/movimento com um bloco visual e caixa de colisão.
static func _solid_with_block(body: CollisionObject3D, size: Vector3, surface: int) -> void:
	body.add_child(_block(size, surface, false, false))
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = Vector3(0, -size.y * 0.5, 0)
	body.add_child(cs)


static func _build_custom(kind: String, pos: Vector3, yaw: float, props: Dictionary) -> Node3D:
	var basis := Basis(Vector3.UP, yaw)
	var size: Vector3 = props.get("size", Vector3(4, 1, 4))
	var node: Node3D
	match kind:
		"block", "pillar", "floor", "wall", "bridge", "ice":
			var b := _block(size, int(props.get("surface", 0)), bool(props.get("snow_cap", false)))
			if bool(props.get("ice", false)):
				b.set_meta(&"friction", 1.0)
			node = b
		"ramp":
			var r := _block(size, int(props.get("surface", 4)), bool(props.get("snow_cap", false)))
			if bool(props.get("ice", false)):
				r.set_meta(&"friction", 1.0)
			basis = basis * Basis(Vector3.RIGHT, deg_to_rad(float(props.get("incline", 20.0))))
			node = r
		"fence":
			var f := SnowFence.new()
			f.length = float(props.get("length", 4.0))
			node = f
		"fire":
			var fire := OriginalPlatformTrigger.new()
			fire.kind = OriginalPlatformTrigger.Kind.FIRE
			_solid_with_block(fire, size, Surface.IRON)
			fire.add_flames(0.05, maxf(size.x, size.z))
			node = fire
		"exit":
			var ex := OriginalPlatformTrigger.new()
			ex.kind = OriginalPlatformTrigger.Kind.EXIT
			_solid_with_block(ex, Vector3(3, 0.2, 3), Surface.PAINTED_WOOD)
			var star := PresentModel.new()
			star.box_color = Color(1.0, 0.82, 0.3)
			star.ribbon_color = Color(0.8, 0.1, 0.15)
			star.box_size = Vector3(0.8, 0.8, 0.8)
			star.position = Vector3(0, 0.2, 0)
			ex.add_child(star)
			node = ex
		"rubber":
			# Quica como o material "Gummi" do SC2 (meta "bounce", ver Santa._try_bounce).
			var rb := _block(size, Surface.PLASTER, false)
			rb.tint = RUBBER_COLOR
			rb.set_meta(&"bounce", clampf(float(props.get("bounce", OriginalLevelBuilder.MAX_BOUNCE)), 0.0, 0.95))
			node = rb
		"jumper":
			var j := OriginalPlatformTrigger.new()
			j.kind = OriginalPlatformTrigger.Kind.JUMPER
			_solid_with_block(j, Vector3(2, 0.2, 2), Surface.IRON)
			node = j
		"mover":
			var m := OriginalMover.new()
			_solid_with_block(m, size, Surface.WOOD)
			m.basis = basis
			m.setup(pos, pos + (props.get("offset", Vector3(0, 0, 8)) as Vector3), float(props.get("speed", 3.3)),
				OriginalMover.Mode.LOOP if int(props.get("mode", 0)) == 0 else OriginalMover.Mode.ROUND_TRIP)
			return m
		"present", "extralife", "checkpoint":
			var p := OriginalPickup.new()
			p.kind = {"present": OriginalPickup.Kind.PRESENT, "extralife": OriginalPickup.Kind.EXTRA_LIFE,
				"checkpoint": OriginalPickup.Kind.SAVEPOINT}[kind]
			p.radius = 0.9
			var visual: Node3D
			if kind == "checkpoint":
				visual = _flag()
			else:
				var gift := PresentModel.new()
				if kind == "extralife":
					gift.box_color = Color(0.15, 0.6, 0.25)
					gift.ribbon_color = Color(0.95, 0.95, 0.9)
				else:
					# Tipos do SC2/HD: roxo, amarelo e colorido.
					p.tier = clampi(int(props.get("tier", 0)), 0, 2)
					gift.box_color = TIER_BOX[p.tier]
					gift.ribbon_color = TIER_RIBBON[p.tier]
				visual = gift
			p.add_child(visual)
			p.visual = visual
			node = p
		"lamp":
			node = LampPost.new()
		"house":
			var h := SnowHouse.new()
			h.size = size if props.has("size") else Vector3(6, 8, 6)
			node = h
		"tree":
			var t := ChristmasTree.new()
			t.height = float(props.get("height", 4.0))
			t.decorated = bool(props.get("decorated", true))
			node = t
		"gift_pile":
			node = PresentModel.new()
		_:
			return null
	node.transform = Transform3D(basis, pos)
	return node


## Bandeira do ponto de salvamento (só visual, sem colisão).
static func _flag() -> Node3D:
	var root := Node3D.new()
	var pole := MeshInstance3D.new()
	pole.mesh = PropUtil.cylinder(0.05, 0.05, 1.8, 8)
	pole.material_override = MaterialLibrary.flat(Color(0.85, 0.85, 0.9), 0.4, 0.6)
	pole.position = Vector3(0, 0.9, 0)
	root.add_child(pole)
	var cloth := MeshInstance3D.new()
	cloth.mesh = PropUtil.box(Vector3(0.7, 0.45, 0.04))
	cloth.material_override = MaterialLibrary.flat(Color(0.3, 0.95, 0.45), 0.6, 0.0, 1.5)
	cloth.position = Vector3(0.38, 1.55, 0)
	root.add_child(cloth)
	return root
