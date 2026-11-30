class_name XModel
extends RefCounted
## Modelo com esqueleto lido de um .x (Frames = ossos, SkinWeights = pesos,
## AnimationSet = ordem dos nós das animações .ani).

class Bone:
	var name := ""
	var parent := -1
	var rest := Transform3D.IDENTITY

## Superfície pronta para ArrayMesh. bones/weights só existem se skinned.
class Part:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var material: XFile.XMaterial
	var skinned := false
	var frame_bone := 0             ## osso do Frame que contém a malha
	var binds: Array = []           ## [[nome_osso, Transform3D], ...] (skinned)

var bones: Array[Bone] = []
var parts: Array[Part] = []
## Nomes dos ossos na ordem dos nós do .ani (AnimationSet invertido).
var animation_order: PackedStringArray = []


static func from_xfile(xf: XFile) -> XModel:
	var m := XModel.new()
	for r in xf.roots:
		if r.type == "Frame":
			m._add_frame(xf, r, -1)
		elif r.type == "AnimationSet":
			var order: PackedStringArray = []
			for a in r.children:
				if not a.refs.is_empty():
					order.append(a.refs[0])
			order.reverse()
			m.animation_order = order
	return m


func find_bone(name: String) -> int:
	for i in bones.size():
		if bones[i].name == name:
			return i
	return -1


func _add_frame(xf: XFile, obj: XFile.XObject, parent: int) -> void:
	var b := Bone.new()
	b.name = obj.name if obj.name != "" else "frame_%d" % bones.size()
	b.parent = parent
	var ftm := obj.find_child("FrameTransformMatrix")
	if ftm and ftm.floats.size() >= 16:
		b.rest = XFile._dx_matrix(ftm.floats)
	var index := bones.size()
	bones.append(b)
	for c in obj.children:
		if c.type == "Frame":
			_add_frame(xf, c, index)
		elif c.type == "Mesh":
			_add_mesh(xf, c, index)


func _add_mesh(xf: XFile, mesh: XFile.XObject, frame_bone: int) -> void:
	var nverts := mesh.ints[0]
	var pos := PackedVector3Array()
	pos.resize(nverts)
	var flip := Vector3(1, 1, -1)
	for i in nverts:
		pos[i] = Vector3(mesh.floats[i * 3], mesh.floats[i * 3 + 1], mesh.floats[i * 3 + 2]) * flip
	var faces: Array[PackedInt32Array] = []
	var ic := 2
	for f in mesh.ints[1]:
		var cnt := mesh.ints[ic]
		faces.append(mesh.ints.slice(ic + 1, ic + 1 + cnt))
		ic += 1 + cnt

	var normals := PackedVector3Array()
	var normal_faces: Array[PackedInt32Array] = []
	var mn := mesh.find_child("MeshNormals")
	if mn:
		for i in mn.ints[0]:
			normals.append(Vector3(mn.floats[i * 3], mn.floats[i * 3 + 1], mn.floats[i * 3 + 2]) * flip)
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

	# Pesos: até 4 influências por vértice (bind = índice na lista de SkinWeights).
	var vb: Array = []  # por vértice: [[bind, peso], ...]
	vb.resize(nverts)
	var binds: Array = []
	for c in mesh.children:
		if c.type != "SkinWeights" or c.strings.is_empty():
			continue
		var n := c.ints[0]
		var bind_index := binds.size()
		binds.append([c.strings[0], XFile._dx_matrix(c.floats.slice(n, n + 16))])
		for k in n:
			var v := c.ints[1 + k]
			if v < nverts:
				if vb[v] == null:
					vb[v] = []
				(vb[v] as Array).append([bind_index, c.floats[k]])
	var skinned := not binds.is_empty()
	if skinned:
		# Vértices sem peso seguem o Frame que contém a malha.
		var global := _global_rest(frame_bone)
		binds.append([bones[frame_bone].name, global.affine_inverse()])

	var mats: Array[XFile.XMaterial] = []
	var face_mat := PackedInt32Array()
	var ml := mesh.find_child("MeshMaterialList")
	if ml:
		face_mat = ml.ints.slice(2, 2 + ml.ints[1])
		for c in ml.children:
			if c.type == "Material":
				mats.append(xf._material(c))
		for r in ml.refs:
			if xf._named.has(r):
				mats.append(xf._material(xf._named[r]))
	if mats.is_empty():
		mats.append(XFile.XMaterial.new())

	var by_mat := {}
	for fi in faces.size():
		var face := faces[fi]
		var mi := clampi(face_mat[mini(fi, face_mat.size() - 1)] if not face_mat.is_empty() else 0, 0, mats.size() - 1)
		if not by_mat.has(mi):
			var p := Part.new()
			p.material = mats[mi]
			p.skinned = skinned
			p.frame_bone = frame_bone
			p.binds = binds
			by_mat[mi] = p
			parts.append(p)
		var part: Part = by_mat[mi]
		var nface: PackedInt32Array = normal_faces[fi] if fi < normal_faces.size() else PackedInt32Array()
		for k in range(1, face.size() - 1):
			for corner: int in [0, k, k + 1]:
				var vi := face[corner]
				if vi >= nverts:
					continue
				part.vertices.append(pos[vi])
				var nn := Vector3.UP
				if corner < nface.size() and nface[corner] < normals.size():
					nn = normals[nface[corner]].normalized()
				part.normals.append(nn)
				part.uvs.append(uvs[vi] if vi < uvs.size() else Vector2.ZERO)
				if skinned:
					_append_weights(part, vb[vi], binds.size() - 1)


static func _append_weights(part: Part, influences: Variant, fallback: int) -> void:
	var list: Array = influences if influences != null else []
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var total := 0.0
	for i in mini(4, list.size()):
		total += list[i][1]
	for i in 4:
		if i < list.size() and total > 0.0:
			part.bones.append(list[i][0])
			part.weights.append(list[i][1] / total)
		elif i == 0:
			part.bones.append(fallback)
			part.weights.append(1.0)
		else:
			part.bones.append(0)
			part.weights.append(0.0)


func _global_rest(index: int) -> Transform3D:
	var t := Transform3D.IDENTITY
	var i := index
	while i >= 0:
		t = bones[i].rest * t
		i = bones[i].parent
	return t
