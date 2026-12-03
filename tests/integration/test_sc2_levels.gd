extends TestCase
## SC2: elements.txt com PHYSIC_BODY, fases .lvl (índices + trajetos), tabela
## sfx.txt e as peças novas, com um "jogo" sintético gerado aqui.

const PATH := "user://test_sc2.xpk"
const XFormat := preload("res://tests/unit/test_x_format.gd")

## Malha sintética q.x: quadrado de x ∈ [-1, 3], z ∈ [-2, 2] (escala 1 com SCALING 100).
const ELEMENTS := """// comentário
PHYSIC_BODY				"Tile"
PHYSIC_SHAPE BOX		"Grass" 1.50 1.50 1.50
PHYSIC_POS				0.0 -1.50 0.0

PHYSIC_BODY				"IceTile"
PHYSIC_SHAPE BOX		"Ice" 1.50 1.50 1.50

PHYSIC_BODY				"RubberTile"
PHYSIC_SHAPE BOX		"Gummi" 1.50 1.50 1.50

PHYSIC_BODY				"Seesaw"
PHYSIC_SHAPE BOX		"Ramp" 2.25 1.05 6.00
//              joint type     axis		angular limits
PHYSIC_JOINT     REVOLUTE   1.0 0.0 0.0  -0.75 0.75

ELEMENT			"-----"

ELEMENT			"Floor"
FILE			"gfx\\q.x"
SCALING			100
TYPE			RECTFORM
PHYSIC			"Tile"

ELEMENT			"Ice"
FILE			"gfx\\q.x"
SCALING			100
TYPE			RECTFORM
PHYSIC			"IceTile"

ELEMENT			"-----"

ELEMENT			"Log"
FILE			"gfx\\q.x"
SCALING			100
TYPE			SELFROTATING   0     0  0 60  1     0
PHYSIC			"Tile"

ELEMENT   		"Pusher"
FILE			"gfx\\q.x"
SCALING			100
//                         type    richtung   interval   force
TYPE			SELFMOVING   0       1 0 0       2.6        20
PHYSIC			"Tile"

ELEMENT   		"Ramp"
FILE			"gfx\\q.x"
SCALING			100
TYPE			DYNAMIC
PHYSIC			"Seesaw"

ELEMENT			"Penguin only walk"
FILE			"gfx\\q.x"
RADIUS			1.6 0
SCALING			10
SPEED			2.0
WALKANIM		0
TYPE			ENEMY_WL
SOUND			0 22 5.0

ELEMENT			"JETI"
FILE 			"gfx\\q.x"
RADIUS  		1 0
SCALING   		10
TYPE   			ENEMY_SHOOT
RANGE   		10
MISC   			0 2.0
MISC      		1 2.1
CHILD   		"SnowBall"

ELEMENT   		"SnowBall"
FILE			"gfx\\q.x"
RADIUS			0.5 0
SCALING			4
SPEED   		7.5
TYPE   			BULLET
RANGE   		3
RANGEISLIFETIME

ELEMENT			"Pricks"
FILE			"gfx\\q.x"
RADIUS			1.6 0
SCALING			100
TYPE			ENEMY
NOROTATION
NOSHADOW

ELEMENT			"PRESENT A"
FILE			"gfx\\q.x"
RADIUS			1.3 0
SCALING			10
TYPE			BONUS
MISC			0 0
NOCAMERACOLLISION

ELEMENT			"Rubber"
FILE			"gfx\\q.x"
SCALING			100
TYPE			RECTFORM
PHYSIC			"RubberTile"

ELEMENT			"Plattform EXIT"
FILE			"gfx\\q.x"
RADIUS			1.35 0
SCALING			100
TYPE			EXIT
PHYSIC			"Tile"
"""

const MATERIALS := """//         name     statische Reibung    dynamische Reibung   Gewicht/Masse     Elastizität
MATERIAL  "Standard"    1.10                 1.10                1.00				0
MATERIAL  "Grass"       3.35                 3.35                 10				0
MATERIAL  "Ice"         -0.20                 -0.20               25				0
MATERIAL  "Ramp"         0.30                 0.30                0.15				0
MATERIAL  "Gummi"        0.50                 0.50                0.75			   2.5
"""

const SFX := """Add2DSFX 0 "sfx\\klick.wav" 4
Add3DSFX 22 "sfx\\goblin01.wav" 2 35 1
"""

## Índices na ordem dos ELEMENT acima (separadores contam).
const I_FLOOR := 1
const I_ICE := 2
const I_LOG := 4
const I_PUSHER := 5
const I_RAMP := 6
const I_PENGUIN := 7
const I_JETI := 8
const I_PRICKS := 10
const I_PRESENT := 11
const I_RUBBER := 12
const I_EXIT := 13


