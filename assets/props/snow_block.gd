@tool
class_name SnowBlock
extends StaticBody3D
## Bloco sólido básico de construção (chão, plataforma, parede, rampa, chaminé).
##
## A ORIGEM fica no CENTRO DO TOPO (superfície onde se pisa): colocar o bloco em
## y = 0 significa que o chão está em y = 0. Isso simplifica o design de fases
## e o posicionamento em grade no editor.

@export var size := Vector3(4.0, 1.0, 4.0):
	set(v):
		size = v.max(Vector3(0.05, 0.05, 0.05))
		_queue_rebuild()
@export var surface: MaterialLibrary.Surface = MaterialLibrary.Surface.COBBLE:
	set(v):
		surface = v
		_queue_rebuild()
## Camada de neve sobre o topo (levemente maior que o bloco).
@export var snow_cap := false:
	set(v):
		snow_cap = v
		_queue_rebuild()
@export var snow_cap_thickness := 0.14:
	set(v):
		snow_cap_thickness = v
		_queue_rebuild()
@export var tint := Color.WHITE:
	set(v):
		tint = v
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


## Altura do topo caminhável, em coordenadas globais.
func get_top_y() -> float:
	return global_position.y


func _rebuild() -> void:
	_pending = false
	PropUtil.clear_generated(self)
	var cap := snow_cap_thickness if snow_cap else 0.0
	var base_h := maxf(size.y - cap, 0.05)
	var mat := MaterialLibrary.surface(surface, tint)
	PropUtil.mesh(self, PropUtil.box(Vector3(size.x, base_h, size.z)), mat, Vector3(0, -cap - base_h * 0.5, 0))
	if snow_cap:
		var snow := MaterialLibrary.surface(MaterialLibrary.Surface.SNOW)
		var over := 0.08
		PropUtil.mesh(self, PropUtil.box(Vector3(size.x + over, cap, size.z + over)), snow, Vector3(0, -cap * 0.5, 0))
	if collision_enabled:
		PropUtil.box_shape(self, size, Vector3(0, -size.y * 0.5, 0))
