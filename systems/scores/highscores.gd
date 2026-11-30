class_name Highscores
extends RefCounted
## Recordes (top 10) por campanha, em user://highscores.cfg.

const MAX_ENTRIES := 10
static var file_path := "user://highscores.cfg"
## Último nome usado (sugerido na próxima vez).
static var last_name := ""


static func get_entries(game: String) -> Array[Dictionary]:
	var cfg := ConfigFile.new()
	var out: Array[Dictionary] = []
	if cfg.load(file_path) != OK:
		return out
	var raw: Variant = cfg.get_value("scores", game, [])
	if typeof(raw) != TYPE_ARRAY:
		return out
	for e: Variant in raw:
		if typeof(e) == TYPE_DICTIONARY and (e as Dictionary).has("score"):
			out.append({"name": str(e.get("name", "?")).left(20), "score": int(e["score"]),
				"difficulty": clampi(int(e.get("difficulty", 1)), 0, 3), "date": str(e.get("date", ""))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	return out.slice(0, MAX_ENTRIES)


static func qualifies(game: String, score: int) -> bool:
	if score <= 0:
		return false
	var e := get_entries(game)
	return e.size() < MAX_ENTRIES or score > int(e[e.size() - 1]["score"])


## Registra e retorna a posição (1..10) ou 0 se não entrou.
static func add(game: String, player_name: String, score: int, difficulty: int) -> int:
	if not qualifies(game, score):
		return 0
	last_name = player_name.strip_edges().left(20)
	var entries := get_entries(game)
	var entry := {"name": player_name.strip_edges().left(20) if player_name.strip_edges() != "" else "Papai Noel",
		"score": score, "difficulty": difficulty, "date": Time.get_date_string_from_system()}
	entries.append(entry)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	entries = entries.slice(0, MAX_ENTRIES)
	var cfg := ConfigFile.new()
	cfg.load(file_path)
	cfg.set_value("scores", game, entries)
	cfg.save(file_path)
	return entries.find(entry) + 1
