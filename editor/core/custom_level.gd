class_name CustomLevel
extends RefCounted
## Fase personalizada (formato próprio .sclvl, JSON versionado).
##
## Cada objeto guarda: uid, tipo ("custom:block", "sc1:TROLL"...), posição,
## rotação Y (graus), escala, propriedades e grupo. As coordenadas já estão
## no espaço do Godot. Elementos "sc1:"/"sc2:" exigem os arquivos do jogo
## correspondente na máquina de quem joga (nada é embutido no arquivo).

const FORMAT := "sclvl"
const VERSION := 1
const MAX_OBJECTS := 20000

var id := ""
var name := "Nova fase"
var description := ""
var author := ""
var difficulty := 1          ## CampaignRules.Difficulty
var environment := "auto"    ## auto | sc1 | sc2 | project
var music := true
var time_limit := 420.0
var require_all_presents := false
var spawn_pos := Vector3(0, 1, 0)
var spawn_yaw := 0.0         ## graus
var objects: Array[Dictionary] = []
var next_uid := 1
var next_group := 1

static var last_error := ""


static func create(level_name: String = "Nova fase") -> CustomLevel:
	var l := CustomLevel.new()
	l.id = new_id()
	l.name = level_name
	return l


static func new_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return "%08x%08x" % [Time.get_unix_time_from_system(), rng.randi()]


## Adiciona um objeto e retorna o uid.
func add_object(type: String, pos: Vector3, yaw: float = 0.0, scale: float = 1.0, props: Dictionary = {}) -> int:
	var uid := next_uid
	next_uid += 1
	objects.append({"uid": uid, "type": type, "pos": pos, "yaw": yaw, "scale": scale, "props": props.duplicate(true), "group": 0})
	return uid


func find(uid: int) -> Dictionary:
	for o in objects:
		if o["uid"] == uid:
			return o
	return {}


func remove(uid: int) -> void:
	for i in objects.size():
		if objects[i]["uid"] == uid:
			objects.remove_at(i)
			return


func count_type_prefix(prefix: String) -> int:
	var n := 0
	for o in objects:
		if String(o["type"]).begins_with(prefix):
			n += 1
	return n


## Jogos originais necessários para jogar esta fase (ex.: ["sc1"]).
func required_games() -> PackedStringArray:
	var out: PackedStringArray = []
	for o in objects:
		var t: String = o["type"]
		var game := t.get_slice(":", 0)
		if game != "custom" and not out.has(game):
			out.append(game)
	return out


# --- Serialização -------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var objs: Array = []
	for o in objects:
		var p: Vector3 = o["pos"]
		objs.append({"uid": o["uid"], "type": o["type"], "pos": [p.x, p.y, p.z], "yaw": o["yaw"],
			"scale": o["scale"], "props": _props_to_json(o["props"]), "group": o["group"]})
	return {
		"format": FORMAT, "version": VERSION, "id": id, "name": name, "description": description,
		"author": author, "difficulty": difficulty, "environment": environment, "music": music,
		"time_limit": time_limit, "require_all_presents": require_all_presents,
		"spawn": {"pos": [spawn_pos.x, spawn_pos.y, spawn_pos.z], "yaw": spawn_yaw},
		"next_uid": next_uid, "next_group": next_group, "objects": objs,
	}


func to_json() -> String:
	return JSON.stringify(to_dict(), "\t")


static func from_json(text: String) -> CustomLevel:
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		last_error = "arquivo não é uma fase válida (JSON inválido)"
		return null
	return from_dict(parsed)


static func from_dict(d: Dictionary) -> CustomLevel:
	last_error = ""
	if d.get("format", "") != FORMAT:
		last_error = "formato desconhecido"
		return null
	if int(d.get("version", 0)) > VERSION:
		last_error = "fase criada em uma versão mais nova do jogo (v%d)" % d.get("version")
		return null
	var raw_objects: Variant = d.get("objects", [])
	if typeof(raw_objects) != TYPE_ARRAY or (raw_objects as Array).size() > MAX_OBJECTS:
		last_error = "lista de objetos inválida"
		return null
	var l := CustomLevel.new()
	l.id = str(d.get("id", new_id()))
	l.name = str(d.get("name", "Sem nome")).left(80)
	l.description = str(d.get("description", "")).left(1000)
	l.author = str(d.get("author", "")).left(80)
	l.difficulty = clampi(int(d.get("difficulty", 1)), 0, 3)
	l.environment = str(d.get("environment", "auto")) if str(d.get("environment", "auto")) in ["auto", "sc1", "sc2", "project"] else "auto"
	l.music = bool(d.get("music", true))
	l.time_limit = clampf(float(d.get("time_limit", 420.0)), 30.0, 3600.0)
	l.require_all_presents = bool(d.get("require_all_presents", false))
	var spawn: Dictionary = d.get("spawn", {}) if typeof(d.get("spawn")) == TYPE_DICTIONARY else {}
	var sp: Variant = _vec(spawn.get("pos"))
	if sp == null:
		last_error = "ponto inicial inválido"
		return null
	l.spawn_pos = sp
	l.spawn_yaw = float(spawn.get("yaw", 0.0))
	var max_uid := 0
	for raw: Variant in raw_objects:
		if typeof(raw) != TYPE_DICTIONARY:
			last_error = "objeto inválido"
			return null
		var o: Dictionary = raw
		var pos: Variant = _vec(o.get("pos"))
		var type := str(o.get("type", ""))
		if pos == null or not type.contains(":"):
			last_error = "objeto com tipo ou posição inválidos"
			return null
		var uid := int(o.get("uid", 0))
		if uid <= 0:
			last_error = "objeto sem identificador"
			return null
		max_uid = maxi(max_uid, uid)
		var props: Dictionary = o.get("props", {}) if typeof(o.get("props")) == TYPE_DICTIONARY else {}
		l.objects.append({"uid": uid, "type": type, "pos": pos, "yaw": float(o.get("yaw", 0.0)),
			"scale": clampf(float(o.get("scale", 1.0)), 0.05, 50.0), "props": _props_from_json(props),
			"group": int(o.get("group", 0))})
	l.next_uid = maxi(int(d.get("next_uid", 1)), max_uid + 1)
	l.next_group = maxi(int(d.get("next_group", 1)), 1)
	return l


func clone() -> CustomLevel:
	return CustomLevel.from_dict(to_dict())


static func _vec(v: Variant) -> Variant:
	if typeof(v) == TYPE_ARRAY and (v as Array).size() == 3:
		var a: Array = v
		for x: Variant in a:
			if typeof(x) != TYPE_FLOAT and typeof(x) != TYPE_INT:
				return null
		return Vector3(a[0], a[1], a[2])
	return null


## Propriedades vetoriais viram {"v3": [x,y,z]} no JSON.
static func _props_to_json(props: Dictionary) -> Dictionary:
	var out := {}
	for k: String in props:
		var v: Variant = props[k]
		out[k] = {"v3": [v.x, v.y, v.z]} if v is Vector3 else v
	return out


static func _props_from_json(props: Dictionary) -> Dictionary:
	var out := {}
	for k: String in props:
		var v: Variant = props[k]
		if typeof(v) == TYPE_DICTIONARY and (v as Dictionary).has("v3"):
			var vec: Variant = _vec(v["v3"])
			if vec != null:
				out[k] = vec
		elif typeof(v) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING]:
			out[k] = v
	return out
