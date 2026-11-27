@tool
class_name PresentModel
extends Node3D
## Visual de um presente (caixa + fita + laço). Usado como decoração agora e,
## na Etapa 2, como modelo dos presentes colecionáveis. Origem na base.

@export var box_size := Vector3(0.5, 0.45, 0.5):
	set(v):
		box_size = v
		_queue_rebuild()
@export var box_color := Color(0.8, 0.1, 0.15):
	set(v):
		box_color = v
		_queue_rebuild()
@export var ribbon_color := Color(1.0, 0.82, 0.3):
	set(v):
		ribbon_color = v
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
	var paper := MaterialLibrary.flat(box_color, 0.55)
	var ribbon := MaterialLibrary.flat(ribbon_color, 0.3, 0.5)
	var s := box_size
	var rw := minf(s.x, s.z) * 0.16
	PropUtil.mesh(self, PropUtil.box(s), paper, Vector3(0, s.y * 0.5, 0))
	PropUtil.mesh(self, PropUtil.box(Vector3(s.x + 0.01, s.y + 0.01, rw)), ribbon, Vector3(0, s.y * 0.5, 0))
	PropUtil.mesh(self, PropUtil.box(Vector3(rw, s.y + 0.01, s.z + 0.01)), ribbon, Vector3(0, s.y * 0.5, 0))
	var bow := minf(s.x, s.z) * 0.22
	PropUtil.mesh(self, PropUtil.torus(bow * 0.35, bow), ribbon, Vector3(-bow * 0.6, s.y + bow * 0.5, 0), Vector3(90, 0, 25))
	PropUtil.mesh(self, PropUtil.torus(bow * 0.35, bow), ribbon, Vector3(bow * 0.6, s.y + bow * 0.5, 0), Vector3(90, 0, -25))
