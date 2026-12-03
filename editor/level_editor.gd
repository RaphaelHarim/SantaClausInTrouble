class_name LevelEditor
extends Node3D
## Editor de fases 3D.
##
## Controles: botão direito + mouse olha; WASD move a câmera; Q/E desce/sobe;
## Shift acelera; roda do mouse avança. Clique esquerdo seleciona (Shift soma
## à seleção) e arrasta para mover. Com um objeto da biblioteca escolhido,
## cada clique coloca uma cópia. Atalhos: Del excluir · Ctrl+D duplicar ·
## Ctrl+C/Ctrl+V copiar/colar · Ctrl+Z/Ctrl+Y desfazer/refazer · Ctrl+G
## agrupar · Ctrl+Shift+G desagrupar · R girar 90° (Shift: 15°) · PgUp/PgDn
## subir/descer · +/- escala · F5 testar · Ctrl+S salvar · Esc cancela.

signal exit_requested

const SPAWN_UID := -1
const GRID_STEPS := [0.25, 0.5, 1.0, 2.0, 4.0]
const HISTORY_LIMIT := 100
const SELECT_COLOR := Color(1.0, 0.85, 0.2)
const PATH_COLOR := Color(0.3, 0.9, 1.0)

var level: CustomLevel
var assets: Dictionary = {}
var catalog: EditorCatalog
var dirty := false
var grid_step := 1.0
var snap := true
var selection: Array[int] = []
var place_entry: EditorCatalog.Entry
var clipboard: Array[Dictionary] = []
var testing := false

var camera: Camera3D
var cam_yaw := deg_to_rad(-30.0)
var cam_pitch := deg_to_rad(-35.0)
var _preview: Level
var _nodes := {}          # uid -> Node3D
var _spawn_marker: Node3D
var _undo: PackedStringArray = []
var _redo: PackedStringArray = []
var _drag_active := false
var _drag_start_point := Vector3.ZERO
var _drag_origins := {}   # uid -> Vector3
var _drag_snapshot := ""
var _looking := false
var _overlay: MeshInstance3D
var _overlay_mesh: ImmediateMesh
var _grid: MeshInstance3D
var _session: GameSession
var _test_camera_xform: Transform3D
var ui: LevelEditorUI
## Miniaturas 3D da biblioteca.
var thumbnails: EditorThumbnails


## [param data]: fase a editar (null = nova). [param p_assets]: {"sc1": OriginalAssets}.
func setup(data: CustomLevel, p_assets: Dictionary) -> void:
	level = data if data else CustomLevel.create()
	assets = p_assets
	catalog = EditorCatalog.build(assets)


func _ready() -> void:
	if level == null:
		setup(null, {})
	camera = Camera3D.new()
	camera.far = 3000.0
	camera.fov = 60.0
	add_child(camera)
	camera.position = level.spawn_pos + Vector3(-10, 12, 14)
	_apply_camera_rotation()
	camera.current = true
	_overlay_mesh = ImmediateMesh.new()
	_overlay = MeshInstance3D.new()
	_overlay.mesh = _overlay_mesh
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.vertex_color_use_as_albedo = true
	om.no_depth_test = true
	om.render_priority = 10
	_overlay.material_override = om
	add_child(_overlay)
	_grid = _make_grid()
	add_child(_grid)
	thumbnails = EditorThumbnails.new()
	thumbnails.assets = assets
	add_child(thumbnails)
	ui = LevelEditorUI.new()
	ui.editor = self
	add_child(ui)
	rebuild_all()
	_refresh_ui()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# =====================================================================================
# Pré-visualização
# =====================================================================================

func rebuild_all() -> void:
	if _preview:
		_preview.queue_free()
	_nodes.clear()
	_preview = CustomLevelBuilder.build(level, assets, true)
	_preview.name = "Preview"
	add_child(_preview)
	var objects := _preview.get_node("Objects")
	for n in objects.get_children():
		_nodes[int(n.get_meta(&"editor_uid"))] = n
		_pose_preview(n)
	_spawn_marker = SantaVisual.new()
	_spawn_marker.name = "SpawnMarker"
	_preview.add_child(_spawn_marker)
	var label := Label3D.new()
	label.text = "Início"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 2.4, 0)
	label.font_size = 48
	label.no_depth_test = true
	_spawn_marker.add_child(label)
	_update_spawn_marker()
	var kept: Array[int] = []
	for u in selection:
		if u == SPAWN_UID or not level.find(u).is_empty():
			kept.append(u)
	selection = kept


