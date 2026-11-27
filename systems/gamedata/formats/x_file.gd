class_name XFile
extends RefCounted
## Leitor do formato DirectX .x BINÁRIO (comprimido MSZIP "bzip" ou não, "bin ").
## Implementação própria a partir da especificação pública do formato .x.
##
## Converte para o sistema do Godot (mão direita) invertendo o eixo Z.

enum Tok {
	NAME = 1, STRING = 2, INTEGER = 3, GUID = 5, INTEGER_LIST = 6, FLOAT_LIST = 7,
	OBRACE = 10, CBRACE = 11, OPAREN = 12, CPAREN = 13, OBRACKET = 14, CBRACKET = 15,
	OANGLE = 16, CANGLE = 17, DOT = 18, COMMA = 19, SEMICOLON = 20, TEMPLATE = 31,
}

## Objeto de dados genérico do arquivo (Frame, Mesh, Material...).
class XObject:
	var type := ""
	var name := ""
	var ints := PackedInt32Array()
	var floats := PackedFloat32Array()
	var strings := PackedStringArray()
	var refs := PackedStringArray()
	var children: Array[XObject] = []

	func find_child(t: String) -> XObject:
		for c in children:
			if c.type == t:
				return c
		return null

## Material lido do arquivo.
class XMaterial:
	var color := Color.WHITE
	var power := 0.0
	var specular := Color.BLACK
	var emissive := Color.BLACK
	var texture := ""

## Superfície (um material) já no sistema do Godot, triângulos sem índice.
class Surface:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var material: XMaterial

## Malha convertida: uma superfície por material.
class MeshData:
	var surfaces: Array[Surface] = []
	var aabb := AABB()

var roots: Array[XObject] = []
var error_message := ""
var _named: Dictionary = {}
var _data: PackedByteArray
var _p := 0
var _float64 := false


## Lê bytes de um arquivo .x. Retorna null em caso de erro (veja last_error).
static var last_error := ""

static func parse(bytes: PackedByteArray) -> XFile:
	last_error = ""
	if bytes.size() < 16 or bytes.slice(0, 4).get_string_from_ascii() != "xof ":
		last_error = "não é um arquivo .x"
		return null
	var fmt := bytes.slice(8, 12).get_string_from_ascii()
	var xf := XFile.new()
	xf._float64 = bytes.slice(12, 16).get_string_from_ascii() == "0064"
	match fmt:
		"bzip":
			xf._data = _mszip(bytes)
			if xf._data.is_empty():
				last_error = "falha na descompressão MSZIP"
				return null
		"bin ":
			xf._data = bytes.slice(16)
		_:
			last_error = "formato .x '%s' não suportado" % fmt
			return null
	if not xf._parse_top():
		last_error = xf.error_message
		return null
	return xf


static func _mszip(bytes: PackedByteArray) -> PackedByteArray:
	var p := 20
	var inf := Inflate.new()
	while p + 4 <= bytes.size():
		var comp := bytes.decode_u16(p + 2)
		p += 4
		if p + comp > bytes.size() or comp < 2 or bytes[p] != 67 or bytes[p + 1] != 75:  # "CK"
			return PackedByteArray()
		if inf.feed(bytes.slice(p + 2, p + comp)) != OK:
			return PackedByteArray()
		p += comp
	return inf.get_output()


# --- Tokens ------------------------------------------------------------------------

func _tok() -> int:
	if _p + 2 > _data.size():
		return -1
	var t := _data.decode_u16(_p)
	_p += 2
	return t


func _peek() -> int:
	return _data.decode_u16(_p) if _p + 2 <= _data.size() else -1


func _read_name() -> String:
	var n := _data.decode_u32(_p)
	_p += 4
	var s := _data.slice(_p, _p + n).get_string_from_ascii()
	_p += n
	return s


func _skip_payload(t: int) -> void:
	match t:
		Tok.NAME:
			_p += 4 + _data.decode_u32(_p)
		Tok.STRING:
			_p += 4 + _data.decode_u32(_p) + 2
		Tok.INTEGER:
			_p += 4
		Tok.GUID:
			_p += 16
		Tok.INTEGER_LIST:
			_p += 4 + 4 * _data.decode_u32(_p)
		Tok.FLOAT_LIST:
			_p += 4 + (8 if _float64 else 4) * _data.decode_u32(_p)


