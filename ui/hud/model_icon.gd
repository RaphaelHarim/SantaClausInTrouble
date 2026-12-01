class_name ModelIcon
extends SubViewportContainer
## Ícone do HUD desenhado a partir de um modelo 3D (como no original: o
## Papai Noel dourado das vidas e o presente dourado do contador).

## Malha a desenhar (centralizada e enquadrada automaticamente).
var mesh: Mesh
## Alternativa: um nó 3D pronto (ex.: modelo animado do original, já posado).
## O enquadramento usa [member mesh] se informado, senão as malhas do nó.
var node: Node3D
## Material que substitui o do modelo (ex.: dourado). null = materiais originais.
var material_override: Material
## Giro do modelo (graus em Y) e inclinação da câmera (graus).
var yaw_deg := 20.0
var pitch_deg := -12.0
## Gira devagar sozinho (graus/s); 0 = parado.
var spin_speed := 0.0
var icon_size := Vector2i(96, 96)
## Caixa de enquadramento manual para [member node] (opcional).
var node_aabb := AABB()

var _pivot: Node3D


## Dourado; com [param texture] (ex.: maps\\extralive.dds, o dourado da
## estatueta de vida extra), fica com o brilho do original.
static func gold_material(texture: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if texture:
		m.albedo_texture = texture
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.1, 1.0, 0.75)
		return m
	m.albedo_color = Color(1.0, 0.82, 0.3)
	m.metallic = 0.6
	m.roughness = 0.38
	m.emission_enabled = true
	m.emission = Color(0.55, 0.4, 0.08)
	return m


func _ready() -> void:
	stretch = true
	custom_minimum_size = icon_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.size = icon_size * 2
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	if mesh == null and node == null:
		return
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	var content: Node3D = node
	if content == null:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		content = mi
	if material_override:
		if content is MeshInstance3D:
			(content as MeshInstance3D).material_override = material_override
		for m in content.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = material_override
	var aabb := _content_aabb(content)
	var longest := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	var s := 1.0 / maxf(longest, 0.0001)
	content.scale = content.scale * s
	content.position = -aabb.get_center() * s
	_pivot.add_child(content)
	_pivot.rotation_degrees.y = yaw_deg
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.15
	cam.position = Vector3(0, 0, 3).rotated(Vector3.RIGHT, deg_to_rad(pitch_deg))
	vp.add_child(cam)
	cam.look_at(Vector3.ZERO)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.85, 0.7)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 30, 0)
	light.light_energy = 1.3
	vp.add_child(light)


## Caixa do conteúdo no espaço do próprio nó (escala atual incluída).
func _content_aabb(content: Node3D) -> AABB:
	if content is MeshInstance3D and (content as MeshInstance3D).mesh:
		var mi := content as MeshInstance3D
		var a := mi.mesh.get_aabb()
		return AABB(a.position * mi.scale, a.size * mi.scale)
	if node_aabb.size != Vector3.ZERO:
		return node_aabb
	var total := AABB()
	var first := true
	for m in content.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var a := (content.transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else mi.transform) * mi.mesh.get_aabb()
		total = a if first else total.merge(a)
		first = false
	return total


func _process(delta: float) -> void:
	if _pivot and spin_speed != 0.0:
		_pivot.rotation_degrees.y += spin_speed * delta