func rebuild_object(uid: int) -> void:
	if uid == SPAWN_UID:
		_update_spawn_marker()
		return
	if _nodes.has(uid):
		(_nodes[uid] as Node3D).queue_free()
		_nodes.erase(uid)
	var o := level.find(uid)
	if o.is_empty():
		return
	var n := CustomLevelBuilder.build_object(o, assets)
	if n == null:
		return
	n.process_mode = Node.PROCESS_MODE_DISABLED
	_preview.get_node("Objects").add_child(n)
	_nodes[uid] = n
	_pose_preview(n)


## Personagens congelados no editor ficam na pose "parada" (não na pose T).
static func _pose_preview(n: Node) -> void:
	if n is OriginalEnemy and (n as OriginalEnemy).animated:
		var e := n as OriginalEnemy
		e.animated.play(e.idle_clip, 0.0)
		e.animated.player.seek(0.0, true)


func _update_spawn_marker() -> void:
	if _spawn_marker:
		_spawn_marker.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(level.spawn_yaw)), level.spawn_pos)


func get_node_for(uid: int) -> Node3D:
	return _spawn_marker if uid == SPAWN_UID else _nodes.get(uid)


# =====================================================================================
# Operações de edição (públicas e testáveis)
# =====================================================================================

func place(entry_id: String, pos: Vector3) -> int:
	var entry := catalog.get_entry(entry_id)
	if entry == null:
		return 0
	if entry.prefab:
		return _place_prefab(entry.prefab, pos)
	_push_undo()
	var uid := level.add_object(entry_id, snap_vec(pos), 0.0, 1.0, entry.defaults)
	rebuild_object(uid)
	select([uid])
	_mark_dirty()
	return uid


## Plataforma pronta: todas as peças, agrupadas, com o topo na altura do cursor.
func _place_prefab(pf: PlatformPrefabs.Prefab, pos: Vector3) -> int:
	_push_undo()
	var at := snap_vec(pos)
	var g := level.next_group
	level.next_group += 1
	var uids: Array[int] = []
	for o in pf.objects:
		var uid := level.add_object(o["type"], at + (o["pos"] as Vector3), float(o["yaw"]), 1.0, o["props"])
		level.find(uid)["group"] = g
		rebuild_object(uid)
		uids.append(uid)
	select(uids)
	_mark_dirty()
	return uids[0] if not uids.is_empty() else 0


func select(uids: Array, additive: bool = false) -> void:
	var expanded: Array[int] = []
	if additive:
		expanded.append_array(selection)
	for u: int in uids:
		for g in _group_members(u):
			if not expanded.has(g):
				expanded.append(g)
	selection = expanded
	_refresh_ui()


func move_selected(delta: Vector3) -> void:
	if selection.is_empty():
		return
	_push_undo()
	for uid in selection:
		_set_pos(uid, _get_pos(uid) + delta)
	_mark_dirty()


func rotate_selected(degrees: float) -> void:
	if selection.is_empty():
		return
	_push_undo()
	var center := _selection_center()
	var b := Basis(Vector3.UP, deg_to_rad(degrees))
	for uid in selection:
		if uid == SPAWN_UID:
			level.spawn_yaw = fmod(level.spawn_yaw + degrees, 360.0)
		else:
			var o := level.find(uid)
			o["yaw"] = fmod(float(o["yaw"]) + degrees, 360.0)
			if selection.size() > 1:
				o["pos"] = center + b * ((o["pos"] as Vector3) - center)
		rebuild_object(uid)
	_mark_dirty()


func scale_selected(factor: float) -> void:
	var changed := false
	for uid in selection:
		if uid == SPAWN_UID:
			continue
		if not changed:
			_push_undo()
			changed = true
		var o := level.find(uid)
		o["scale"] = clampf(float(o["scale"]) * factor, 0.1, 20.0)
		rebuild_object(uid)
	if changed:
		_mark_dirty()


func delete_selected() -> void:
	var targets := _selected_objects()
	if targets.is_empty():
		return
	_push_undo()
	for uid in targets:
		level.remove(uid)
		rebuild_object(uid)
	selection.clear()
	_mark_dirty()
	_refresh_ui()