static func lvl_bytes(records: Array, paths: Dictionary) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(records.size())
	for r: Array in records:
		b.put_u32(r[0])
		for v: Vector3 in [r[1], r[2]]:
			b.put_float(v.x); b.put_float(v.y); b.put_float(v.z)
		b.put_u32(r[3] if r.size() > 3 else 0)
		b.put_32(r[4] if r.size() > 4 else -1)
	b.put_u32(paths.size())
	for id: int in paths:
		var pts: PackedVector3Array = paths[id]
		b.put_u32(id)
		b.put_u16(pts.size())
		for v in pts:
			b.put_float(v.x); b.put_float(v.y); b.put_float(v.z)
	return b.data_array


func _assets(levels: Dictionary) -> OriginalAssets:
	var files := {"data\\elements.txt": ELEMENTS.to_ascii_buffer(), "data\\materials.txt": MATERIALS.to_ascii_buffer(),
		"sfx.txt": SFX.to_ascii_buffer(), "gfx\\q.x": XFormat.x_file_bin()}
	for n: String in levels:
		files[n] = levels[n]
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_buffer(XpkArchive.build(files))
	f.close()
	var a := XpkArchive.new()
	a.open(PATH)
	return OriginalAssets.new(a, "sc2")


func after_each() -> void:
	DirAccess.remove_absolute(PATH)
	ScreenFader.fade_in(0.0)


func test_elements_sc2_syntax() -> void:
	var d := ElementDefinitions.parse(ELEMENTS)
	assert_eq(d.format, 2, "sintaxe do SC2 detectada")
	assert_eq(d.warnings.size(), 0, "sem avisos: %s" % [d.warnings])
	assert_eq(d.order.size(), 14, "ordem inclui separadores repetidos")
	assert_eq(d.get_by_index(I_PENGUIN).name, "Penguin only walk", "índice -> elemento")
	var log := d.get_element("Log")
	assert_eq(log.type, ElementDefinitions.Type.SELF_ROTATING, "tipo novo")
	assert_eq(log.type_args, PackedFloat32Array([0, 0, 0, 60, 1, 0]), "parâmetros do TYPE")
	var body: ElementDefinitions.PhysicBody = d.bodies["Seesaw"]
	assert_eq(body.joint, "REVOLUTE", "junta")
	assert_eq(body.joint_axis, Vector3(1, 0, 0), "eixo da junta")
	assert_eq(body.joint_limits, Vector2(-0.75, 0.75), "limites")
	assert_eq(d.bodies["Tile"].shapes[0].position, Vector3(0, -1.5, 0), "posição da forma")
	assert_eq(d.get_material(d.get_element("Ice")), "Ice", "material")
	var jeti := d.get_element("JETI")
	assert_eq(jeti.attack_range, 10.0, "RANGE")
	assert_eq(jeti.misc, {0: 2.0, 1: 2.1}, "MISC")
	assert_eq(jeti.child, "SnowBall", "CHILD")
	assert_true(d.get_element("Pricks").has_flag("NOROTATION"), "marcadores")
	assert_eq(d.get_element("Penguin only walk").sounds, [Vector3(0, 22, 5)] as Array[Vector3], "SOUND")
	assert_almost(d.get_element("Floor").get_scale(), 1.0, 0.0001, ".x em %")


func test_sc1_syntax_unchanged() -> void:
	var d := ElementDefinitions.parse("ELEMENT\t\"TROLL\"\nTYPE\tENEMY\nFILE\t\"gfx\\troll.ani\"\nSCALING\t1.4\nSPEED\t1.9\n")
	assert_eq(d.format, 1, "SC1")
	assert_almost(d.get_element("TROLL").get_scale(), 1.4, 0.0001, "regra de escala do SC1")


func test_lvl_parse_with_paths_and_truncation() -> void:
	var d := ElementDefinitions.parse(ELEMENTS)
	var bytes := lvl_bytes([[I_FLOOR, Vector3(1, 2, 3), Vector3(4, 5, 6), 2], [I_PENGUIN, Vector3.ZERO, Vector3.ZERO, 0, 7]],
		{7: PackedVector3Array([Vector3(0, 0, 0), Vector3(5, 0, 0)])})
	var lvl := OriginalLevel.parse_file("levels\\000.lvl", bytes, d)
	assert_true(lvl != null, "lida")
	assert_eq(lvl.placements.size(), 2, "registros")
	assert_eq(lvl.placements[0].element, "Floor", "índice resolvido")
	assert_eq(lvl.placements[0].pos_b, Vector3(4, 5, 6), "pos_b")
	assert_eq(lvl.placements[0].rot_steps, 2, "rotação")
	assert_eq(lvl.placements[0].path_id, -1, "sem trajeto")
	assert_eq(lvl.placements[1].path_id, 7, "trajeto")
	assert_eq(lvl.paths[7], PackedVector3Array([Vector3(0, 0, 0), Vector3(5, 0, 0)]), "pontos")
	assert_true(OriginalLevel.parse_file("x.lvl", bytes.slice(0, bytes.size() - 5), d) == null, "trajeto truncado recusado")
	assert_true(OriginalLevel.parse_file("x.lvl", bytes.slice(0, 20), d) == null, "registros truncados recusados")


