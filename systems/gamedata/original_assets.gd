class_name OriginalAssets
extends RefCounted
## Recursos de UM jogo original (SC1 ou SC2), lidos do xmas.xpk do jogador e
## convertidos para recursos do Godot sob demanda, com cache em memória.

var archive: XpkArchive
var game_id := ""
var elements: ElementDefinitions
var warnings: PackedStringArray = []

var _meshes := {}      # caminho -> ArrayMesh (ou null se falhou)
var _shapes := {}      # caminho -> ConcavePolygonShape3D
var _textures := {}    # nome base -> Texture2D (ou null)
var _materials := {}   # chave -> Material
var _sounds := {}      # caminho -> AudioStream
var _models := {}      # caminho -> OriginalModel.Template (ou null)
var _music: AudioStream
var _sound_table := {}  # id (sfx.txt) -> caminho
var _sound_range := {}  # id -> alcance 3D (4º campo de Add3DSFX)
var _material_friction := {}  # SC2 data\materials.txt: nome -> atrito estático
var _material_elasticity := {}  # nome -> elasticidade (restituição do PhysX)
var _music_task := -1
var _music_mutex := Mutex.new()


func _init(p_archive: XpkArchive, p_game_id: String) -> void:
	archive = p_archive
	game_id = p_game_id
	elements = ElementDefinitions.parse(archive.read_text("data\\elements.txt"))
	# sfx.txt: "Add3DSFX 22 \"sfx\\goblin01.wav\" 2 35 1" (SOUND nos elementos usa o id).
	for line in archive.read_text("sfx.txt").split("\n"):
		var tok := ElementDefinitions.tokenize(line)
		if tok.size() >= 3 and tok[0].begins_with("Add") and tok[1].is_valid_int():
			_sound_table[tok[1].to_int()] = tok[2]
			if tok[0] == "Add3DSFX" and tok.size() >= 5:
				_sound_range[tok[1].to_int()] = tok[4].to_float()


## Atrito estático de um material do SC2 (1.1 = "Standard" se desconhecido).
func material_friction(material_name: String) -> float:
	_load_materials()
	return _material_friction.get(material_name, 1.1)


## Elasticidade de um material do SC2 (última coluna do materials.txt; 0 se desconhecido).
func material_elasticity(material_name: String) -> float:
	_load_materials()
	return _material_elasticity.get(material_name, 0.0)


## MATERIAL "nome" atrito_estático atrito_dinâmico massa elasticidade
func _load_materials() -> void:
	if not _material_friction.is_empty():
		return
	for line in archive.read_text("data\\materials.txt").split("\n"):
		var tok := ElementDefinitions.tokenize(line.get_slice("//", 0))
		if tok.size() >= 3 and tok[0] == "MATERIAL":
			_material_friction[tok[1]] = tok[2].to_float()
			if tok.size() >= 6:
				_material_elasticity[tok[1]] = tok[5].to_float()
	_material_friction["__loaded"] = 0.0


## Alcance 3D do som [param id] (sfx.txt), ou [param default].
func get_sound_range(id: int, default: float = 60.0) -> float:
	return _sound_range.get(id, default)


## Alcance 3D do som de caminho [param path] (sfx.txt), ou [param default].
func get_sound_range_for_path(path: String, default: float = 60.0) -> float:
	for id: int in _sound_table:
		if String(_sound_table[id]).to_lower() == path.to_lower():
			return _sound_range.get(id, default)
	return default


## Caminho do som de id [param id] da tabela sfx.txt ("" se não existir).
func get_sound_path(id: int) -> String:
	return _sound_table.get(id, "")


## Lista das fases do arquivo (ex.: "levels\\000.dat" no SC1, ".lvl" no SC2).
func list_levels() -> PackedStringArray:
	var out: PackedStringArray = []
	for n in archive.list_files("levels"):
		if n.get_extension().to_lower() in ["dat", "lvl"]:
			out.append(n)
	out.sort()
	return out


