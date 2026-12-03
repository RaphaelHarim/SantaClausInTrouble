class_name EditorCatalog
extends RefCounted
## Biblioteca unificada de objetos do editor: objetos do próprio projeto
## (sempre disponíveis) + elementos dos jogos originais (quando o jogador
## configurou o xmas.xpk). Cada entrada descreve as propriedades editáveis.

const CATEGORIES: PackedStringArray = [
	"Plataformas prontas", "Plataformas", "Chão", "Paredes", "Pontes", "Rampas", "Obstáculos", "Armadilhas",
	"Inimigos (SC1)", "Inimigos (SC2)", "Colecionáveis", "Presentes", "Checkpoints",
	"Objetos interativos", "Decorações",
]
const SURFACES: PackedStringArray = ["Pedras", "Pedra", "Tijolos", "Telhas", "Madeira", "Reboco", "Neve", "Gelo", "Ferro", "Madeira pintada", "Pinheiro"]
const DIFFICULTIES: PackedStringArray = ["Fácil", "Normal", "Difícil", "Muito difícil"]
const BEHAVIORS: PackedStringArray = ["Padrão do elemento", "Patrulha", "Perseguir o jogador", "Voar em círculos", "Vai e volta (A↔B)",
	"Pular de bloco em bloco", "Parado"]

class Entry:
	var id := ""
	var name := ""
	var category := ""
	var source := ""                 ## "Projeto", "SC1", "SC2"
	var fields: Array[Dictionary] = []  ## {key, label, type, min, max, step, options}
	var defaults := {}
	## "Plataformas prontas": as peças a criar juntas (PlatformPrefabs).
	var prefab: PlatformPrefabs.Prefab

var entries: Array[Entry] = []
var _by_id := {}


static func build(assets: Dictionary) -> EditorCatalog:
	var c := EditorCatalog.new()
	c._add_project_entries()
	for g: String in ["sc1", "sc2"]:
		if assets.has(g):
			c._add_original_entries(assets[g], g, g.to_upper())
	for g: String in ["sc1", "sc2"]:
		if assets.has(g):
			for pf in PlatformPrefabs.extract_all(assets[g]):
				c._add(pf.id, pf.name, "Plataformas prontas", g.to_upper())
				c.get_entry(pf.id).prefab = pf
	return c


func get_entry(id: String) -> Entry:
	return _by_id.get(id)


func in_category(category: String, filter: String = "") -> Array[Entry]:
	var out: Array[Entry] = []
	for e in entries:
		if e.category == category and (filter == "" or e.name.to_lower().contains(filter.to_lower())):
			out.append(e)
	return out


func _add(id: String, name: String, category: String, source: String, fields: Array = [], defaults: Dictionary = {}) -> void:
	var e := Entry.new()
	e.id = id
	e.name = name
	e.category = category
	e.source = source
	e.fields.assign(fields)
	e.defaults = defaults
	entries.append(e)
	_by_id[id] = e


static func f_vec(key: String, label: String) -> Dictionary:
	return {"key": key, "label": label, "type": "vec3"}


static func f_float(key: String, label: String, min_v: float, max_v: float, step: float = 0.1) -> Dictionary:
	return {"key": key, "label": label, "type": "float", "min": min_v, "max": max_v, "step": step}


static func f_bool(key: String, label: String) -> Dictionary:
	return {"key": key, "label": label, "type": "bool"}


static func f_enum(key: String, label: String, options: PackedStringArray) -> Dictionary:
	return {"key": key, "label": label, "type": "enum", "options": options}


func _add_project_entries() -> void:
	var block_fields: Array[Dictionary] = [f_vec("size", "Tamanho"), f_enum("surface", "Superfície", SURFACES), f_bool("snow_cap", "Camada de neve"), f_bool("ice", "Escorregadio (gelo)")]
	_add("custom:block", "Bloco de pedra", "Plataformas", "Projeto", block_fields, {"size": Vector3(4, 1, 4), "surface": 0, "snow_cap": false, "ice": false})
	_add("custom:pillar", "Pilar / chaminé", "Plataformas", "Projeto", block_fields, {"size": Vector3(2, 8, 2), "surface": 2, "snow_cap": true, "ice": false})
	_add("custom:floor", "Chão nevado", "Chão", "Projeto", block_fields, {"size": Vector3(12, 1, 12), "surface": 6, "snow_cap": false, "ice": false})
	_add("custom:wall", "Muro de tijolos", "Paredes", "Projeto", block_fields, {"size": Vector3(6, 3, 0.6), "surface": 2, "snow_cap": true, "ice": false})
	_add("custom:fence", "Cerca", "Paredes", "Projeto", [f_float("length", "Comprimento", 0.5, 40.0, 0.5)], {"length": 4.0})
	_add("custom:bridge", "Ponte de madeira", "Pontes", "Projeto", block_fields, {"size": Vector3(8, 0.3, 2), "surface": 4, "snow_cap": false, "ice": false})
	_add("custom:ramp", "Rampa", "Rampas", "Projeto", block_fields + [f_float("incline", "Inclinação (°)", 0.0, 45.0, 1.0)],
		{"size": Vector3(3, 0.5, 6), "surface": 4, "snow_cap": false, "ice": false, "incline": 20.0})
	_add("custom:ice", "Placa de gelo", "Obstáculos", "Projeto", block_fields, {"size": Vector3(6, 0.5, 6), "surface": 7, "snow_cap": false, "ice": true})
	_add("custom:fire", "Fogueira", "Armadilhas", "Projeto", [f_vec("size", "Tamanho")], {"size": Vector3(2, 0.5, 2)})
	_add("custom:present", "Presente", "Presentes", "Projeto",
		[f_enum("tier", "Tipo", PackedStringArray(["Roxo (10 × fase)", "Amarelo (40 × fase)", "Colorido (90 × fase)"]))], {"tier": 0})
	_add("custom:extralife", "Vida extra", "Colecionáveis", "Projeto", [], {})
	_add("custom:checkpoint", "Ponto de salvamento", "Checkpoints", "Projeto", [], {})
	_add("custom:exit", "Saída da fase", "Objetos interativos", "Projeto", [], {})
	_add("custom:jumper", "Trampolim", "Objetos interativos", "Projeto", [], {})
	_add("custom:rubber", "Bloco de borracha", "Objetos interativos", "Projeto",
		[f_vec("size", "Tamanho"), f_float("bounce", "Elasticidade", 0.3, 0.95, 0.05)],
		{"size": Vector3(3, 1, 3), "bounce": OriginalLevelBuilder.MAX_BOUNCE})
	_add("custom:mover", "Plataforma móvel", "Objetos interativos", "Projeto",
		[f_vec("size", "Tamanho"), f_vec("offset", "Destino (relativo)"), f_float("speed", "Velocidade", 0.5, 20.0), f_enum("mode", "Movimento", PackedStringArray(["Contínuo", "Ao pisar (ida e volta)"]))],
		{"size": Vector3(3, 0.5, 3), "offset": Vector3(0, 0, 8), "speed": 3.3, "mode": 0})
	_add("custom:lamp", "Poste de luz", "Decorações", "Projeto", [], {})
	_add("custom:house", "Casa", "Decorações", "Projeto", [f_vec("size", "Tamanho")], {"size": Vector3(6, 8, 6)})
	_add("custom:tree", "Árvore de Natal", "Decorações", "Projeto", [f_float("height", "Altura", 1.0, 20.0), f_bool("decorated", "Decorada")], {"height": 4.0, "decorated": true})
	_add("custom:gift_pile", "Presente decorativo", "Decorações", "Projeto", [], {})


