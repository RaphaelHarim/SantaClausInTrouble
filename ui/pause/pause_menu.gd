class_name PauseMenu
extends CanvasLayer
## Menu de pausa (Esc / Start). Funciona com mouse, teclado e controle.

signal resume_requested
signal restart_requested
signal quit_requested

var _root: Control
var _first_button: Button
var _quit_button: Button
## Texto do botão de saída ("Voltar ao menu", "Voltar ao editor"...).
var quit_text := "Voltar ao menu":
	set(v):
		quit_text = v
		if _quit_button:
			_quit_button.text = v


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func open() -> void:
	visible = true
	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_root, "modulate:a", 1.0, 0.15)
	_first_button.grab_focus()


func close() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and not _settings_open() and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		resume_requested.emit()


func _build() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.06, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	center.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 48)
	panel.add_child(row)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(420, 0)
	row.add_child(col)
	var title := Label.new()
	title.text = "Pausa"
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	col.add_child(_spacer(12))
	_first_button = _button(col, "Continuar", resume_requested.emit)
	_button(col, "Reiniciar fase", restart_requested.emit)
	_button(col, "Configurações", _open_settings)
	_quit_button = _button(col, quit_text, quit_requested.emit)

	var help := VBoxContainer.new()
	help.add_theme_constant_override("separation", 6)
	row.add_child(help)
	var htitle := Label.new()
	htitle.text = "Controles"
	htitle.add_theme_color_override("font_color", UiTheme.GOLD)
	help.add_child(htitle)
	for line: Array in [
		["Mover", "WASD / Setas • Analógico esq."],
		["Pular", "Espaço • A"],
		["Correr", "Shift • X / RT"],
		["Câmera", "Mouse / Q E • Analógico dir."],
		["Zoom", "Roda do mouse • LB / RB"],
		["Centralizar câmera", "C / Botão do meio • R3"],
		["Pausa", "Esc • Start"],
	]:
		var l := Label.new()
		l.theme_type_variation = &"HintLabel"
		l.text = "%s:  %s" % [line[0], line[1]]
		help.add_child(l)


func _settings_open() -> bool:
	for c in _root.get_children():
		if c is SettingsScreen:
			return true
	return false


func _open_settings() -> void:
	var s := SettingsScreen.new()
	s.closed.connect(func() -> void: _first_button.grab_focus())
	_root.add_child(s)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 64)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


static func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