func test_build_sc2_level() -> void:
	var paths := {3: PackedVector3Array([Vector3(6, 15, 0), Vector3(6, 15, 6), Vector3(10, 15, 6)])}
	var a := _assets({
		"levels\\000.lvl": lvl_bytes([
			[I_FLOOR, Vector3(0, 15, 0), Vector3.ZERO], [I_ICE, Vector3(4, 15, 0), Vector3.ZERO],
			[I_LOG, Vector3(0, 15, 8), Vector3.ZERO], [I_PUSHER, Vector3(0, 15, -8), Vector3.ZERO],
			[I_RAMP, Vector3(-8, 15, 0), Vector3.ZERO], [I_PENGUIN, Vector3(6, 15, 0), Vector3.ZERO, 0, 3],
			[I_JETI, Vector3(12, 15, 0), Vector3.ZERO], [I_PRICKS, Vector3(14, 15, 0), Vector3.ZERO],
			[I_PRESENT, Vector3(2, 16, 0), Vector3.ZERO], [I_EXIT, Vector3(20, 15, 0), Vector3.ZERO],
		], paths),
		"levels\\100.lvl": lvl_bytes([[I_FLOOR, Vector3.ZERO, Vector3.ZERO]], {}),
	})
	assert_eq(a.list_levels(), PackedStringArray(["levels\\000.lvl", "levels\\100.lvl"]), "fases .lvl listadas")
	assert_eq(Main.campaign_level_list(a), PackedStringArray(["levels\\000.lvl"]), "campanha: só fases com saída")
	assert_eq(a.get_sound_path(22), "sfx\\goblin01.wav", "tabela sfx.txt")
	# Campanha unificada: fases do SC1 e depois as do SC2, numa partida só.
	var sc1 := {GameData.Game.SC1: a, GameData.Game.SC2: a}
	var both := Main.build_campaign_steps(GameData.CAMPAIGN_BOTH, sc1, "res://nao_existe")
	assert_eq(both, [[GameData.Game.SC1, "levels\\000.lvl"], [GameData.Game.SC2, "levels\\000.lvl"]], "SC1 e depois SC2")
	assert_eq(Main.build_campaign_steps(GameData.CAMPAIGN_BOTH, {GameData.Game.SC1: a}), [], "precisa dos dois jogos")
	assert_eq(Main.build_campaign_steps(GameData.Game.SC2, {GameData.Game.SC2: a}, "res://nao_existe").size(), 1, "campanha de um jogo só")
	# Fases da comunidade entram depois das do SC2 (e só com o SC2).
	var with_c := Main.build_campaign_steps(GameData.Game.SC2, {GameData.Game.SC2: a})
	assert_eq(with_c.size(), 1 + Main.community_levels().size(), "SC2 + comunidade")
	assert_true(String(with_c[1][1]).begins_with("res://levels/community/"), "comunidade depois da demo")
	assert_eq(Main.build_campaign_steps(GameData.Game.SC1, {GameData.Game.SC1: a}).size(), 1, "SC1 sem comunidade")
	var level := OriginalLevelBuilder.build(a, "levels\\000.lvl")
	assert_true(level != null, "montada")
	for w in a.warnings:
		# A malha sintética não tem textura e o jogo sintético não tem céu.
		assert_true(w.begins_with("textura ausente") or w.contains("himmel"), "aviso inesperado: %s" % w)
	world.add_child(level)
	assert_eq(level.get_spawn_transform().origin, Vector3(0, 16, 0), "início 1 m acima do chão da origem")
	assert_eq(level.get_meta(&"present_count"), 1, "presentes")
	var found := {}
	for n in level.find_children("*", "", true, false):
		if n.has_meta(&"original_element"):
			found[n.get_meta(&"original_element")] = n
	assert_true(found["Log"] is OriginalRotator, "SELFROTATING -> rotator")
	assert_true(found["Pusher"] is OriginalPusher, "SELFMOVING -> empurrador")
	assert_true(found["Ramp"] is OriginalSeesaw, "DYNAMIC -> rampa basculante")
	assert_eq((found["Ramp"] as OriginalSeesaw).limit, 0.75, "limite da junta")
	assert_true(found["Floor"] is StaticBody3D and not found["Floor"].has_meta(&"friction"), "grama não escorrega")
	assert_almost(float(found["Ice"].get_meta(&"friction", 0.0)), 1.0, 0.001, "gelo escorrega")
	var penguin: OriginalEnemy = found["Penguin only walk"]
	assert_eq(penguin.behavior, OriginalEnemy.Behavior.PATH, "segue o trajeto")
	assert_eq(penguin.path.size(), 3, "pontos do trajeto")
	assert_eq(penguin.path[1], Vector3(6, 15, -6), "trajeto convertido para o Godot")
	assert_eq(penguin.sound_paths, PackedStringArray(["sfx\\goblin01.wav"]), "som pelo id")
	var jeti: OriginalEnemy = found["JETI"]
	assert_eq(jeti.behavior, OriginalEnemy.Behavior.SHOOTER, "atirador")
	assert_eq(jeti.shoot_interval, 2.0, "intervalo do MISC 0")
	assert_eq((found["Pricks"] as OriginalEnemy).behavior, OriginalEnemy.Behavior.STATIC, "espinhos parados")
	# Movimento das peças e do inimigo
	var log_basis: Basis = found["Log"].basis
	var pusher_pos: Vector3 = found["Pusher"].position
	var penguin_pos := penguin.position
	var pushed := 0.0
	for i in 16:
		await seconds(0.2)
		pushed = maxf(pushed, (found["Pusher"].position as Vector3).distance_to(pusher_pos))
	assert_false(found["Log"].basis.is_equal_approx(log_basis), "tronco gira")
	assert_gt(pushed, 1.0, "empurrador avança")
	assert_gt(penguin.position.distance_to(penguin_pos), 0.5, "pinguim anda pelo trajeto")
	level.queue_free()
	await physics_frames(2)