func _add_original_entries(assets: OriginalAssets, game: String, source: String) -> void:
	var T := ElementDefinitions.Type
	var names: Array = assets.elements.elements.keys()
	names.sort()
	for n: String in names:
		var el := assets.elements.get_element(n)
		if el.type == T.NONE or el.file == "" or n.to_upper().contains("DUMMY"):
			continue
		var upper := n.to_upper()
		var cat := "Decorações"
		var fields: Array[Dictionary] = []
		var defaults := {}
		match el.type:
			T.WALL, T.PILLAR:
				cat = "Paredes"
			T.SELF_ROTATING, T.DYNAMIC:
				cat = "Objetos interativos"
			T.SELF_MOVING:
				cat = "Armadilhas"
			T.BULLET:
				continue
			T.RECTFORM when el.format == 2:
				if upper.contains("RAMP") or upper.contains("SLIDE"):
					cat = "Rampas"
				elif upper.contains("BRIDGE") or upper.contains("BRUECKE"):
					cat = "Pontes"
				elif upper.contains("WALL"):
					cat = "Paredes"
				else:
					cat = "Chão"
			T.RECTFORM:
				if upper.contains("WALL"):
					cat = "Paredes"
				elif el.friction > 0.0:
					cat = "Obstáculos"
				else:
					cat = "Plataformas"
			T.PLATFORM:
				cat = "Chão" if el.format == 1 else "Plataformas"
			T.ELEVATOR, T.MOVER:
				cat = "Objetos interativos"
				fields = [f_vec("offset", "Destino (relativo)"), f_float("speed", "Velocidade", 0.5, 20.0)]
				defaults = {"offset": Vector3(0, 5, 0) if el.type == T.ELEVATOR else Vector3(8, 0, 0), "speed": el.speed}
			T.JUMPER, T.EXIT:
				cat = "Objetos interativos"
			T.ENEMY, T.ELEVATOR_ENEMY, T.ENEMY_WALKER, T.ENEMY_SHOOTER, T.ENEMY_CHASER:
				if upper.contains("FIRE") or upper.contains("PRICKS"):
					cat = "Armadilhas"
				else:
					cat = "Inimigos (%s)" % source
					fields = [f_enum("behavior", "Comportamento", BEHAVIORS), f_float("speed", "Velocidade", 0.2, 15.0),
						f_float("detection", "Área de detecção (m)", 1.0, 60.0, 0.5), f_vec("offset", "Patrulha até (relativo)"),
						f_float("hop", "Altura do salto (m)", 0.5, 8.0, 0.5),
						f_bool("snowballs", "Arremessa bolas de neve"), f_enum("min_difficulty", "Aparece a partir de", DIFFICULTIES)]
					defaults = {"behavior": 0, "speed": el.speed, "detection": 14.0, "offset": Vector3(6, 0, 0),
						"hop": el.jump_height if el.jump_height > 0.0 else (4.0 if upper.begins_with("SCHNEEMANN") else 2.0),
						"snowballs": upper.begins_with("SCHNEEMANN") or el.type == T.ENEMY_SHOOTER, "min_difficulty": 0}
					if el.type == T.ENEMY_SHOOTER or el.type == T.ENEMY_CHASER:
						defaults["detection"] = el.attack_range if el.attack_range > 0.0 else 30.0
			T.BONUS:
				cat = "Presentes"
			T.EXTRALIFE:
				cat = "Colecionáveis"
			T.SAVEPOINT:
				cat = "Checkpoints"
		_add("%s:%s" % [game, n], n, cat, source, fields, defaults)
