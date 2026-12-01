class_name SettingsScreen
extends Control
## Configurações: áudio, vídeo, câmera e remapeamento de teclas/controle.
## Alterações são aplicadas na hora e salvas ao fechar.

signal closed

const ACTION_LABELS := {
	&"move_forward": "Andar para frente", &"move_back": "Andar para trás",
	&"move_left": "Andar para a esquerda", &"move_right": "Andar para a direita",
	&"jump": "Pular", &"run": "Correr", &"interact": "Interagir",
	&"camera_left": "Girar câmera ←", &"camera_right": "Girar câmera →",
	&"camera_zoom_in": "Aproximar câmera", &"camera_zoom_out": "Afastar câmera",
	&"camera_reset": "Recentralizar câmera", &"pause": "Pausa",
}
const PAD_BUTTONS := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_DPAD_UP: "D-pad ↑", JOY_BUTTON_DPAD_DOWN: "D-pad ↓", JOY_BUTTON_DPAD_LEFT: "D-pad ←", JOY_BUTTON_DPAD_RIGHT: "D-pad →",
}
const PAD_AXES := {
	JOY_AXIS_LEFT_X: "Analógico esq. X", JOY_AXIS_LEFT_Y: "Analógico esq. Y", JOY_AXIS_RIGHT_X: "Analógico dir. X",
	JOY_AXIS_RIGHT_Y: "Analógico dir. Y", JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT",
}

var _waiting_action: StringName = &""
var _waiting_pad := false
var _wait_label: Label
var _bind_list: VBoxContainer
var _tabs: TabContainer
## Arquivos do jogo para o visual do original (null = visual do projeto).
var _original: OriginalAssets


func _ready() -> void:
	theme = UiTheme.get_theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(1100, 760)
	# Com os arquivos do jogo: painel do original (moldura dourada, ícone do
	# jogo e título na fonte dourada), como a tela "Options" de 2002.
	_original = OriginalUi.assets()
	if _original and OriginalUi.font(_original):
		dim.color.a = 0.6
		var frame := OriginalUi.frame(_original, 52, 30)
		center.add_child(frame)
		OriginalUi.frame_body(frame).add_child(col)
		col.add_child(OriginalUi.title_row(_original, "AJUSTES", 60))
	else:
		_original = null
		center.add_child(col)
		var title := Label.new()
		title.text = "Configurações"
		title.theme_type_variation = &"TitleLabel"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(title)
	_tabs = TabContainer.new()
	if _original:
		_tabs.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_tabs)
	_build_audio()
	_build_video()
	_build_camera()
	_build_controls()
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(bottom)
	var reset := OriginalUi.gold_button(_original, "RESTAURAR", 42) if _original else Button.new()
	if not _original:
		reset.text = "Restaurar padrões"
	reset.tooltip_text = "Restaurar padrões"
	reset.pressed.connect(_on_reset)
	bottom.add_child(reset)
	var back := OriginalUi.gold_button(_original, "VOLTAR", 42) if _original else Button.new()
	if not _original:
		back.text = "Voltar"
	back.pressed.connect(close)
	bottom.add_child(back)
	back.call_deferred(&"grab_focus")


func close() -> void:
	GameSettings.save_settings()
	InputConfig.save_bindings()
	closed.emit()
	queue_free()


func _page(name: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	return v


func _row(parent: Control, label: String, control: Control) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(380, 0)
	h.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)
	parent.add_child(h)