## Arquivos de música: pasta "music" ao lado do xmas.xpk (o SC1 traz a
## trilha fora do arquivo, em Microsoft ADPCM).
func list_music_files() -> PackedStringArray:
	var out: PackedStringArray = []
	var dir := archive.path.get_base_dir().path_join("music")
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			if f.get_extension().to_lower() == "wav":
				out.append(dir.path_join(f))
	out.sort()
	return out


## Música da fase; decodifica em segundo plano na primeira chamada e
## retorna null até ficar pronta.
func get_music() -> AudioStream:
	_music_mutex.lock()
	var m := _music
	_music_mutex.unlock()
	if m:
		return m
	if _music_task < 0:
		var files := list_music_files()
		if files.is_empty():
			return null
		_music_task = WorkerThreadPool.add_task(_decode_music.bind(files[0]), false, "Música original")
	return null


func _decode_music(path: String) -> void:
	var stream := WavDecoder.load_wav(FileAccess.get_file_as_bytes(path))
	if stream:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = stream.data.size() / (2 * (2 if stream.stereo else 1))
	_music_mutex.lock()
	_music = stream
	_music_mutex.unlock()


## Modelo animado (.x com esqueleto + .ani de mesmo nome). Retorna null se o
## arquivo não tiver esqueleto/animação (use get_mesh nesse caso).
func instantiate_model(path: String, loop: bool = true) -> OriginalModel:
	var key := XpkArchive.normalize(path).get_basename()
	if not _models.has(key):
		_models[key] = _build_model_template(key, loop)
	var t: OriginalModel.Template = _models[key]
	if t == null:
		return null
	var m := OriginalModel.new()
	m.setup(t)
	return m


func _build_model_template(key: String, loop: bool) -> OriginalModel.Template:
	var ani_bytes := archive.read_file(key + ".ani")
	var x_bytes := archive.read_file(key + ".x")
	if ani_bytes.is_empty() or x_bytes.is_empty():
		return null
	var xf := XFile.parse(x_bytes)
	var ani := AniFile.parse(ani_bytes)
	if xf == null or ani == null:
		warnings.append("animação ilegível %s: %s %s" % [key, XFile.last_error, AniFile.last_error])
		return null
	var model := XModel.from_xfile(xf)
	if model.bones.is_empty() or model.animation_order.is_empty():
		return null
	return OriginalModel.build_template(model, ani, _material_for, loop)


## Índice da animação "parada" (todos os ossos com no máximo 2 chaves), ou 0.
func static_animation_index(path: String) -> int:
	var ani := AniFile.parse(archive.read_file(XpkArchive.normalize(path).get_basename() + ".ani"))
	if ani == null:
		return 0
	for a in ani.animations.size():
		var still := true
		for keys: Array in ani.animations[a]:
			if keys.size() > 2:
				still = false
				break
		if still:
			return a
	return 0


## Lê uma fase (.dat ou .lvl).
func read_level(level_file: String) -> OriginalLevel:
	return OriginalLevel.parse_file(level_file, archive.read_file(level_file), elements)


## A fase tem saída? (fases sem saída são cenas: menu, final)
func level_has_exit(level_file: String) -> bool:
	var data := read_level(level_file)
	if data == null:
		return false
	for p in data.placements:
		var el := elements.get_element(p.element)
		if el and el.type == ElementDefinitions.Type.EXIT:
			return true
	return false


## Malha de um elemento. Arquivos .ani usam a malha .x de mesmo nome
## (a animação será aplicada na Etapa D).
func get_mesh(path: String) -> ArrayMesh:
	var key := XpkArchive.normalize(path)
	if key.get_extension() == "ani":
		key = key.get_basename() + ".x"
	if _meshes.has(key):
		return _meshes[key]
	var mesh: ArrayMesh = null
	var bytes := archive.read_file(key)
	if bytes.is_empty():
		warnings.append("modelo ausente: %s" % key)
	else:
		var xf := XFile.parse(bytes)
		if xf == null:
			warnings.append("modelo ilegível %s: %s" % [key, XFile.last_error])
		else:
			mesh = _to_array_mesh(xf.build_mesh_data())
	_meshes[key] = mesh
	return mesh


