@tool
class_name LampPost
extends StaticBody3D
## Poste de iluminação natalino (ferro + lanterna quente). Origem na base.

@export var height := 3.0:
	set(v):
		height = maxf(v, 1.0)
		_queue_rebuild()
@export var light_enabled := true:
	set(v):
		light_enabled = v
		_queue_rebuild()
@export var light_color := Color(1.0, 0.72, 0.42):
	set(v):
		light_color = v
		_queue_rebuild()
@export var light_energy := 3.2:
	set(v):
		light_energy = v
		_queue_rebuild()
@export var light_range := 8.5:
	set(v):
		light_range = v
		_queue_rebuild()
@export var cast_shadow := false:
	set(v):
		cast_shadow = v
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
	var iron := MaterialLibrary.surface(MaterialLibrary.Surface.IRON)
	var snow := MaterialLibrary.surface(MaterialLibrary.Surface.SNOW)
	var glass := MaterialLibrary.flat(Color(1.0, 0.78, 0.45), 0.3, 0.0, 4.0)
	var top := height

	PropUtil.mesh(self, PropUtil.cylinder(0.14, 0.2, 0.35, 12), iron, Vector3(0, 0.175, 0))
	PropUtil.mesh(self, PropUtil.cylinder(0.055, 0.075, top - 0.35, 10), iron, Vector3(0, 0.35 + (top - 0.35) * 0.5, 0))
	PropUtil.mesh(self, PropUtil.cylinder(0.12, 0.09, 0.08, 10), iron, Vector3(0, top + 0.02, 0))
	# Lanterna: vidro emissivo, armação e telhadinho piramidal
	PropUtil.mesh(self, PropUtil.box(Vector3(0.26, 0.38, 0.26)), glass, Vector3(0, top + 0.26, 0))
	for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		PropUtil.mesh(self, PropUtil.box(Vector3(0.035, 0.42, 0.035)), iron, Vector3(corner.x * 0.135, top + 0.26, corner.y * 0.135))
	PropUtil.mesh(self, PropUtil.cylinder(0.0, 0.26, 0.2, 4), iron, Vector3(0, top + 0.55, 0), Vector3(0, 45, 0))
	PropUtil.mesh(self, PropUtil.cylinder(0.0, 0.2, 0.08, 4), snow, Vector3(0, top + 0.6, 0), Vector3(0, 45, 0))
	PropUtil.mesh(self, PropUtil.sphere(0.04, 8), iron, Vector3(0, top + 0.67, 0))

	PropUtil.cylinder_shape(self, 0.15, top, Vector3(0, top * 0.5, 0))

	if light_enabled:
		var light := OmniLight3D.new()
		light.light_color = light_color
		light.light_energy = light_energy
		light.omni_range = light_range
		light.omni_attenuation = 1.3
		light.shadow_enabled = cast_shadow
		light.position = Vector3(0, top + 0.26, 0)
		light.set_meta(PropUtil.GENERATED_META, true)
		add_child(light)
