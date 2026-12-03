class_name LevelEditorUI
extends CanvasLayer
## Interface do editor: barra de ferramentas, biblioteca (esquerda),
## propriedades / configurações da fase (direita) e barra de status.

const HELP := "Botão direito + mouse: olhar · WASD/QE: mover câmera · Clique: selecionar/colocar · Shift+clique: somar · Arrastar: mover · R: girar · PgUp/PgDn: altura · +/-: escala · Del · Ctrl+D/C/V/Z/Y/G/S · F5: testar · Esc"

var editor: LevelEditor

var _root: Control
var _name_label: Label
var _undo_btn: Button
var _redo_btn: Button
var _category: OptionButton
var _search: LineEdit
var _items: ItemList
var _tool_label: Label
var _props: VBoxContainer
var _grid_steps: OptionButton
var _snap: CheckBox
var _grid_height: SpinBox
var _confirm_exit: ConfirmationDialog
var _message: AcceptDialog
var _updating := false


func _ready() -> void:
	layer = 30
	_root = Control.new()
	_root.theme = _make_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_toolbar()
	_build_library()
	_build_properties()
	var status := Label.new()
	status.text = HELP
	status.theme_type_variation = &"HintLabel"
	status.add_theme_font_size_override("font_size", 15)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	status.offset_top = -30
	status.offset_left = 360
	status.offset_right = -450
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_exit = ConfirmationDialog.new()
	_confirm_exit.title = "Alterações não salvas"
	_confirm_exit.dialog_text = "Salvar a fase antes de sair?"
	_confirm_exit.ok_button_text = "Salvar e sair"
	_confirm_exit.add_button("Sair sem salvar", true, "discard")
	_confirm_exit.confirmed.connect(func() -> void:
		on_save()
		editor.exit_requested.emit())
	_confirm_exit.custom_action.connect(func(_a: StringName) -> void:
		_confirm_exit.hide()
		editor.exit_requested.emit())
	add_child(_confirm_exit)
	_message = AcceptDialog.new()
	add_child(_message)
	_fill_categories()


func _make_theme() -> Theme:
	var t := UiTheme.get_theme().duplicate() as Theme
	t.default_font_size = 18
	t.set_font_size("font_size", "Button", 18)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := (t.get_stylebox(state, "Button") as StyleBoxFlat).duplicate() as StyleBoxFlat
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 5
		sb.content_margin_bottom = 5
		sb.set_corner_radius_all(8)
		t.set_stylebox(state, "Button", sb)
	var panel := (t.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).duplicate() as StyleBoxFlat
	panel.content_margin_left = 12
	panel.content_margin_right = 12
	panel.content_margin_top = 10
	panel.content_margin_bottom = 10
	panel.set_corner_radius_all(10)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_constant("separation", "VBoxContainer", 6)
	t.set_constant("separation", "HBoxContainer", 6)
	return t


# --- Barra de ferramentas ------------------------------------------------------------------

func _build_toolbar() -> void:
	var bar := PanelContainer.new()
	_root.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var h := HBoxContainer.new()
	bar.add_child(h)
	_tb(h, "◀ Sair", _on_exit)
	_tb(h, "Salvar", on_save)
	var play := _tb(h, "▶ Testar (F5)", func() -> void: editor.test_play())
	play.add_theme_color_override("font_color", UiTheme.GOLD)
	h.add_child(VSeparator.new())
	_undo_btn = _tb(h, "Desfazer", func() -> void: editor.undo())
	_redo_btn = _tb(h, "Refazer", func() -> void: editor.redo())
	h.add_child(VSeparator.new())
	_tb(h, "Duplicar", func() -> void: editor.duplicate_selected())
	_tb(h, "Excluir", func() -> void: editor.delete_selected())
	_tb(h, "Agrupar", func() -> void: editor.group_selected())
	_tb(h, "Desagrupar", func() -> void: editor.ungroup_selected())
	_tb(h, "Girar 90°", func() -> void: editor.rotate_selected(90.0))
	h.add_child(VSeparator.new())
	var gl := Label.new()
	gl.text = "Grade"
	h.add_child(gl)
	_grid_steps = OptionButton.new()
	for s: float in LevelEditor.GRID_STEPS:
		_grid_steps.add_item("%s m" % s)
	_grid_steps.selected = LevelEditor.GRID_STEPS.find(1.0)
	_grid_steps.item_selected.connect(func(i: int) -> void: editor.set_grid_step(LevelEditor.GRID_STEPS[i]))
	h.add_child(_grid_steps)
	_snap = CheckBox.new()
	_snap.text = "Encaixar"
	_snap.button_pressed = true
	_snap.toggled.connect(func(on: bool) -> void: editor.snap = on)
	h.add_child(_snap)
	var hl := Label.new()
	hl.text = "Altura"
	h.add_child(hl)
	_grid_height = SpinBox.new()
	_grid_height.min_value = -200
	_grid_height.max_value = 400
	_grid_height.step = 0.5
	_grid_height.value_changed.connect(func(v: float) -> void: editor.set_grid_height(v))
	h.add_child(_grid_height)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)
	_name_label = Label.new()
	_name_label.add_theme_color_override("font_color", UiTheme.GOLD)
	h.add_child(_name_label)