func _parse_top() -> bool:
	while _p + 2 <= _data.size():
		var t := _tok()
		if t == Tok.TEMPLATE:
			_skip_template()
		elif t == Tok.NAME:
			var obj := _parse_object(_read_name())
			if obj == null:
				return false
			roots.append(obj)
		elif t == -1:
			break
		else:
			_skip_payload(t)
	return true


func _skip_template() -> void:
	var depth := 0
	while _p + 2 <= _data.size():
		var t := _tok()
		if t == Tok.OBRACE:
			depth += 1
		elif t == Tok.CBRACE:
			depth -= 1
			if depth <= 0:
				return
		else:
			_skip_payload(t)


## Já leu o NAME do tipo; espera [NAME] [GUID] OBRACE corpo CBRACE.
func _parse_object(type: String) -> XObject:
	var obj := XObject.new()
	obj.type = type
	var t := _tok()
	if t == Tok.NAME:
		obj.name = _read_name()
		t = _tok()
	if t == Tok.GUID:
		_p += 16
		t = _tok()
	if t != Tok.OBRACE:
		error_message = "esperado '{' após %s (pos %d)" % [type, _p]
		return null
	if obj.name != "":
		_named[obj.name] = obj
	while true:
		t = _tok()
		match t:
			-1:
				error_message = "fim inesperado dentro de %s" % type
				return null
			Tok.CBRACE:
				return obj
			Tok.INTEGER_LIST:
				var n := _data.decode_u32(_p)
				_p += 4
				for i in n:
					obj.ints.append(_data.decode_u32(_p + i * 4))
				_p += 4 * n
			Tok.FLOAT_LIST:
				var n := _data.decode_u32(_p)
				_p += 4
				if _float64:
					for i in n:
						obj.floats.append(_data.decode_double(_p + i * 8))
					_p += 8 * n
				else:
					obj.floats.append_array(_data.slice(_p, _p + 4 * n).to_float32_array())
					_p += 4 * n
			Tok.INTEGER:
				obj.ints.append(_data.decode_u32(_p))
				_p += 4
			Tok.STRING:
				var n := _data.decode_u32(_p)
				obj.strings.append(_data.slice(_p + 4, _p + 4 + n).get_string_from_ascii())
				_p += 4 + n + 2
			Tok.NAME:
				var child := _parse_object(_read_name())
				if child == null:
					return null
				obj.children.append(child)
			Tok.OBRACE:
				# Referência a objeto nomeado: { Nome }
				if _peek() == Tok.NAME:
					_tok()
					obj.refs.append(_read_name())
				while _peek() != Tok.CBRACE and _peek() != -1:
					_skip_payload(_tok())
				_tok()
			Tok.GUID:
				_p += 16
			_:
				pass  # pontuação
	return obj


# --- Extração de malhas -----------------------------------------------------------------

## Converte todas as malhas do arquivo (aplicando transformações de Frame) em
## uma única MeshData no sistema de coordenadas do Godot.
func build_mesh_data() -> MeshData:
	var md := MeshData.new()
	var by_mat := {}  # XMaterial -> superfície
	for r in roots:
		_collect(r, Transform3D.IDENTITY, md, by_mat)
	var first := true
	for s in md.surfaces:
		for v: Vector3 in s.vertices:
			if first:
				md.aabb = AABB(v, Vector3.ZERO)
				first = false
			else:
				md.aabb = md.aabb.expand(v)
	return md


func _collect(obj: XObject, parent: Transform3D, md: MeshData, by_mat: Dictionary) -> void:
	if obj.type == "Frame":
		var xf := parent
		var ftm := obj.find_child("FrameTransformMatrix")
		if ftm and ftm.floats.size() >= 16:
			xf = parent * _dx_matrix(ftm.floats)
		for c in obj.children:
			_collect(c, xf, md, by_mat)
	elif obj.type == "Mesh":
		_add_mesh(obj, parent, md, by_mat)


## Matriz do DirectX (vetor-linha, mão esquerda) -> Transform3D do Godot.
static func _dx_matrix(m: PackedFloat32Array) -> Transform3D:
	var t := Transform3D(
		Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10]),
		Vector3(m[12], m[13], m[14]))
	var flip := Transform3D(Basis.from_scale(Vector3(1, 1, -1)), Vector3.ZERO)
	return flip * t * flip


