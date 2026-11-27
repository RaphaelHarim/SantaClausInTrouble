@tool
class_name PropUtil
extends RefCounted
## Utilitários para objetos de cenário procedurais.
##
## Convenção: nós gerados recebem a meta "generated" e NÃO têm owner, então não
## são gravados no .tscn — o objeto é sempre reconstruído a partir das suas
## propriedades exportadas (o que também facilita salvar fases no editor).

const GENERATED_META := &"generated"


static func clear_generated(node: Node) -> void:
	for c in node.get_children():
		if c.has_meta(GENERATED_META):
			node.remove_child(c)
			c.free()


static func mesh(parent: Node3D, m: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)
	return mi


static func box_shape(parent: CollisionObject3D, size: Vector3, pos: Vector3, basis: Basis = Basis.IDENTITY) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.transform = Transform3D(basis, pos)
	cs.set_meta(GENERATED_META, true)
	parent.add_child(cs)
	return cs


static func cylinder_shape(parent: CollisionObject3D, radius: float, height: float, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	cs.shape = s
	cs.position = pos
	cs.set_meta(GENERATED_META, true)
	parent.add_child(cs)
	return cs


## Instancia várias cópias de uma malha em uma única chamada de desenho.
static func multimesh(parent: Node3D, m: Mesh, mat: Material, transforms: Array[Transform3D], colors: Array[Color] = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = m
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.set_meta(GENERATED_META, true)
	parent.add_child(mmi)
	return mmi


static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func cylinder(top: float, bottom: float, height: float, segments: int = 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	return m


static func sphere(radius: float, segments: int = 16) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = maxi(segments / 2, 4)
	return m


static func prism(size: Vector3) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = size
	return m


static func torus(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 16
	m.ring_segments = 8
	return m