## Forma de colisão exata (triângulos) da malha, compartilhada entre instâncias.
func get_collision_shape(path: String) -> ConcavePolygonShape3D:
	var key := XpkArchive.normalize(path)
	if _shapes.has(key):
		return _shapes[key]
	var mesh := get_mesh(path)
	var shape: ConcavePolygonShape3D = null
	if mesh and mesh.get_surface_count() > 0:
		shape = mesh.create_trimesh_shape()
		shape.backface_collision = true
	_shapes[key] = shape
	return shape


func _to_array_mesh(md: XFile.MeshData) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for s in md.surfaces:
		if s.vertices.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s.vertices
		arrays[Mesh.ARRAY_NORMAL] = s.normals
		arrays[Mesh.ARRAY_TEX_UV] = s.uvs
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _material_for(s.material))
	return mesh


func _material_for(xm: XFile.XMaterial) -> Material:
	var tex_name := _texture_base_name(xm.texture)
	var key := "%s|%s|%s" % [tex_name, xm.color.to_html(), xm.emissive.to_html()]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(xm.color.r, xm.color.g, xm.color.b, 1.0)
	m.roughness = 0.9
	m.metallic_specular = 0.25
	if xm.emissive.r + xm.emissive.g + xm.emissive.b > 0.01:
		m.emission_enabled = true
		m.emission = xm.emissive
	var tex := get_texture(tex_name) if tex_name != "" else null
	if tex:
		m.albedo_texture = tex
		if tex.get_meta(&"has_alpha", false):
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if xm.color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = xm.color.a
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials[key] = m
	return m


## O jogo grava caminhos absolutos da máquina dos desenvolvedores
## (ex.: "D:\\XProject\\...\\haus2.tga"); a textura real fica em maps\\haus2.dds.
## Mesma regra usada pelo ReverseSanta.
static func _texture_base_name(path: String) -> String:
	if path == "":
		return ""
	return path.replace("/", "\\").get_slice("\\", path.replace("/", "\\").count("\\")).get_basename().to_lower()


func get_texture(base_name: String) -> Texture2D:
	if _textures.has(base_name):
		return _textures[base_name]
	var img := Image.new()
	var ok := false
	for ext in ["dds", "tga", "jpg", "png", "bmp"]:
		var bytes := archive.read_file("maps\\%s.%s" % [base_name, ext])
		if bytes.is_empty():
			continue
		var err := FAILED
		match ext:
			"dds":
				# Os DDS dos jogos são sem compressão (16/32 bits ou paletizados);
				# nosso decodificador cobre todos, sem depender do suporte do motor.
				var decoded := DdsFallback.decode(bytes)
				if decoded:
					img = decoded
					err = OK
				else:
					err = img.load_dds_from_buffer(bytes)
			"tga": err = img.load_tga_from_buffer(bytes)
			"jpg": err = img.load_jpg_from_buffer(bytes)
			"png": err = img.load_png_from_buffer(bytes)
			"bmp": err = img.load_bmp_from_buffer(bytes)
		if err == OK:
			ok = true
			break
	var tex: Texture2D = null
	if ok:
		var probe := img.duplicate() as Image
		if probe.is_compressed():
			probe.decompress()
		var alpha := probe.detect_alpha() != Image.ALPHA_NONE
		if not img.is_compressed() and not img.has_mipmaps():
			img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
		tex.set_meta(&"has_alpha", alpha)
	else:
		warnings.append("textura ausente: maps\\%s" % base_name)
	_textures[base_name] = tex
	return tex


func get_sound(path: String) -> AudioStream:
	var key := XpkArchive.normalize(path)
	if _sounds.has(key):
		return _sounds[key]
	var stream: AudioStream = null
	var bytes := archive.read_file(key)
	if not bytes.is_empty() and key.get_extension() == "wav":
		stream = AudioStreamWAV.load_from_buffer(bytes)
	_sounds[key] = stream
	return stream
