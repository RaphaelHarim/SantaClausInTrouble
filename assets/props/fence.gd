@tool
class_name SnowFence
extends StaticBody3D
## Grade/parapeito com balaústres e neve. Origem no centro da base; estende-se
## ao longo do eixo X local. Balaústres e postes usam MultiMesh (1 draw call cada).

@export var length := 6.0:
	set(v):
		length = maxf(v, 0.5)
		_queue_rebuild()
@export var height := 1.0:
	set(v):
		height = maxf(v, 0.3)
		_queue_rebuild()
@export var post_spacing := 1.5:
	set(v):
		post_spacing = maxf(v, 0.4)
		_queue_rebuild()
@export var surface: MaterialLibrary.Surface = MaterialLibrary.Surface.PAINTED_WOOD:
	set(v):
		surface = v
		_queue_rebuild()
## Se verdadeiro, impede o jogador de atravessar (parapeito de segurança).
@export var solid := true:
	set(v):
		solid = v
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
	var mat := MaterialLibrary.surface(surface)
	var snow := MaterialLibrary.surface(MaterialLibrary.Surface.SNOW)
	var half := length * 0.5

	# Corrimão superior com neve e travessa inferior
	PropUtil.mesh(self, PropUtil.box(Vector3(length, 0.08, 0.12)), mat, Vector3(0, height - 0.04, 0))
	PropUtil.mesh(self, PropUtil.box(Vector3(length, 0.05, 0.14)), snow, Vector3(0, height + 0.02, 0))
	PropUtil.mesh(self, PropUtil.box(Vector3(length, 0.06, 0.08)), mat, Vector3(0, 0.12, 0))

	# Postes
	var posts: Array[Transform3D] = []
	var count := maxi(int(ceil(length / post_spacing)), 1)
	for i in count + 1:
		posts.append(Transform3D(Basis.IDENTITY, Vector3(-half + length * float(i) / count, height * 0.5 + 0.03, 0)))
	PropUtil.multimesh(self, PropUtil.box(Vector3(0.14, height + 0.06, 0.14)), mat, posts)

	# Balaústres
	var bars: Array[Transform3D] = []
	var n := maxi(int(length / 0.22), 1)
	for i in n:
		var x := -half + (float(i) + 0.5) * length / n
		bars.append(Transform3D(Basis.IDENTITY, Vector3(x, height * 0.5, 0)))
	PropUtil.multimesh(self, PropUtil.box(Vector3(0.045, height - 0.1, 0.045)), mat, bars)

	if solid:
		PropUtil.box_shape(self, Vector3(length, height + 0.6, 0.2), Vector3(0, (height + 0.6) * 0.5, 0))