func _tb(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func refresh_toolbar() -> void:
	if _name_label == null:
		return
	_name_label.text = editor.level.name + (" *" if editor.dirty else "")
	_undo_btn.disabled = not editor.can_undo()
	_redo_btn.disabled = not editor.can_redo()


func on_save() -> void:
	var err := editor.save()
	if err != OK:
		show_message("Não foi possível salvar: %s" % error_string(err))
	else:
		refresh_toolbar()


func _on_exit() -> void:
	if editor.dirty:
		_confirm_exit.popup_centered()
	else:
		editor.exit_requested.emit()


func show_message(text: String) -> void:
	_message.dialog_text = text
	_message.popup_centered()


# --- Biblioteca -------------------------------------------------------------------------------

func _build_library() -> void:
	var panel := PanelContainer.new()
	_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_top = 64
	panel.offset_bottom = -40
	panel.offset_right = 360
	var v := VBoxContainer.new()
	panel.add_child(v)
	var t := Label.new()
	t.text = "Biblioteca"
	t.add_theme_color_override("font_color", UiTheme.GOLD)
	v.add_child(t)
	_category = OptionButton.new()
	_category.item_selected.connect(func(_i: int) -> void: _fill_items())
	v.add_child(_category)
	_search = LineEdit.new()
	_search.placeholder_text = "Buscar…"
	_search.text_changed.connect(func(_t: String) -> void: _fill_items())
	v.add_child(_search)
	_items = ItemList.new()
	_items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Grade de miniaturas 3D (EditorThumbnails), duas por linha.
	_items.icon_mode = ItemList.ICON_MODE_TOP
	_items.max_columns = 2
	_items.same_column_width = true
	_items.fixed_column_width = 150
	_items.fixed_icon_size = Vector2i(144, 108)
	_items.max_text_lines = 3
	_items.add_theme_font_size_override("font_size", 15)
	editor.thumbnails.ready_for.connect(_on_thumbnail)
	_items.item_selected.connect(_on_item_selected)
	v.add_child(_items)
	_tool_label = Label.new()
	_tool_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tool_label.theme_type_variation = &"HintLabel"
	v.add_child(_tool_label)
	var sel := Button.new()
	sel.text = "Ferramenta: selecionar (Esc)"
	sel.focus_mode = Control.FOCUS_NONE
	sel.pressed.connect(func() -> void:
		editor.place_entry = null
		_items.deselect_all()
		refresh())
	v.add_child(sel)


func _fill_categories() -> void:
	_category.clear()
	for c in EditorCatalog.CATEGORIES:
		var n := editor.catalog.in_category(c).size()
		_category.add_item("%s (%d)" % [c, n])
		_category.set_item_metadata(_category.item_count - 1, c)
	_category.selected = 0
	_fill_items()


func _fill_items() -> void:
	_items.clear()
	var cat: String = _category.get_item_metadata(_category.selected) if _category.selected >= 0 else ""
	var list := editor.catalog.in_category(cat, _search.text)
	editor.thumbnails.clear_queue()
	for e in list:
		_items.add_item("%s  [%s]" % [e.name, e.source], editor.thumbnails.get_cached(e.id))
		_items.set_item_metadata(_items.item_count - 1, e.id)
		_items.set_item_tooltip(_items.item_count - 1, e.name)
		if editor.thumbnails.get_cached(e.id) == null:
			editor.thumbnails.request(e)
	if list.is_empty():
		_items.add_item("(vazio — %s)" % ("configure o jogo original na tela inicial" if cat.contains("SC") else "nada encontrado"))
		_items.set_item_disabled(0, true)


func _on_thumbnail(entry_id: String, tex: Texture2D) -> void:
	for i in _items.item_count:
		if _items.get_item_metadata(i) == entry_id:
			_items.set_item_icon(i, tex)
			return


func _on_item_selected(i: int) -> void:
	editor.place_entry = editor.catalog.get_entry(_items.get_item_metadata(i))
	refresh()


# --- Propriedades -----------------------------------------------------------------------------

func _build_properties() -> void:
	var panel := PanelContainer.new()
	_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_top = 64
	panel.offset_bottom = -40
	panel.offset_left = -440
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_props = VBoxContainer.new()
	_props.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_props)


