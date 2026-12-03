class_name LevelStore
extends RefCounted
## Armazenamento das fases personalizadas em user://levels/*.sclvl.
## Gravação atômica; importação valida o arquivo e evita sobrescrever.

const EXTENSION := "sclvl"

static var directory := "user://levels"
static var last_error := ""


class Info:
	var path := ""
	var id := ""
	var name := ""
	var description := ""
	var object_count := 0
	var modified := 0
	var required_games: PackedStringArray = []


static func ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(directory)


## Fases que vêm com o jogo ("SC2 da comunidade", tools/make_community_levels.py):
## jogáveis na campanha e copiadas para "Fases personalizadas" para editar.
static var examples_dir := "res://levels/community"
## Registro dos exemplos já instalados: apagados pelo jogador não voltam.
static var examples_record := "user://examples_installed.cfg"


## Copia para a pasta de fases os exemplos ainda não instalados. Retorna quantos.
static func install_examples() -> int:
	ensure_dir()
	var cfg := ConfigFile.new()
	cfg.load(examples_record)
	var n := 0
	for f in DirAccess.get_files_at(examples_dir):
		if f.get_extension() != EXTENSION:
			continue
		var l := CustomLevel.from_json(FileAccess.get_file_as_string(examples_dir.path_join(f)))
		if l == null or cfg.get_value("installed", l.id, false):
			continue
		if write_file(path_for(l), l.to_json()) == OK:
			cfg.set_value("installed", l.id, true)
			n += 1
	cfg.save(examples_record)
	return n


static func path_for(level: CustomLevel) -> String:
	return directory.path_join("%s.%s" % [level.id, EXTENSION])


static func list() -> Array[Info]:
	ensure_dir()
	var out: Array[Info] = []
	for f in DirAccess.get_files_at(directory):
		if f.get_extension() != EXTENSION:
			continue
		var path := directory.path_join(f)
		var l := load_level(path)
		if l == null:
			continue
		var i := Info.new()
		i.path = path
		i.id = l.id
		i.name = l.name
		i.description = l.description
		i.object_count = l.objects.size()
		i.modified = FileAccess.get_modified_time(path)
		i.required_games = l.required_games()
		out.append(i)
	out.sort_custom(func(a: Info, b: Info) -> bool: return a.modified > b.modified)
	return out


static func save(level: CustomLevel) -> Error:
	ensure_dir()
	return write_file(path_for(level), level.to_json())


static func write_file(path: String, text: String) -> Error:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		last_error = error_string(FileAccess.get_open_error())
		return FileAccess.get_open_error()
	f.store_string(text)
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path)


static func load_level(path: String) -> CustomLevel:
	last_error = ""
	if not FileAccess.file_exists(path):
		last_error = "arquivo não encontrado"
		return null
	var l := CustomLevel.from_json(FileAccess.get_file_as_string(path))
	if l == null:
		last_error = CustomLevel.last_error
	return l


static func duplicate_level(path: String) -> CustomLevel:
	var l := load_level(path)
	if l == null:
		return null
	l.id = CustomLevel.new_id()
	l.name = "%s (cópia)" % l.name
	return l if save(l) == OK else null


static func rename(path: String, new_name: String) -> Error:
	var l := load_level(path)
	if l == null or new_name.strip_edges() == "":
		return ERR_INVALID_PARAMETER
	l.name = new_name.strip_edges().left(80)
	return save(l)


static func delete(path: String) -> Error:
	if not path.begins_with(directory) or path.get_extension() != EXTENSION:
		return ERR_INVALID_PARAMETER
	return DirAccess.remove_absolute(path)


static func export_to(path: String, destination: String) -> Error:
	var l := load_level(path)
	if l == null:
		return ERR_FILE_CORRUPT
	if destination.get_extension() != EXTENSION:
		destination += "." + EXTENSION
	return write_file(destination, l.to_json())


## Importa um .sclvl de qualquer pasta. Se já existir uma fase com o mesmo id,
## a importada recebe um id novo (nunca sobrescreve).
static func import_from(source: String) -> CustomLevel:
	var l := load_level(source)
	if l == null:
		return null
	if FileAccess.file_exists(path_for(l)):
		l.id = CustomLevel.new_id()
	return l if save(l) == OK else null


## Converte uma fase original (levels\\NNN.dat) em fase personalizada editável.
static func convert_original(assets: OriginalAssets, level_file: String) -> CustomLevel:
	var data := assets.read_level(level_file)
	if data == null:
		last_error = "fase original ilegível"
		return null
	var l := CustomLevel.create("%s — fase %s (cópia editável)" % [assets.game_id.to_upper(), level_file.get_file().get_basename()])
	l.spawn_pos = OriginalLevelBuilder.spawn_for(assets, data)
	l.spawn_yaw = rad_to_deg(OriginalLevelBuilder.spawn_yaw_for(assets, data, l.spawn_pos))
	l.environment = assets.game_id
	for p in data.placements:
		var el := assets.elements.get_element(p.element)
		if el == null:
			continue
		var yaw := -(el.rotation + p.rot_steps * 90.0)
		var props := {}
		var a := OriginalLevel.to_godot(p.pos_a)
		var b := OriginalLevel.to_godot(p.pos_b)
		var T := ElementDefinitions.Type
		if el.type in [T.ELEVATOR, T.MOVER, T.ELEVATOR_ENEMY]:
			props["offset"] = b - a
			props["speed"] = el.speed
		l.add_object("%s:%s" % [assets.game_id, p.element], a, yaw, 1.0, props)
	return l