func duplicate_selected() -> void:
	copy_selected()
	paste(_selection_center() + Vector3(maxf(grid_step, 1.0) * 2.0, 0, 0))


func copy_selected() -> void:
	clipboard.clear()
	var center := _selection_center()
	for uid in selection:
		if uid == SPAWN_UID:
			continue
		var o := level.find(uid).duplicate(true)
		o["pos"] = (o["pos"] as Vector3) - center
		clipboard.append(o)


func paste(at: Vector3) -> void:
	if clipboard.is_empty():
		return
	_push_undo()
	var new_uids: Array[int] = []
	var group_map := {}
	for o in clipboard:
		var uid := level.add_object(o["type"], snap_vec(at + (o["pos"] as Vector3)), o["yaw"], o["scale"], o["props"])
		var g := int(o["group"])
		if g > 0:
			if not group_map.has(g):
				group_map[g] = level.next_group
				level.next_group += 1
			level.find(uid)["group"] = group_map[g]
		rebuild_object(uid)
		new_uids.append(uid)
	selection = new_uids
	_mark_dirty()
	_refresh_ui()


func group_selected() -> void:
	var targets := _selected_objects()
	if targets.size() < 2:
		return
	_push_undo()
	var g := level.next_group
	level.next_group += 1
	for uid in targets:
		level.find(uid)["group"] = g
	_mark_dirty()
	_refresh_ui()


func ungroup_selected() -> void:
	if selection.is_empty():
		return
	_push_undo()
	for uid in selection:
		if uid != SPAWN_UID:
			level.find(uid)["group"] = 0
	_mark_dirty()
	_refresh_ui()


func set_object_value(uid: int, key: String, value: Variant) -> void:
	_push_undo()
	if uid == SPAWN_UID:
		match key:
			"pos": level.spawn_pos = value
			"yaw": level.spawn_yaw = value
	else:
		var o := level.find(uid)
		if o.is_empty():
			return
		if key in ["pos", "yaw", "scale"]:
			o[key] = value
		else:
			o["props"][key] = value
	rebuild_object(uid)
	_mark_dirty()


func set_level_value(key: String, value: Variant) -> void:
	_push_undo()
	level.set(key, value)
	if key == "environment":
		rebuild_all()
	_mark_dirty()


func undo() -> void:
	if _undo.is_empty():
		return
	_redo.append(level.to_json())
	_restore(_undo[_undo.size() - 1])
	_undo.remove_at(_undo.size() - 1)


func redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(level.to_json())
	_restore(_redo[_redo.size() - 1])
	_redo.remove_at(_redo.size() - 1)


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func save() -> Error:
	var err := LevelStore.save(level)
	if err == OK:
		dirty = false
		_refresh_ui()
	return err


func snap_vec(v: Vector3) -> Vector3:
	if not snap:
		return v
	return Vector3(snappedf(v.x, grid_step), snappedf(v.y, 0.25), snappedf(v.z, grid_step))


func _push_undo() -> void:
	_undo.append(level.to_json())
	if _undo.size() > HISTORY_LIMIT:
		_undo.remove_at(0)
	_redo.clear()


func _restore(json: String) -> void:
	var restored := CustomLevel.from_json(json)
	if restored == null:
		return
	level = restored
	rebuild_all()
	_mark_dirty()
	_refresh_ui()


func _mark_dirty() -> void:
	dirty = true
	if ui:
		ui.refresh_toolbar()


func _refresh_ui() -> void:
	if ui:
		ui.refresh()


func _group_members(uid: int) -> Array[int]:
	var out: Array[int] = [uid]
	if uid == SPAWN_UID:
		return out
	var g := int(level.find(uid).get("group", 0))
	if g <= 0:
		return out
	out.clear()
	for o in level.objects:
		if int(o["group"]) == g:
			out.append(int(o["uid"]))
	return out


func _selected_objects() -> Array[int]:
	var out: Array[int] = []
	for u in selection:
		if u != SPAWN_UID:
			out.append(u)
	return out


func _get_pos(uid: int) -> Vector3:
	return level.spawn_pos if uid == SPAWN_UID else level.find(uid)["pos"]


