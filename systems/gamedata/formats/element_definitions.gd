class_name ElementDefinitions
extends RefCounted
## Parser de data\elements.txt (catálogo de peças das fases originais).
## Lógica do SC1 portada do ReverseSanta (elems.cc, MIT — ver third_party/).
## Sintaxe do SC2 (engenharia reversa própria, ver docs/RELATORIO_TECNICO.md):
## blocos PHYSIC_BODY com formas de colisão do NovodeX/PhysX, TYPE com
## parâmetros, RADIUS com dois valores, MISC, CHILD, SOUND, RANGE e marcadores.
##
## Formato (texto, campos separados por tab):
##   ELEMENT        "TROLL"
##   TYPE           ENEMY
##   FILE           "gfx\winter_troll_000.ani"
##   SCALING        1.4
##   ...

enum Type { NONE, PLATFORM, RECTFORM, DECO, ELEVATOR_ENEMY, ELEVATOR, MOVER, JUMPER, ENEMY, EXIT, BONUS, SAVEPOINT, EXTRALIFE,
	# SC2
	WALL, PILLAR, SELF_ROTATING, SELF_MOVING, DYNAMIC, ENEMY_WALKER, ENEMY_SHOOTER, ENEMY_CHASER, BULLET }

## Nome do tipo no arquivo -> enum (a grafia alemã "PLATTFORM" é a original).
const TYPE_NAMES := {
	"PLATTFORM": Type.PLATFORM, "RECTFORM": Type.RECTFORM, "DECO": Type.DECO,
	"ELEVATORENEMY": Type.ELEVATOR_ENEMY, "ELEVATOR": Type.ELEVATOR, "MOVER": Type.MOVER,
	"JUMPER": Type.JUMPER, "ENEMY": Type.ENEMY, "EXIT": Type.EXIT, "BONUS": Type.BONUS,
	"SAVEPOINT": Type.SAVEPOINT, "EXTRALIFE": Type.EXTRALIFE,
	"WALL": Type.WALL, "PILLAR": Type.PILLAR, "SELFROTATING": Type.SELF_ROTATING,
	"SELFMOVING": Type.SELF_MOVING, "DYNAMIC": Type.DYNAMIC, "ENEMY_WL": Type.ENEMY_WALKER,
	"ENEMY_SHOOT": Type.ENEMY_SHOOTER, "ENEMY_HEDGEHOG": Type.ENEMY_CHASER, "BULLET": Type.BULLET,
}

## Marcadores sem valor (SC2).
const FLAGS := ["NOSHADOW", "DYNAMICSHADOWS", "NOROTATION", "NOCAMERACOLLISION", "RANGEISLIFETIME"]

const NUMERIC_FIELDS := {
	"SCALING": "scaling", "RADIUS": "radius", "SPEED": "speed", "JUMPHEIGHT": "jump_height",
	"VERTICALOFFSET": "vertical_offset", "FRICTION": "friction", "ROTATION": "rotation",
	"RANGE": "attack_range",
}

## Forma de colisão de um PHYSIC_BODY (unidades do mundo, eixos do DirectX).
class PhysicShape:
	var kind := "BOX"            ## BOX (meias-medidas), SPHERE (raio), CAPSULE (raio, altura)
	var material := "Standard"
	var size := PackedFloat32Array()
	var position := Vector3.ZERO
	var rotation := Vector3.ZERO ## graus

## Corpo físico (PHYSIC_BODY) referenciado por PHYSIC "nome".
class PhysicBody:
	var name := ""
	var shapes: Array[PhysicShape] = []
	var joint := ""              ## "", REVOLUTE ou PRISMATIC
	var joint_axis := Vector3.ZERO
	var joint_limits := Vector2.ZERO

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
	# --- SC2 ---
	var physic := ""               ## nome do PHYSIC_BODY
	var type_args := PackedFloat32Array()  ## parâmetros após o TYPE
	var radius_2 := 0.0            ## segundo valor de RADIUS
	var radius_y_offset := 0.0
	var attack_range := 0.0         ## RANGE
	var misc := {}                 ## índice -> valor
	var child := ""                ## projétil (CHILD)
	var sounds: Array[Vector3] = []  ## SOUND evento id valor -> (evento, id, valor)
	var flags: PackedStringArray = []
	## 2 = sintaxe do SC2 (escala pela extensão do arquivo).
	var format := 1

	func has_flag(f: String) -> bool:
		return flags.has(f)

	## Escala efetiva. Regra observada pelo ReverseSanta: o arquivo guarda a
	## escala em %, exceto savepoints e inimigos com velocidade.
	func get_scale() -> float:
		if format == 2:
			# SC2: modelos animados (.ani) guardam a escala direta, malhas .x em %.
			return scaling if file.get_extension().to_lower() == "ani" else scaling / 100.0
		if type == Type.SAVEPOINT:
			return scaling
		if (type == Type.ENEMY or type == Type.ELEVATOR_ENEMY) and speed != 0.0:
			return scaling
		return scaling / 100.0

var elements: Dictionary = {}  # nome -> Element
## Ordem dos ELEMENT no arquivo (as fases do SC2 referenciam por índice).
var order: Array[Element] = []
var bodies: Dictionary = {}    # nome -> PhysicBody
## 1 = SC1, 2 = SC2 (detectado pela presença de PHYSIC_BODY/PHYSIC).
var format := 1
var warnings: PackedStringArray = []
## Nomes definidos mais de uma vez (o SC1 original tem 4). Como no ReverseSanta,
## a segunda definição sobrescreve apenas os campos que repete.
var duplicates: PackedStringArray = []