func _add_mesh(mesh: XObject, xf: Transform3D, md: MeshData, by_mat: Dictionary) -> void:
	var ic := 0
	var nverts := mesh.ints[ic]
	ic += 1
	var pos := PackedVector3Array()
	pos.resize(nverts)
	for i in nverts:
		pos[i] = Vector3(mesh.floats[i * 3], mesh.floats[i * 3 + 1], mesh.floats[i * 3 + 2])
	var faces: Array[PackedInt32Array] = []
	var nfaces := mesh.ints[ic]
	ic += 1
	for f in nfaces:
		var cnt := mesh.ints[ic]
		faces.append(mesh.ints.slice(ic + 1, ic + 1 + cnt))
		ic += 1 + cnt

	# Normais (indexadas por face, como no .x)
	var normals := PackedVector3Array()
	var normal_faces: Array[PackedInt32Array] = []
	var mn := mesh.find_child("MeshNormals")
	if mn:
		var nn := mn.ints[0]
		for i in nn:
			normals.append(Vector3(mn.floats[i * 3], mn.floats[i * 3 + 1], mn.floats[i * 3 + 2]))
		var c := 2
		for f in mn.ints[1]:
			var cnt := mn.ints[c]
			normal_faces.append(mn.ints.slice(c + 1, c + 1 + cnt))
			c += 1 + cnt

	var uvs := PackedVector2Array()
	var mt := mesh.find_child("MeshTextureCoords")
	if mt:
		for i in mt.ints[0]:
			uvs.append(Vector2(mt.floats[i * 2], mt.floats[i * 2 + 1]))

	# Materiais por face
	var mats: Array[XMaterial] = []
	var face_mat := PackedInt32Array()
	var ml := mesh.find_child("MeshMaterialList")
	if ml:
		var nidx := ml.ints[1]
		face_mat = ml.ints.slice(2, 2 + nidx)
		for c in ml.children:
			if c.type == "Material":
				mats.append(_material(c))
		for r in ml.refs:
			if _named.has(r):
				mats.append(_material(_named[r]))
	if mats.is_empty():
		mats.append(XMaterial.new())

	var normal_basis := xf.basis.inverse().transposed()
	var flip := Vector3(1, 1, -1)
	for fi in faces.size():
		var face := faces[fi]
		var mi := 0
		if not face_mat.is_empty():
			mi = face_mat[mini(fi, face_mat.size() - 1)]
		mi = clampi(mi, 0, mats.size() - 1)
		var surf := _surface_for(mats[mi], md, by_mat)
		var nface: PackedInt32Array = normal_faces[fi] if fi < normal_faces.size() else PackedInt32Array()
		# Leque de triângulos. O espelhamento em Z já inverte a orientação, o que
		# converte a convenção do DirectX para a do Godot sem reordenar vértices.
		for k in range(1, face.size() - 1):
			for corner: int in [0, k, k + 1]:
				var vi := face[corner]
				if vi >= nverts:
					continue
				surf.vertices.append(xf * (pos[vi] * flip))
				var n := Vector3.UP
				if corner < nface.size() and nface[corner] < normals.size():
					n = (normal_basis * (normals[nface[corner]] * flip)).normalized()
				surf.normals.append(n)
				surf.uvs.append(uvs[vi] if vi < uvs.size() else Vector2.ZERO)


func _surface_for(mat: XMaterial, md: MeshData, by_mat: Dictionary) -> Surface:
	var key := "%s|%s|%s" % [mat.texture, mat.color.to_html(), mat.emissive.to_html()]
	if not by_mat.has(key):
		var s := Surface.new()
		s.material = mat
		md.surfaces.append(s)
		by_mat[key] = s
	return by_mat[key]


func _material(obj: XObject) -> XMaterial:
	var m := XMaterial.new()
	var f := obj.floats
	if f.size() >= 11:
		m.color = Color(f[0], f[1], f[2], f[3])
		m.power = f[4]
		m.specular = Color(f[5], f[6], f[7])
		m.emissive = Color(f[8], f[9], f[10])
	var tf := obj.find_child("TextureFilename")
	if tf and not tf.strings.is_empty():
		m.texture = tf.strings[0]
	return m