func _set_pos(uid: int, p: Vector3) -> void:
	if uid == SPAWN_UID:
		level.spawn_pos = p
	else:
		level.find(uid)["pos"] = p
	rebuild_object(uid)


func _selection_center() -> Vector3:
	if selection.is_empty():
		return Vector3.ZERO
	var c := Vector3.ZERO
	for uid in selection:
		c += _get_pos(uid)
	return c / selection.size()


# =====================================================================================
# Teste da fase (PLAY)
# =====================================================================================

func test_play() -> void:
	if testing:
		return
	testing = true
	_test_camera_xform = camera.transform
	_preview.visible = false
	_preview.process_mode = Node.PROCESS_MODE_DISABLED
	_grid.visible = false
	_overlay.visible = false
	ui.visible = false
	_session = GameSession.new()
	_session.name = "TestSession"
	_session.level_instance = CustomLevelBuilder.build(level, assets)
	_session.rules = CustomLevelBuilder.make_rules(level)
	_session.quit_requested.connect(end_test)
	_session.restart_requested.connect(_restart_test)
	_session.level_completed.connect(func(_s: int) -> void: _test_result("Fase concluída!"))
	_session.game_over.connect(func(_r: StringName) -> void: _test_result("Fim de jogo"))
	add_child(_session)
	_session.pause_menu.quit_text = "Voltar ao editor"


func _restart_test() -> void:
	await end_test()
	test_play()


func _test_result(title: String) -> void:
	var r := ResultScreen.new()
	r.title = title
	r.lines = PackedStringArray(["Presentes: %d/%d" % [_session.rules.presents_collected, _session.rules.presents_total]])
	r.buttons = [[&"again", "Testar de novo"], [&"editor", "Voltar ao editor"]]
	r.chosen.connect(_on_test_result_chosen)
	add_child(r)
	ScreenFader.fade_in(0.2)


func _on_test_result_chosen(id: StringName) -> void:
	if id == &"again":
		_restart_test()
	else:
		end_test()


## Volta ao editor exatamente como estava (câmera, seleção, histórico).
func end_test() -> void:
	if not testing:
		return
	get_tree().paused = false
	if _session and is_instance_valid(_session):
		_session.queue_free()
		await _session.tree_exited
	_session = null
	testing = false
	_preview.visible = true
	_preview.process_mode = Node.PROCESS_MODE_INHERIT
	for n: Node3D in _nodes.values():
		n.process_mode = Node.PROCESS_MODE_DISABLED
	_grid.visible = true
	_overlay.visible = true
	ui.visible = true
	camera.transform = _test_camera_xform
	camera.current = true
	ScreenFader.fade_in(0.0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# =====================================================================================
# Entrada: câmera, seleção, colocação, arrasto
# =====================================================================================

func _process(delta: float) -> void:
	if testing:
		return
	_move_camera(delta)
	_draw_overlay()
	_grid.position = Vector3(snappedf(camera.position.x, 4.0), _grid.position.y, snappedf(camera.position.z, 4.0))


func _text_focus() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func _move_camera(delta: float) -> void:
	if _text_focus():
		return
	var dir := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): dir.z -= 1
	if Input.is_physical_key_pressed(KEY_S): dir.z += 1
	if Input.is_physical_key_pressed(KEY_A): dir.x -= 1
	if Input.is_physical_key_pressed(KEY_D): dir.x += 1
	if Input.is_physical_key_pressed(KEY_E): dir.y += 1
	if Input.is_physical_key_pressed(KEY_Q): dir.y -= 1
	if Input.is_key_pressed(KEY_CTRL) or dir == Vector3.ZERO:
		return
	var speed := 30.0 if Input.is_key_pressed(KEY_SHIFT) else 12.0
	var flat := Basis(Vector3.UP, cam_yaw)
	camera.position += (flat * Vector3(dir.x, 0, dir.z)).normalized() * speed * delta * Vector2(dir.x, dir.z).length()
	camera.position.y += dir.y * speed * delta


func _apply_camera_rotation() -> void:
	cam_pitch = clampf(cam_pitch, deg_to_rad(-89), deg_to_rad(89))
	camera.basis = Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch)