func test_seesaw_tilts_under_weight() -> void:
	var sw := OriginalSeesaw.new()
	world.add_child(sw)
	var dummy := Node3D.new()
	world.add_child(dummy)
	dummy.global_position = Vector3(0, 1, 3)
	for i in 60:
		sw.on_player_stand(dummy)
		await physics_frames(1)
	assert_gt(sw._angle, 0.1, "inclina para o lado do peso")
	assert_lt(sw._angle, sw.limit + 0.001, "respeita o limite")
	sw.queue_free()
	dummy.queue_free()


func test_rubber_floor_bounces() -> void:
	var a := _assets({"levels\\000.lvl": lvl_bytes([
		[I_FLOOR, Vector3(0, 0, 0), Vector3.ZERO], [I_RUBBER, Vector3(10, 0, 0), Vector3.ZERO]], {})})
	assert_almost(a.material_elasticity("Gummi"), 2.5, 0.001, "elasticidade lida do materials.txt")
	assert_almost(a.material_elasticity("Grass"), 0.0, 0.001, "grama sem elasticidade")
	var level := OriginalLevelBuilder.build(a, "levels\\000.lvl")
	var rubber: Node = null
	var floor: Node = null
	for n in level.find_children("*", "", true, false):
		if n.get_meta(&"original_element", "") == "Rubber":
			rubber = n
		elif n.get_meta(&"original_element", "") == "Floor":
			floor = n
	assert_almost(float(rubber.get_meta(&"bounce", 0.0)), OriginalLevelBuilder.MAX_BOUNCE, 0.001, "borracha quica")
	assert_false(floor.has_meta(&"bounce"), "chão comum não quica")
	var session := GameSession.new()
	session.level_instance = level
	session.rules = CampaignRules.new()
	world.add_child(session)
	await seconds(0.6)
	var santa := session.player
	santa.scripted_intent = PlayerIntent.new()
	var bounces := []
	santa.bounced.connect(func(v: float) -> void: bounces.append(v))
	# Cai de 6 m sobre a borracha (x = 10 + 1: centro da malha sintética).
	santa.teleport(Transform3D(Basis.IDENTITY, Vector3(11, 6, 0)))
	var peak := -INF
	for i in 150:
		await physics_frames(1)
		if not bounces.is_empty():
			peak = maxf(peak, santa.global_position.y)
	assert_eq(bounces.is_empty(), false, "quicou")
	assert_gt(peak, 3.0, "subiu de volta (pico %.2f m)" % peak)
	assert_lt(peak, 6.0, "sem ganhar energia")
	# No chão comum, a mesma queda não quica.
	bounces.clear()
	santa.teleport(Transform3D(Basis.IDENTITY, Vector3(1, 6, 0)))
	await seconds(1.5)
	assert_true(bounces.is_empty(), "chão comum não quica")
	session.queue_free()
	await physics_frames(2)