func _slider(parent: Control, label: String, value: float, min_v: float, max_v: float, step: float, on_change: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(0, 32)
	s.value_changed.connect(func(v: float) -> void:
		on_change.call(v)
		GameSettings.apply())
	_row(parent, label, s)
	return s


func _check(parent: Control, label: String, value: bool, on_change: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = "Ativado"
	c.button_pressed = value
	c.toggled.connect(func(on: bool) -> void:
		on_change.call(on)
		GameSettings.apply())
	_row(parent, label, c)
	return c


func _options(parent: Control, label: String, items: PackedStringArray, selected: int, on_change: Callable) -> OptionButton:
	var o := OptionButton.new()
	for i in items:
		o.add_item(i)
	o.selected = selected
	o.item_selected.connect(func(i: int) -> void:
		on_change.call(i)
		GameSettings.apply())
	_row(parent, label, o)
	return o


func _build_audio() -> void:
	var p := _page("Áudio")
	_slider(p, "Volume geral", GameSettings.master_volume, 0, 1, 0.05, func(v: float) -> void: GameSettings.master_volume = v)
	_slider(p, "Música", GameSettings.music_volume, 0, 1, 0.05, func(v: float) -> void: GameSettings.music_volume = v)
	_slider(p, "Efeitos sonoros", GameSettings.sfx_volume, 0, 1, 0.05, func(v: float) -> void: GameSettings.sfx_volume = v)


func _build_video() -> void:
	var p := _page("Vídeo")
	_check(p, "Tela cheia", GameSettings.fullscreen, func(on: bool) -> void: GameSettings.fullscreen = on)
	var res: PackedStringArray = []
	for r in GameSettings.RESOLUTIONS:
		res.append("%d × %d" % [r.x, r.y])
	_options(p, "Resolução (modo janela)", res, GameSettings.resolution, func(i: int) -> void: GameSettings.resolution = i)
	_options(p, "Qualidade gráfica", GameSettings.QUALITY_NAMES, GameSettings.quality, func(i: int) -> void: GameSettings.quality = i)
	_check(p, "Sincronização vertical (VSync)", GameSettings.vsync, func(on: bool) -> void: GameSettings.vsync = on)
	var hint := Label.new()
	hint.theme_type_variation = &"HintLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Baixa: sem sombras, SSAO e brilho, resolução 3D a 75%. Média: sombras e brilho. Alta: tudo ativado."
	p.add_child(hint)


func _build_camera() -> void:
	var p := _page("Câmera")
	_slider(p, "Sensibilidade do mouse", GameSettings.mouse_sensitivity, 0.02, 1.0, 0.01, func(v: float) -> void: GameSettings.mouse_sensitivity = v)
	_slider(p, "Sensibilidade do analógico", GameSettings.stick_sensitivity, 0.5, 8.0, 0.1, func(v: float) -> void: GameSettings.stick_sensitivity = v)
	_check(p, "Inverter eixo horizontal", GameSettings.invert_camera_x, func(on: bool) -> void: GameSettings.invert_camera_x = on)
	_check(p, "Inverter eixo vertical", GameSettings.invert_camera_y, func(on: bool) -> void: GameSettings.invert_camera_y = on)
	_check(p, "Câmera automática atrás do Papai Noel", GameSettings.auto_camera, func(on: bool) -> void: GameSettings.auto_camera = on)
	_check(p, "Controles e câmera clássicos nas fases originais (como no jogo de 2002)", GameSettings.classic_controls,
		func(on: bool) -> void: GameSettings.classic_controls = on)


func _build_controls() -> void:
	var p := _page("Controles")
	_wait_label = Label.new()
	_wait_label.add_theme_color_override("font_color", UiTheme.GOLD)
	p.add_child(_wait_label)
	_bind_list = VBoxContainer.new()
	p.add_child(_bind_list)
	_fill_bindings()


func _fill_bindings() -> void:
	for c in _bind_list.get_children():
		c.queue_free()
	for action: StringName in ACTION_LABELS:
		var h := HBoxContainer.new()
		var l := Label.new()
		l.text = ACTION_LABELS[action]
		l.custom_minimum_size = Vector2(380, 0)
		h.add_child(l)
		var key_btn := Button.new()
		key_btn.text = describe(_first_event(action, false))
		key_btn.custom_minimum_size = Vector2(300, 0)
		key_btn.pressed.connect(_start_wait.bind(action, false))
		h.add_child(key_btn)
		var pad_btn := Button.new()
		pad_btn.text = describe(_first_event(action, true))
		pad_btn.custom_minimum_size = Vector2(300, 0)
		pad_btn.pressed.connect(_start_wait.bind(action, true))
		h.add_child(pad_btn)
		_bind_list.add_child(h)
	_wait_label.text = "Clique em uma tecla/botão para trocar. Esc cancela."


func _first_event(action: StringName, pad: bool) -> InputEvent:
	for e in InputMap.action_get_events(action):
		var is_pad := e is InputEventJoypadButton or e is InputEventJoypadMotion
		if is_pad == pad:
			return e
	return null


func _event_index(action: StringName, pad: bool) -> int:
	var events := InputMap.action_get_events(action)
	for i in events.size():
		var is_pad := events[i] is InputEventJoypadButton or events[i] is InputEventJoypadMotion
		if is_pad == pad:
			return i
	return -1


func _start_wait(action: StringName, pad: bool) -> void:
	_waiting_action = action
	_waiting_pad = pad
	_wait_label.text = "Pressione %s para \"%s\"… (Esc cancela)" % ["um botão do controle" if pad else "uma tecla", ACTION_LABELS[action]]


func _input(event: InputEvent) -> void:
	if _waiting_action == &"" or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		_waiting_action = &""
		_fill_bindings()
		get_viewport().set_input_as_handled()
		return
	var ok := false
	if _waiting_pad:
		ok = event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.6)
	else:
		ok = event is InputEventKey or event is InputEventMouseButton
	if not ok:
		return
	var clean := InputConfig.event_from_dict(InputConfig.dict_from_event(event))
	InputConfig.rebind(_waiting_action, clean, _event_index(_waiting_action, _waiting_pad))
	_waiting_action = &""
	get_viewport().set_input_as_handled()
	_fill_bindings()


static func describe(e: InputEvent) -> String:
	if e == null:
		return "—"
	if e is InputEventKey:
		var k := e as InputEventKey
		var code := k.keycode
		if k.physical_keycode != KEY_NONE:
			# Mostra a tecla no layout do teclado do jogador (quando suportado).
			code = k.physical_keycode if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_keycode_from_physical(k.physical_keycode)
		return OS.get_keycode_string(code)
	if e is InputEventMouseButton:
		var b := (e as InputEventMouseButton).button_index
		return {MOUSE_BUTTON_LEFT: "Mouse esquerdo", MOUSE_BUTTON_RIGHT: "Mouse direito", MOUSE_BUTTON_MIDDLE: "Mouse meio",
			MOUSE_BUTTON_WHEEL_UP: "Roda ↑", MOUSE_BUTTON_WHEEL_DOWN: "Roda ↓"}.get(b, "Mouse %d" % b)
	if e is InputEventJoypadButton:
		return PAD_BUTTONS.get((e as InputEventJoypadButton).button_index, "Botão %d" % (e as InputEventJoypadButton).button_index)
	if e is InputEventJoypadMotion:
		var m := e as InputEventJoypadMotion
		return "%s %s" % [PAD_AXES.get(m.axis, "Eixo %d" % m.axis), "+" if m.axis_value > 0 else "−"]
	return e.as_text()


func _on_reset() -> void:
	GameSettings.reset_to_defaults()
	GameSettings.apply()
	InputConfig.reset_to_defaults()
	var parent := get_parent()
	var fresh := SettingsScreen.new()
	fresh.closed.connect(func() -> void: closed.emit())
	queue_free()
	parent.add_child(fresh)