func _unhandled_input(event: InputEvent) -> void:
	if testing:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_RIGHT:
				_looking = mb.pressed
				if DisplayServer.get_name() != "headless":
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mb.pressed else Input.MOUSE_MODE_VISIBLE
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					var f := -camera.basis.z * (2.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -2.0)
					camera.position += f
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_on_left_press(mb.position, mb.shift_pressed)
				else:
					_finish_drag()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _looking:
			cam_yaw -= mm.relative.x * 0.004
			cam_pitch -= mm.relative.y * 0.004
			_apply_camera_rotation()
		elif _drag_active:
			_update_drag(mm.position)
	elif event is InputEventKey and event.pressed and not event.echo and not _text_focus():
		if _handle_shortcut(event as InputEventKey):
			get_viewport().set_input_as_handled()


func _handle_shortcut(k: InputEventKey) -> bool:
	var ctrl := k.ctrl_pressed or k.meta_pressed
	match k.physical_keycode:
		KEY_DELETE, KEY_BACKSPACE:
			delete_selected()
		KEY_D when ctrl:
			duplicate_selected()
		KEY_C when ctrl:
			copy_selected()
		KEY_V when ctrl:
			paste(cursor_point(get_viewport().get_mouse_position()))
		KEY_Z when ctrl:
			if k.shift_pressed:
				redo()
			else:
				undo()
		KEY_Y when ctrl:
			redo()
		KEY_G when ctrl:
			if k.shift_pressed:
				ungroup_selected()
			else:
				group_selected()
		KEY_S when ctrl:
			ui.on_save()
		KEY_R:
			rotate_selected(15.0 if k.shift_pressed else 90.0)
		KEY_PAGEUP:
			move_selected(Vector3(0, 0.25 if k.shift_pressed else maxf(grid_step, 0.5), 0))
		KEY_PAGEDOWN:
			move_selected(Vector3(0, -(0.25 if k.shift_pressed else maxf(grid_step, 0.5)), 0))
		KEY_EQUAL, KEY_KP_ADD:
			scale_selected(1.1)
		KEY_MINUS, KEY_KP_SUBTRACT:
			scale_selected(1.0 / 1.1)
		KEY_F5:
			test_play()
		KEY_ESCAPE:
			place_entry = null
			select([])
		_:
			return false
	return true


func _on_left_press(screen: Vector2, shift: bool) -> void:
	if place_entry:
		place(place_entry.id, cursor_point(screen))
		return
	var hit := pick(screen)
	if hit == 0:
		if not shift:
			select([])
		return
	if not selection.has(hit):
		select([hit], shift)
	_begin_drag(screen)


## Ponto do cenário sob o cursor: topo do objeto atingido ou plano da grade.
func cursor_point(screen: Vector2) -> Vector3:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var best_t := INF
	var best_point := Vector3.ZERO
	for uid: int in _nodes:
		var box := node_aabb(_nodes[uid])
		var t := _ray_aabb(from, dir, box)
		if t >= 0.0 and t < best_t:
			best_t = t
			var p := from + dir * t
			best_point = Vector3(p.x, box.end.y, p.z)
	if best_t < INF:
		return snap_vec(best_point)
	var hit: Variant = Plane(Vector3.UP, _grid.position.y).intersects_ray(from, dir)
	return snap_vec(hit if hit != null else from + dir * 20.0)


## uid do objeto sob o cursor (0 = nada).
func pick(screen: Vector2) -> int:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var best_t := INF
	var best := 0
	var candidates := _nodes.duplicate()
	candidates[SPAWN_UID] = _spawn_marker
	for uid: int in candidates:
		var t := _ray_aabb(from, dir, node_aabb(candidates[uid]))
		if t >= 0.0 and t < best_t:
			best_t = t
			best = uid
	return best


func _begin_drag(screen: Vector2) -> void:
	_drag_snapshot = level.to_json()
	_drag_origins.clear()
	for uid in selection:
		_drag_origins[uid] = _get_pos(uid)
	var y := _get_pos(selection[0]).y if not selection.is_empty() else 0.0
	var hit: Variant = Plane(Vector3.UP, y).intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	if hit == null:
		return
	_drag_start_point = hit
	_drag_active = true


func _update_drag(screen: Vector2) -> void:
	var y := _drag_start_point.y
	var hit: Variant = Plane(Vector3.UP, y).intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	if hit == null:
		return
	var delta: Vector3 = (hit as Vector3) - _drag_start_point
	if snap:
		delta = Vector3(snappedf(delta.x, grid_step), 0, snappedf(delta.z, grid_step))
	for uid: int in _drag_origins:
		var p: Vector3 = _drag_origins[uid] + Vector3(delta.x, 0, delta.z)
		if uid == SPAWN_UID:
			level.spawn_pos = p
		else:
			level.find(uid)["pos"] = p
		rebuild_object(uid)