func refresh() -> void:
	if _props == null:
		return
	refresh_toolbar()
	_tool_label.text = "Colocando: %s — clique no cenário." % editor.place_entry.name if editor.place_entry else "Selecione um objeto para colocar, ou clique no cenário para selecionar."
	_updating = true
	for c in _props.get_children():
		c.queue_free()
	var sel := editor.selection
	if sel.is_empty():
		_level_settings()
	elif sel.size() == 1:
		_object_props(sel[0])
	else:
		_title("%d objetos selecionados" % sel.size())
		_hint("Arraste para mover juntos; R gira o conjunto; Ctrl+G agrupa.")
	_updating = false


func _title(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", UiTheme.GOLD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_props.add_child(l)


func _hint(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"HintLabel"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_props.add_child(l)


func _row(label: String, control: Control) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(118, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)
	_props.add_child(h)


func _spin(value: float, min_v: float, max_v: float, step: float, on_change: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.allow_greater = true
	s.allow_lesser = true
	s.value = value
	s.custom_minimum_size = Vector2(60, 0)
	s.value_changed.connect(func(v: float) -> void:
		if not _updating:
			on_change.call(v))
	return s


func _vec_editor(value: Vector3, step: float, on_change: Callable) -> Control:
	var h := HBoxContainer.new()
	var current := [value]
	for axis in 3:
		var s := _spin(value[axis], -10000, 10000, step, func(v: float) -> void:
			var nv: Vector3 = current[0]
			nv[axis] = v
			current[0] = nv
			on_change.call(nv))
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(s)
	return h


func _object_props(uid: int) -> void:
	if uid == LevelEditor.SPAWN_UID:
		_title("Início da fase")
		_row("Posição", _vec_editor(editor.level.spawn_pos, 0.25, func(v: Vector3) -> void: editor.set_object_value(uid, "pos", v)))
		_row("Direção (°)", _spin(editor.level.spawn_yaw, -360, 360, 15, func(v: float) -> void: editor.set_object_value(uid, "yaw", v)))
		return
	var o := editor.level.find(uid)
	var entry := editor.catalog.get_entry(o["type"])
	_title(entry.name if entry else String(o["type"]))
	_hint("Origem: %s%s" % [entry.source if entry else "indisponível", "  ·  grupo %d" % o["group"] if int(o["group"]) > 0 else ""])
	_row("Posição", _vec_editor(o["pos"], 0.25, func(v: Vector3) -> void: editor.set_object_value(uid, "pos", v)))
	_row("Rotação Y (°)", _spin(o["yaw"], -360, 360, 15, func(v: float) -> void: editor.set_object_value(uid, "yaw", v)))
	_row("Escala", _spin(o["scale"], 0.1, 20, 0.05, func(v: float) -> void: editor.set_object_value(uid, "scale", v)))
	if entry == null:
		_hint("Este elemento precisa dos arquivos do jogo original para ser exibido.")
		return
	var props: Dictionary = o["props"]
	for f in entry.fields:
		var key: String = f["key"]
		var value: Variant = props.get(key, entry.defaults.get(key))
		match f["type"]:
			"vec3":
				_row(f["label"], _vec_editor(value if value is Vector3 else Vector3.ZERO, 0.25, func(v: Vector3) -> void: editor.set_object_value(uid, key, v)))
			"float":
				_row(f["label"], _spin(float(value) if value != null else 0.0, f["min"], f["max"], f["step"], func(v: float) -> void: editor.set_object_value(uid, key, v)))
			"bool":
				var cb := CheckBox.new()
				cb.text = "Ativado"
				cb.button_pressed = bool(value)
				cb.toggled.connect(func(on: bool) -> void:
					if not _updating:
						editor.set_object_value(uid, key, on))
				_row(f["label"], cb)
			"enum":
				var ob := OptionButton.new()
				for opt in (f["options"] as PackedStringArray):
					ob.add_item(opt)
				ob.selected = clampi(int(value) if value != null else 0, 0, ob.item_count - 1)
				ob.item_selected.connect(func(i: int) -> void: editor.set_object_value(uid, key, i))
				_row(f["label"], ob)


func _level_settings() -> void:
	var l := editor.level
	_title("Configurações da fase")
	var name_edit := LineEdit.new()
	name_edit.text = l.name
	name_edit.text_submitted.connect(func(t: String) -> void: editor.set_level_value("name", t.strip_edges().left(80)))
	name_edit.focus_exited.connect(func() -> void:
		if name_edit.text != editor.level.name:
			editor.set_level_value("name", name_edit.text.strip_edges().left(80)))
	_row("Nome", name_edit)
	var desc := TextEdit.new()
	desc.text = l.description
	desc.custom_minimum_size = Vector2(0, 80)
	desc.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	desc.focus_exited.connect(func() -> void:
		if desc.text != editor.level.description:
			editor.set_level_value("description", desc.text.left(1000)))
	_row("Descrição", desc)
	var diff := OptionButton.new()
	for d in EditorCatalog.DIFFICULTIES:
		diff.add_item(d)
	diff.selected = l.difficulty
	diff.item_selected.connect(func(i: int) -> void: editor.set_level_value("difficulty", i))
	_row("Dificuldade", diff)
	var env := OptionButton.new()
	for e in ["Automático", "Noite do SC1 (céu original)", "Vila do projeto", "SC2 (céu, sons e música)"]:
		env.add_item(e)
	var envs := ["auto", "sc1", "project", "sc2"]
	env.selected = envs.find(l.environment)
	env.item_selected.connect(func(i: int) -> void: editor.set_level_value("environment", envs[i]))
	_row("Cenário", env)
	var music := CheckBox.new()
	music.button_pressed = l.music
	music.text = "Música original (se disponível)"
	music.toggled.connect(func(on: bool) -> void: editor.set_level_value("music", on))
	_row("Música", music)
	_row("Tempo limite (s)", _spin(l.time_limit, 30, 3600, 10, func(v: float) -> void: editor.set_level_value("time_limit", v)))
	var allp := CheckBox.new()
	allp.button_pressed = l.require_all_presents
	allp.text = "Exigir todos os presentes"
	allp.toggled.connect(func(on: bool) -> void: editor.set_level_value("require_all_presents", on))
	_row("Vitória", allp)
	var counts := "Objetos: %d · Presentes: %d · Inimigos: %d · Saídas: %d" % [l.objects.size(), _count(["present", "PRESENT"]),
		_count_category("Inimigos"), _count(["exit", "EXIT"])]
	_hint(counts)
	if _count(["exit", "EXIT"]) == 0:
		_hint("⚠ A fase ainda não tem saída (Objetos interativos → Saída da fase).")
	_hint("Clique no Papai Noel marcado \"Início\" para mudar o ponto inicial.")


func _count(needles: Array) -> int:
	var n := 0
	for o in editor.level.objects:
		for needle: String in needles:
			if String(o["type"]).contains(needle):
				n += 1
				break
	return n


func _count_category(prefix: String) -> int:
	var n := 0
	for o in editor.level.objects:
		var e := editor.catalog.get_entry(o["type"])
		if e and e.category.begins_with(prefix):
			n += 1
	return n
