class_name EditorThumbnails
extends Node
## Miniaturas 3D dos itens da biblioteca do editor (peças originais, plataformas
## prontas, blocos do projeto). Um SubViewport escondido desenha um item por
## quadro, sob demanda, e guarda a imagem; nada é salvo em disco.

signal ready_for(entry_id: String, texture: Texture2D)

const SIZE := Vector2i(192, 144)

var assets: Dictionary = {}
var _cache := {}      # entry_id -> Texture2D
var _queue: Array = []  # [EditorCatalog.Entry]
var _busy := false
var _vp: SubViewport
var _stage: Node3D
var _cam: Camera3D


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_stage = Node3D.new()
	_vp.add_child(_stage)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_vp.add_child(_cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 1.1
	_vp.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.95)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)


func get_cached(entry_id: String) -> Texture2D:
	return _cache.get(entry_id)


## Pede a miniatura de [param entry]; o sinal ready_for avisa quando ficar pronta.
func request(entry: EditorCatalog.Entry) -> void:
	if _cache.has(entry.id) or _queue.has(entry):
		return
	_queue.append(entry)
	if not _busy:
		_busy = true  # um trabalho de cada vez (pedidos no mesmo quadro não abrem outro)
		_work.call_deferred()


func clear_queue() -> void:
	_queue.clear()


func _work() -> void:
	# Sem GPU (testes, servidor): não há o que desenhar.
	if DisplayServer.get_name() == "headless":
		_queue.clear()
		_busy = false
		return
	while not _queue.is_empty() and is_inside_tree():
		var entry: EditorCatalog.Entry = _queue.pop_front()
		var content := _build(entry)
		if content == null:
			continue
		_stage.add_child(content)
		_frame(content)
		# Dois quadros: o primeiro aplica a cena nova, o segundo é o desenhado.
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if not is_inside_tree():
			break
		var img := _vp.get_texture().get_image()
		content.queue_free()
		if img == null or img.is_empty():
			continue
		var tex := ImageTexture.create_from_image(img)
		_cache[entry.id] = tex
		ready_for.emit(entry.id, tex)
	_busy = false


func _build(entry: EditorCatalog.Entry) -> Node3D:
	var root := Node3D.new()
	var objects: Array = []
	if entry.prefab:
		objects = entry.prefab.objects
	else:
		objects = [{"type": entry.id, "pos": Vector3.ZERO, "yaw": 0.0, "props": entry.defaults}]
	for o: Dictionary in objects:
		var d := {"uid": 0, "type": o["type"], "pos": o["pos"], "yaw": o["yaw"], "scale": 1.0, "props": o["props"]}
		var n := CustomLevelBuilder.build_object(d, assets)
		if n == null:
			continue
		n.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(n)
		LevelEditor._pose_preview(n)
	if root.get_child_count() == 0:
		root.free()
		return null
	return root


## Câmera isométrica enquadrando o conteúdo.
func _frame(content: Node3D) -> void:
	var box := AABB()
	var first := true
	for m in content.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var b := mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		box = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	var center := box.get_center()
	var radius := maxf(box.size.length() * 0.5, 0.5)
	var dir := Vector3(1.0, 0.9, 1.2).normalized()
	_cam.look_at_from_position(center + dir * (radius * 4.0), center, Vector3.UP)
	_cam.size = radius * 2.1
	_cam.near = 0.05
	_cam.far = radius * 10.0