static func parse(text: String) -> ElementDefinitions:
	var defs := ElementDefinitions.new()
	var current: Element = null
	var body: PhysicBody = null
	var shape: PhysicShape = null
	var line_no := 0
	if text.contains("PHYSIC_BODY") or text.contains("\nPHYSIC\t") or text.contains("\nPHYSIC "):
		defs.format = 2
	for raw in text.split("\n"):
		line_no += 1
		var line := raw.replace("\r", "")
		var comment := line.find("//")
		if comment >= 0:
			line = line.substr(0, comment)
		var tok := tokenize(line)
		if tok.is_empty():
			continue
		var key := tok[0]
		var value := tok[tok.size() - 1] if tok.size() > 1 else ""
		match key:
			"ELEMENT":
				var el_name := tok[1] if tok.size() > 1 else ""
				body = null
				if defs.elements.has(el_name):
					current = defs.elements[el_name]
					if not defs.duplicates.has(el_name):
						defs.duplicates.append(el_name)
				else:
					current = Element.new()
					current.name = el_name
					current.format = defs.format
					defs.elements[el_name] = current
				defs.order.append(current)
				continue
			"PHYSIC_BODY":
				body = PhysicBody.new()
				body.name = tok[1] if tok.size() > 1 else ""
				defs.bodies[body.name] = body
				current = null
				shape = null
				continue
			"PHYSIC_SHAPE":
				if body == null:
					defs.warnings.append("PHYSIC_SHAPE fora de um PHYSIC_BODY (linha %d)" % line_no)
					continue
				shape = PhysicShape.new()
				shape.kind = tok[1].to_upper() if tok.size() > 1 else "BOX"
				shape.material = tok[2] if tok.size() > 2 else "Standard"
				for i in range(3, tok.size()):
					shape.size.append(tok[i].to_float())
				body.shapes.append(shape)
				continue
			"PHYSIC_POS", "PHYSIC_ROT":
				if shape == null:
					defs.warnings.append("%s sem PHYSIC_SHAPE (linha %d)" % [key, line_no])
					continue
				var v := _vec(tok, 1)
				if key == "PHYSIC_POS":
					shape.position = v
				else:
					shape.rotation = v
				continue
			"PHYSIC_JOINT":
				if body:
					body.joint = tok[1].to_upper() if tok.size() > 1 else ""
					body.joint_axis = _vec(tok, 2)
					if tok.size() > 6:
						body.joint_limits = Vector2(tok[5].to_float(), tok[6].to_float())
				continue
		if current == null:
			if body == null:
				defs.warnings.append("linha %d fora de um ELEMENT" % line_no)
			continue
		match key:
			"TYPE":
				current.type = TYPE_NAMES.get(tok[1].to_upper() if tok.size() > 1 else "", Type.NONE)
				current.type_args.clear()
				for i in range(2, tok.size()):
					current.type_args.append(tok[i].to_float())
			"FILE":
				current.file = value
			"EFFECT":
				current.effect = value
			"WALKANIM":
				current.walk_anim = value.to_int()
			"PHYSIC":
				current.physic = value
			"CHILD":
				current.child = value
			"RADIUS":
				current.radius = tok[1].to_float() if tok.size() > 1 else 0.0
				current.radius_2 = tok[2].to_float() if tok.size() > 2 else 0.0
			"RADIUS_Y_OFFSET":
				current.radius_y_offset = value.to_float()
			"MISC":
				if tok.size() > 2:
					current.misc[tok[1].to_int()] = tok[2].to_float()
			"SOUND":
				if tok.size() > 3:
					current.sounds.append(Vector3(tok[1].to_float(), tok[2].to_float(), tok[3].to_float()))
			_:
				if FLAGS.has(key):
					if not current.flags.has(key):
						current.flags.append(key)
				elif NUMERIC_FIELDS.has(key):
					current.set(NUMERIC_FIELDS[key], value.to_float())
				else:
					defs.warnings.append("campo desconhecido '%s' (linha %d)" % [key, line_no])
	return defs


## Separa a linha em palavras (espaços/tabs), mantendo "textos entre aspas"
## inteiros e sem as aspas.
static func tokenize(line: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var cur := ""
	var quoted := false
	var has := false
	for ch in line:
		if ch == "\"":
			quoted = not quoted
			has = true
		elif not quoted and (ch == " " or ch == "\t"):
			if has:
				out.append(cur)
			cur = ""
			has = false
		else:
			cur += ch
			has = true
	if has:
		out.append(cur)
	return out


static func _vec(tok: PackedStringArray, from: int) -> Vector3:
	if tok.size() < from + 3:
		return Vector3.ZERO
	return Vector3(tok[from].to_float(), tok[from + 1].to_float(), tok[from + 2].to_float())


## Elemento pela posição no arquivo (fases do SC2).
func get_by_index(i: int) -> Element:
	return order[i] if i >= 0 and i < order.size() else null


## Material do primeiro formato do corpo físico do elemento ("" se não houver).
func get_material(el: Element) -> String:
	var b: PhysicBody = bodies.get(el.physic)
	return b.shapes[0].material if b and not b.shapes.is_empty() else ""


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
