class_name XpkArchive
extends RefCounted
## Leitor (e gerador) de arquivos .xpk dos jogos clássicos da Joymania
## (Santa Claus in Trouble 1 e 2). Implementação própria a partir do formato
## documentado (padrão hex do repositório Joymania; leitor do ReverseSanta, MIT).
##
## Layout (little-endian, sem compressão):
##   u32 n | u32 name_offset[n] | u32 names_size | nomes C-string
##   | u32 data_size | u32 size[n] | u32 unix_date[n] | u32 abs_offset[n] | dados
##
## Os arquivos do jogo NUNCA são copiados para o projeto: são lidos direto da
## cópia do jogador.

class Entry:
	var name: String
	var size: int
	var offset: int
	var date: int

var path := ""
var _file: FileAccess
var _entries: Array[Entry] = []
var _index: Dictionary = {}  # nome normalizado -> Entry


## Abre um .xpk. Retorna OK ou um código de erro (arquivo inválido/corrompido).
func open(file_path: String) -> Error:
	close()
	_file = FileAccess.open(file_path, FileAccess.READ)
	if _file == null:
		return FileAccess.get_open_error()
	path = file_path
	var err := _parse_header()
	if err != OK:
		close()
	return err


func close() -> void:
	_file = null
	_entries.clear()
	_index.clear()


func is_open() -> bool:
	return _file != null


func get_file_count() -> int:
	return _entries.size()


func get_entries() -> Array[Entry]:
	return _entries


func has_file(name: String) -> bool:
	return _index.has(normalize(name))


## Conteúdo de um arquivo interno (busca sem diferenciar maiúsculas; aceita / ou \).
func read_file(name: String) -> PackedByteArray:
	var e: Entry = _index.get(normalize(name))
	if e == null or _file == null:
		return PackedByteArray()
	_file.seek(e.offset)
	return _file.get_buffer(e.size)


func read_text(name: String) -> String:
	return read_file(name).get_string_from_ascii()


## Lista de nomes internos, opcionalmente filtrada por pasta (ex.: "levels").
func list_files(folder: String = "") -> PackedStringArray:
	var out: PackedStringArray = []
	var prefix := normalize(folder) + "\\" if folder != "" else ""
	for e in _entries:
		if prefix == "" or normalize(e.name).begins_with(prefix):
			out.append(e.name)
	return out


## Resumo por pasta e por extensão (para o inventário de recursos).
func inventory() -> Dictionary:
	var by_folder := {}
	var by_ext := {}
	var total := 0
	for e in _entries:
		var folder := e.name.get_slice("\\", 0) if e.name.contains("\\") else "(raiz)"
		var ext := e.name.get_extension().to_lower()
		by_folder[folder] = by_folder.get(folder, 0) + 1
		by_ext[ext] = by_ext.get(ext, 0) + 1
		total += e.size
	return {"files": _entries.size(), "bytes": total, "folders": by_folder, "extensions": by_ext}


static func normalize(name: String) -> String:
	return name.replace("/", "\\").to_lower()


func _parse_header() -> Error:
	var length := _file.get_length()
	if length < 8:
		return ERR_FILE_CORRUPT
	_file.seek(0)
	var n := _file.get_32()
	if n == 0 or n > 1_000_000 or 4 + n * 16 > length:
		return ERR_FILE_CORRUPT
	var name_offsets: Array[int] = []
	for i in n:
		name_offsets.append(_file.get_32())
	var names_size := _file.get_32()
	if _file.get_position() + names_size > length:
		return ERR_FILE_CORRUPT
	var names := _file.get_buffer(names_size)
	_file.get_32()  # tamanho total dos dados (não necessário)
	var sizes: Array[int] = []
	var dates: Array[int] = []
	for i in n:
		sizes.append(_file.get_32())
	for i in n:
		dates.append(_file.get_32())
	for i in n:
		var e := Entry.new()
		e.size = sizes[i]
		e.date = dates[i]
		e.offset = _file.get_32()
		if name_offsets[i] >= names.size() or e.offset + e.size > length:
			return ERR_FILE_CORRUPT
		var end := names.find(0, name_offsets[i])
		if end < 0:
			end = names.size()
		e.name = names.slice(name_offsets[i], end).get_string_from_ascii()
		_entries.append(e)
		_index[normalize(e.name)] = e
	return OK


## Gera um .xpk em memória (testes automatizados e, no futuro, pacotes de mod).
static func build(files: Dictionary, date: int = 0) -> PackedByteArray:
	var names: Array = files.keys()
	var n := names.size()
	var name_blob := PackedByteArray()
	var name_offsets: Array[int] = []
	for nm: String in names:
		name_offsets.append(name_blob.size())
		name_blob.append_array(nm.to_ascii_buffer())
		name_blob.append(0)
	var data_size := 0
	for nm: String in names:
		data_size += (files[nm] as PackedByteArray).size()
	var header := 4 + n * 4 + 4 + name_blob.size() + 4 + n * 12
	var out := StreamPeerBuffer.new()
	out.big_endian = false
	out.put_u32(n)
	for o in name_offsets:
		out.put_u32(o)
	out.put_u32(name_blob.size())
	out.put_data(name_blob)
	out.put_u32(data_size)
	for nm: String in names:
		out.put_u32((files[nm] as PackedByteArray).size())
	for i in n:
		out.put_u32(date)
	var offset := header
	for nm: String in names:
		out.put_u32(offset)
		offset += (files[nm] as PackedByteArray).size()
	for nm: String in names:
		out.put_data(files[nm])
	return out.data_array
