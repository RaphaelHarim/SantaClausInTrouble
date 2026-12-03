class_name PlatformPrefabs
extends RefCounted
## "Plataformas prontas" do editor: cada plataforma montada das fases originais
## (peças de chão/plataforma encostadas umas nas outras) vira um item da
## biblioteca. Colocar o item cria todas as peças, já agrupadas.
##
## Nada é copiado para o projeto: as peças são lidas da cópia do jogo do jogador
## (as mesmas fases da campanha) quando o editor abre.

## Tipos de peça que formam as plataformas.
const SOLID := [ElementDefinitions.Type.PLATFORM, ElementDefinitions.Type.RECTFORM,
	ElementDefinitions.Type.WALL, ElementDefinitions.Type.PILLAR]
## Folga para considerar duas peças encostadas (m).
const TOUCH := 0.35
## Plataformas com menos peças que isso ficam de fora (peças avulsas já estão na biblioteca).
const MIN_PIECES := 2


class Prefab:
	var id := ""
	var name := ""
	var game := ""
	## Objetos no formato do CustomLevel, com "pos" relativa ao centro do topo.
	var objects: Array[Dictionary] = []
	var size := Vector3.ZERO


static var _cache := {}  # OriginalAssets -> Array[Prefab]


## Plataformas de todas as fases da campanha de [param assets] (guardadas na
## primeira vez: abrir o editor de novo não refaz a leitura).
static func extract_all(assets: OriginalAssets) -> Array[Prefab]:
	if _cache.has(assets):
		return _cache[assets]
	var out: Array[Prefab] = []
	var seen := {}
	var number := 0
	for f in assets.list_levels():
		if not (f.get_file().get_basename().is_valid_int() and assets.level_has_exit(f)):
			continue
		number += 1
		for p in extract(assets, f, number):
			var sig := _signature(p)
			if seen.has(sig):
				continue
			seen[sig] = true
			out.append(p)
	_cache[assets] = out
	return out


## Plataformas de uma fase; [param number] é o número mostrado ("Fase 3").
static func extract(assets: OriginalAssets, level_file: String, number: int) -> Array[Prefab]:
	var out: Array[Prefab] = []
	var data := assets.read_level(level_file)
	if data == null:
		return out
	var pieces: Array[Dictionary] = []  # {type, pos, yaw, box}
	for p in data.placements:
		var el := assets.elements.get_element(p.element)
		if el == null or not (el.type in SOLID) or p.element.to_upper().contains("DUMMY"):
			continue
		var mesh := assets.get_mesh(el.file)
		if mesh == null:
			continue
		var xform := OriginalLevelBuilder.element_transform(el, p)
		pieces.append({"type": "%s:%s" % [assets.game_id, p.element], "pos": xform.origin,
			"yaw": -(el.rotation + p.rot_steps * 90.0), "box": xform * mesh.get_aabb()})
	# Agrupa as peças encostadas (união-busca).
	var parent := range(pieces.size())
	var find := func(i: int) -> int:
		while parent[i] != i:
			parent[i] = parent[parent[i]]
			i = parent[i]
		return i
	for i in pieces.size():
		var a: AABB = (pieces[i]["box"] as AABB).grow(TOUCH)
		for j in range(i + 1, pieces.size()):
			if a.intersects(pieces[j]["box"]):
				var ri: int = find.call(i)
				var rj: int = find.call(j)
				if ri != rj:
					parent[ri] = rj
	var clusters := {}
	for i in pieces.size():
		var r: int = find.call(i)
		if not clusters.has(r):
			clusters[r] = []
		(clusters[r] as Array).append(pieces[i])
	var list: Array = clusters.values()
	list.sort_custom(func(x: Array, y: Array) -> bool: return x.size() > y.size())
	var k := 0
	for c: Array in list:
		if c.size() < MIN_PIECES:
			continue
		k += 1
		var box: AABB = c[0]["box"]
		for pc: Dictionary in c:
			box = box.merge(pc["box"])
		var anchor := Vector3(box.get_center().x, box.end.y, box.get_center().z)
		var pf := Prefab.new()
		pf.game = assets.game_id
		pf.id = "prefab:%s:%s:%d" % [assets.game_id, level_file.get_file().get_basename(), k]
		pf.size = box.size
		pf.name = "Fase %d — plataforma %d (%d peças, %d×%d m)" % [number, k, c.size(), roundi(box.size.x), roundi(box.size.z)]
		for pc: Dictionary in c:
			pf.objects.append({"type": pc["type"], "pos": (pc["pos"] as Vector3) - anchor, "yaw": pc["yaw"], "props": {}})
		out.append(pf)
	return out


static func _signature(p: Prefab) -> String:
	var parts: PackedStringArray = []
	for o in p.objects:
		var v: Vector3 = o["pos"]
		parts.append("%s@%d,%d,%d/%d" % [o["type"], roundi(v.x * 10), roundi(v.y * 10), roundi(v.z * 10), roundi(o["yaw"])])
	parts.sort()
	return "|".join(parts)