func _finish_drag() -> void:
	if not _drag_active:
		return
	_drag_active = false
	if level.to_json() != _drag_snapshot:
		_undo.append(_drag_snapshot)
		_redo.clear()
		_mark_dirty()
		_refresh_ui()


# =====================================================================================
# Geometria auxiliar
# =====================================================================================

static func node_aabb(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is VisualInstance3D and not (n is Light3D) and not (n is GPUParticles3D) and not (n is CPUParticles3D) and not (n is Label3D):
			var vi := n as VisualInstance3D
			var b := vi.global_transform * vi.get_aabb()
			if b.size.length() > 0.0001:
				box = b if first else box.merge(b)
				first = false
		stack.append_array(n.get_children())
	if first:
		box = AABB(node.global_position - Vector3.ONE * 0.5, Vector3.ONE)
	return box.grow(0.05)


static func _ray_aabb(from: Vector3, dir: Vector3, box: AABB) -> float:
	var tmin := -INF
	var tmax := INF
	for i in 3:
		if absf(dir[i]) < 0.000001:
			if from[i] < box.position[i] or from[i] > box.end[i]:
				return -1.0
		else:
			var t1 := (box.position[i] - from[i]) / dir[i]
			var t2 := (box.end[i] - from[i]) / dir[i]
			tmin = maxf(tmin, minf(t1, t2))
			tmax = minf(tmax, maxf(t1, t2))
	if tmax < maxf(tmin, 0.0):
		return -1.0
	return maxf(tmin, 0.0)


func _draw_overlay() -> void:
	_overlay_mesh.clear_surfaces()
	if selection.is_empty():
		return
	_overlay_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for uid in selection:
		var n := get_node_for(uid)
		if n == null:
			continue
		var b := node_aabb(n)
		_overlay_mesh.surface_set_color(SELECT_COLOR)
		for e in _box_edges(b):
			_overlay_mesh.surface_add_vertex(e)
		if uid != SPAWN_UID:
			var o := level.find(uid)
			var off: Variant = o["props"].get("offset")
			if off is Vector3:
				_overlay_mesh.surface_set_color(PATH_COLOR)
				_overlay_mesh.surface_add_vertex(o["pos"])
				_overlay_mesh.surface_add_vertex((o["pos"] as Vector3) + (off as Vector3))
	_overlay_mesh.surface_end()


static func _box_edges(b: AABB) -> PackedVector3Array:
	var c := [b.position, b.position + Vector3(b.size.x, 0, 0), b.position + Vector3(b.size.x, 0, b.size.z), b.position + Vector3(0, 0, b.size.z)]
	var out := PackedVector3Array()
	for i in 4:
		var a: Vector3 = c[i]
		var n: Vector3 = c[(i + 1) % 4]
		var up := Vector3(0, b.size.y, 0)
		out.append_array([a, n, a + up, n + up, a, a + up])
	return out


func _make_grid() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(240, 240)
	mi.mesh = plane
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float step_size = 1.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = abs(fract(wp.xz / step_size - 0.5) - 0.5) / fwidth(wp.xz / step_size);
	vec2 m = abs(fract(wp.xz / (step_size * 8.0) - 0.5) - 0.5) / fwidth(wp.xz / (step_size * 8.0));
	float line = 1.0 - min(min(g.x, g.y), 1.0);
	float major = 1.0 - min(min(m.x, m.y), 1.0);
	float fade = 1.0 - smoothstep(30.0, 110.0, length(wp.xz - CAMERA_POSITION_WORLD.xz));
	ALBEDO = mix(vec3(0.55, 0.7, 1.0), vec3(1.0, 0.85, 0.4), major);
	ALPHA = max(line * 0.22, major * 0.45) * fade;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func set_grid_step(step: float) -> void:
	grid_step = step
	(_grid.material_override as ShaderMaterial).set_shader_parameter("step_size", step)


func set_grid_height(y: float) -> void:
	_grid.position.y = y


func get_grid_height() -> float:
	return _grid.position.y
