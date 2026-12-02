class_name BestTimes
extends RefCounted
## Melhor tempo de cada fase (como o "Best Time" da tela de resultado do Santa
## Claus in Trouble HD), em user://best_times.cfg, por fase e dificuldade.

static var file_path := "user://best_times.cfg"


static func _key(level_id: String, difficulty: int) -> String:
	return "%s@%d" % [level_id.replace(":", "_").replace("/", "_"), difficulty]


## Melhor tempo (s) já registrado, ou -1.
static func get_best(level_id: String, difficulty: int) -> float:
	var cfg := ConfigFile.new()
	if cfg.load(file_path) != OK:
		return -1.0
	return float(cfg.get_value("times", _key(level_id, difficulty), -1.0))


## Registra [param seconds] e retorna true se for um novo recorde.
static func submit(level_id: String, difficulty: int, seconds: float) -> bool:
	var best := get_best(level_id, difficulty)
	if best >= 0.0 and seconds >= best:
		return false
	var cfg := ConfigFile.new()
	cfg.load(file_path)
	cfg.set_value("times", _key(level_id, difficulty), seconds)
	cfg.save(file_path)
	return true
