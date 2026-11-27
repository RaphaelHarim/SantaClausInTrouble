class_name ElementDefinitions
extends RefCounted
## Parser de data\elements.txt (catálogo de peças das fases originais).
## Lógica portada do ReverseSanta (elems.cc, MIT — ver third_party/).
##
## Formato (texto, campos separados por tab):
##   ELEMENT        "TROLL"
##   TYPE           ENEMY
##   FILE           "gfx\winter_troll_000.ani"
##   SCALING        1.4
##   ...

enum Type { NONE, PLATFORM, RECTFORM, DECO, ELEVATOR_ENEMY, ELEVATOR, MOVER, JUMPER, ENEMY, EXIT, BONUS, SAVEPOINT, EXTRALIFE }

## Nome do tipo no arquivo -> enum (a grafia alemã "PLATTFORM" é a original).
const TYPE_NAMES := {
	"PLATTFORM": Type.PLATFORM, "RECTFORM": Type.RECTFORM, "DECO": Type.DECO,
	"ELEVATORENEMY": Type.ELEVATOR_ENEMY, "ELEVATOR": Type.ELEVATOR, "MOVER": Type.MOVER,
	"JUMPER": Type.JUMPER, "ENEMY": Type.ENEMY, "EXIT": Type.EXIT, "BONUS": Type.BONUS,
	"SAVEPOINT": Type.SAVEPOINT, "EXTRALIFE": Type.EXTRALIFE,
}

const NUMERIC_FIELDS := {
	"SCALING": "scaling", "RADIUS": "radius", "SPEED": "speed", "JUMPHEIGHT": "jump_height",
	"VERTICALOFFSET": "vertical_offset", "FRICTION": "friction", "ROTATION": "rotation",
}

class Element:
	var name := ""
	var type: int = Type.NONE
	var file := ""
	var effect := ""
	var scaling := 1.0          ## valor bruto do arquivo
	var radius := 0.0
	var speed := 0.0
	var jump_height := 0.0
	var vertical_offset := 0.0
	var friction := 0.0
	var rotation := 0.0         ## graus
	var walk_anim := 0

	## Escala efetiva. Regra observada pelo ReverseSanta: o arquivo guarda a
	## escala em %, exceto savepoints e inimigos com velocidade. (A validar
	## visualmente contra o original.)
	func get_scale() -> float:
		if type == Type.SAVEPOINT:
			return scaling
		if (type == Type.ENEMY or type == Type.ELEVATOR_ENEMY) and speed != 0.0:
			return scaling
		return scaling / 100.0

var elements: Dictionary = {}  # nome -> Element
var warnings: PackedStringArray = []
## Nomes definidos mais de uma vez (o SC1 original tem 4). Como no ReverseSanta,
## a segunda definição sobrescreve apenas os campos que repete.
var duplicates: PackedStringArray = []


static func parse(text: String) -> ElementDefinitions:
	var defs := ElementDefinitions.new()
	var current: Element = null
	var line_no := 0
	for raw in text.split("\n"):
		line_no += 1
		var line := raw.strip_edges(false, true).replace("\r", "")
		if line.strip_edges() == "" or line.strip_edges().begins_with("//"):
			continue
		var key := line.strip_edges().get_slice("\t", 0).get_slice(" ", 0)
		var value := line.substr(line.rfind("\t") + 1).strip_edges() if line.contains("\t") else ""
		if key == "ELEMENT":
			var el_name := _quoted(line)
			if defs.elements.has(el_name):
				current = defs.elements[el_name]
				if not defs.duplicates.has(el_name):
					defs.duplicates.append(el_name)
			else:
				current = Element.new()
				current.name = el_name
				defs.elements[el_name] = current
			continue
		if current == null:
			defs.warnings.append("linha %d fora de um ELEMENT" % line_no)
			continue
		match key:
			"TYPE":
				current.type = TYPE_NAMES.get(value.to_upper(), Type.NONE)
			"FILE":
				current.file = _quoted(line)
			"EFFECT":
				current.effect = _quoted(line)
			"WALKANIM":
				current.walk_anim = value.to_int()
			_:
				if NUMERIC_FIELDS.has(key):
					current.set(NUMERIC_FIELDS[key], value.to_float())
				else:
					defs.warnings.append("campo desconhecido '%s' (linha %d)" % [key, line_no])
	return defs


func get_element(name: String) -> Element:
	return elements.get(name)


func count_by_type() -> Dictionary:
	var out := {}
	for e: Element in elements.values():
		var t: String = Type.keys()[e.type]
		out[t] = out.get(t, 0) + 1
	return out


static func _quoted(line: String) -> String:
	var a := line.find("\"")
	var b := line.rfind("\"")
	return line.substr(a + 1, b - a - 1) if a >= 0 and b > a else ""
