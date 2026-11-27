class_name OriginalLevel
extends RefCounted
## Parser das fases originais (levels\NNN.dat).
## Formato confirmado pelo ReverseSanta (level.hh, MIT) e validado nas 12 fases do SC1:
##   u32 count + count × { char name[32]; vec3 pos_a; vec3 pos_b; u32 rot }   (60 bytes)
## pos_b é o destino de elevadores/movers. rot = passos de 90° somados à ROTATION
## do elemento. Coordenadas no sistema do DirectX (mão esquerda): para o Godot,
## use to_godot() (inverte Z).

const RECORD_SIZE := 60

class Placement:
	var element := ""
	var pos_a := Vector3.ZERO
	var pos_b := Vector3.ZERO
	var rot_steps := 0

var placements: Array[Placement] = []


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
