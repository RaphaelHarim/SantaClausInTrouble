@tool
class_name SnowHouse
extends StaticBody3D
## Casa natalina procedural (paredes, telhado com neve, chaminé e janelas acesas).
## Origem no centro da base. Telhado com cumeeira ao longo do eixo Z local.

@export var size := Vector3(6.0, 8.0, 6.0):
	set(v):
		size = v.max(Vector3(2.0, 2.0, 2.0))
		_queue_rebuild()
@export var wall_surface: MaterialLibrary.Surface = MaterialLibrary.Surface.BRICK:
	set(v):
		wall_surface = v
		_queue_rebuild()
@export var wall_tint := Color.WHITE:
	set(v):
		wall_tint = v
		_queue_rebuild()
@export var roof_tint := Color.WHITE:
	set(v):
		roof_tint = v
		_queue_rebuild()
## Altura do telhado relativa à largura.
@export_range(0.2, 0.9) var roof_pitch := 0.42:
	set(v):
		roof_pitch = v
		_queue_rebuild()
@export_range(0.0, 1.0) var lit_ratio := 0.6:
	set(v):
		lit_ratio = v
		_queue_rebuild()
@export var has_chimney := true:
	set(v):
		has_chimney = v
		_queue_rebuild()
@export var variation_seed := 1:
	set(v):
		variation_seed = v
		_queue_rebuild()
@export var collision_enabled := true:
	set(v):
		collision_enabled = v
		_queue_rebuild()

var _pending := false


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _pending:
		return
	_pending = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_pending = false
	PropUtil.clear_generated(self)
	var rng := RandomNumberGenerator.new()
	rng.seed = variation_seed
	var walls := MaterialLibrary.surface(wall_surface, wall_tint)
	var roof := MaterialLibrary.surface(MaterialLibrary.Surface.ROOF_TILE, roof_tint)
	var snow := MaterialLibrary.surface(MaterialLibrary.Surface.SNOW)
	var trim := MaterialLibrary.flat(Color(0.2, 0.13, 0.09), 0.8)
	var lit := MaterialLibrary.flat(Color(1.0, 0.72, 0.36), 0.4, 0.0, 3.2)
	var dark := MaterialLibrary.flat(Color(0.07, 0.09, 0.16), 0.15, 0.3)

	var w := size.x
	var h := size.y
	var d := size.z
	PropUtil.mesh(self, PropUtil.box(size), walls, Vector3(0, h * 0.5, 0))
	# Faixa/beiral entre parede e telhado
	PropUtil.mesh(self, PropUtil.box(Vector3(w + 0.2, 0.18, d + 0.2)), trim, Vector3(0, h + 0.09, 0))

	var roof_h := w * roof_pitch
	var over := 0.45
	PropUtil.mesh(self, PropUtil.prism(Vector3(w + over * 2.0, roof_h, d + over * 2.0)), roof, Vector3(0, h + 0.18 + roof_h * 0.5, 0))
	# Neve acumulada na cumeeira
	PropUtil.mesh(self, PropUtil.prism(Vector3(w * 0.35, roof_h * 0.35, d + over * 2.0 + 0.05)), snow, Vector3(0, h + 0.18 + roof_h * 0.84, 0))

	if has_chimney:
		var cx := w * 0.22 * (1.0 if rng.randf() > 0.5 else -1.0)
		var cz := d * rng.randf_range(-0.3, 0.3)
		var ch := roof_h * 0.9 + 0.8
		var base_y := h + 0.18 + roof_h * (1.0 - absf(cx) / (w * 0.5 + over)) - ch * 0.5
		var brick := MaterialLibrary.surface(MaterialLibrary.Surface.BRICK)
		PropUtil.mesh(self, PropUtil.box(Vector3(0.7, ch, 0.7)), brick, Vector3(cx, base_y + ch * 0.5, cz))
		PropUtil.mesh(self, PropUtil.box(Vector3(0.82, 0.14, 0.82)), snow, Vector3(cx, base_y + ch + 0.07, cz))

	# Janelas: grade nas quatro fachadas. Vidros acesos/apagados em MultiMesh.
	var lit_xf: Array[Transform3D] = []
	var dark_xf: Array[Transform3D] = []
	var frame_xf: Array[Transform3D] = []
	var floors := maxi(int((h - 0.6) / 2.6), 1)
	for face in 4:
		var face_w := w if face < 2 else d
		var depth := d if face < 2 else w
		var cols := maxi(int(face_w / 2.2), 1)
		var yaw := [0.0, PI, PI * 0.5, -PI * 0.5][face] as float
		var basis := Basis(Vector3.UP, yaw)
		for f in floors:
			for c in cols:
				var x := -face_w * 0.5 + face_w * (float(c) + 0.5) / cols
				var y := h - 1.5 - f * 2.6
				if y < 1.0:
					continue
				var local := Vector3(x, y, -depth * 0.5 - 0.02)
				var xf := Transform3D(basis, basis * local)
				frame_xf.append(xf.translated_local(Vector3(0, 0, 0.015)))
				if rng.randf() < lit_ratio:
					lit_xf.append(xf)
				else:
					dark_xf.append(xf)
	var glass_mesh := PropUtil.box(Vector3(0.72, 1.0, 0.04))
	if not frame_xf.is_empty():
		PropUtil.multimesh(self, PropUtil.box(Vector3(0.92, 1.2, 0.05)), trim, frame_xf)
	if not lit_xf.is_empty():
		PropUtil.multimesh(self, glass_mesh, lit, lit_xf)
	if not dark_xf.is_empty():
		PropUtil.multimesh(self, glass_mesh, dark, dark_xf)

	if collision_enabled:
		PropUtil.box_shape(self, size, Vector3(0, h * 0.5, 0))
