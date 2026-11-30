class_name OriginalLevel
extends RefCounted
## Parser das fases originais: levels\NNN.dat (SC1) e levels\NNN.lvl (SC2).
## Formato confirmado pelo ReverseSanta (level.hh, MIT) e validado nas 12 fases do SC1:
##   u32 count + count × { char name[32]; vec3 pos_a; vec3 pos_b; u32 rot }   (60 bytes)
## pos_b é o destino de elevadores/movers. rot = passos de 90° somados à ROTATION
## do elemento. Coordenadas no sistema do DirectX (mão esquerda): para o Godot,
## use to_godot() (inverte Z).
##
## SC2 (.lvl) — engenharia reversa própria, validada nas 5 fases da demo:
##   u32 count + count × { u32 element_index; vec3 pos_a; vec3 pos_b; u32 rot; i32 path }   (36 bytes)
##   u32 path_count + path_count × { u32 id; u16 n; n × vec3 }
## element_index = posição do ELEMENT no elements.txt; path = trajeto do
## inimigo (-1 = nenhum).

const RECORD_SIZE := 60
const LVL_RECORD_SIZE := 36

class Placement:
	var element := ""
	var pos_a := Vector3.ZERO
	var pos_b := Vector3.ZERO
	var rot_steps := 0
	var path_id := -1

var placements: Array[Placement] = []
## SC2: id -> PackedVector3Array (coordenadas do DirectX).
var paths := {}


## Lê .dat ou .lvl pela extensão. As fases do SC2 precisam do catálogo de elementos.
static func parse_file(file_name: String, data: PackedByteArray, defs: ElementDefinitions) -> OriginalLevel:
	if file_name.get_extension().to_lower() == "lvl":
		return parse_lvl(data, defs)
	return parse(data)


static func parse_lvl(data: PackedByteArray, defs: ElementDefinitions) -> OriginalLevel:
	if data.size() < 4 or defs == null:
		return null
	var count := data.decode_u32(0)
	var end := 4 + count * LVL_RECORD_SIZE
	if count > 100_000 or data.size() < end:
		return null
	var level := OriginalLevel.new()
	for i in count:
		var base := 4 + i * LVL_RECORD_SIZE
		var el := defs.get_by_index(data.decode_u32(base))
		var p := Placement.new()
		p.element = el.name if el else "#%d" % data.decode_u32(base)
		p.pos_a = Vector3(data.decode_float(base + 4), data.decode_float(base + 8), data.decode_float(base + 12))
		p.pos_b = Vector3(data.decode_float(base + 16), data.decode_float(base + 20), data.decode_float(base + 24))
		p.rot_steps = data.decode_u32(base + 28)
		p.path_id = data.decode_s32(base + 32)
		level.placements.append(p)
	if data.size() >= end + 4:
		var n := data.decode_u32(end)
		var o := end + 4
		for i in mini(n, 10_000):
			if o + 6 > data.size():
				return null
			var id := data.decode_u32(o)
			var pts := data.decode_u16(o + 4)
			o += 6
			if o + pts * 12 > data.size():
				return null
			var arr := PackedVector3Array()
			for k in pts:
				arr.append(Vector3(data.decode_float(o), data.decode_float(o + 4), data.decode_float(o + 8)))
				o += 12
			level.paths[id] = arr
	return level


## Retorna null se os dados não forem uma fase válida.
static func parse(data: PackedByteArray) -> OriginalLevel:
	if data.size() < 4:
		return null
	var count := data.decode_u32(0)
	if count > 100_000 or data.size() < 4 + count * RECORD_SIZE:
		return null
	var level := OriginalLevel.new()
	for i in count:
		var base := 4 + i * RECORD_SIZE
		var p := Placement.new()
		var name_bytes := data.slice(base, base + 32)
		var zero := name_bytes.find(0)
		p.element = name_bytes.slice(0, zero if zero >= 0 else 32).get_string_from_ascii()
		p.pos_a = Vector3(data.decode_float(base + 32), data.decode_float(base + 36), data.decode_float(base + 40))
		p.pos_b = Vector3(data.decode_float(base + 44), data.decode_float(base + 48), data.decode_float(base + 52))
		p.rot_steps = data.decode_u32(base + 56)
		level.placements.append(p)
	return level


static func to_godot(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, -v.z)


## Nomes de elementos usados que não existem no catálogo (fase incompatível).
func missing_elements(defs: ElementDefinitions) -> PackedStringArray:
	var out: PackedStringArray = []
	for p in placements:
		if not defs.elements.has(p.element) and not out.has(p.element):
			out.append(p.element)
	return out


func count_by_type(defs: ElementDefinitions) -> Dictionary:
	var out := {}
	for p in placements:
		var e := defs.get_element(p.element)
		var t: String = ElementDefinitions.Type.keys()[e.type] if e else "DESCONHECIDO"
		out[t] = out.get(t, 0) + 1
	return out
