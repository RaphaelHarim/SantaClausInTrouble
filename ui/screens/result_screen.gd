class_name ResultScreen
extends CanvasLayer
## Painel modal de resultado (fase concluída, fim de jogo, campanha concluída).
## Cada botão emite chosen(id).

signal chosen(id: StringName)

var title := ""
var lines: PackedStringArray = []
var buttons: Array = []  # [[id, texto], ...]
## Se não vazio, mostra um campo para o nome do jogador (novo recorde).
var name_prompt := ""
## Nome digitado (lido por quem ouve chosen).
var entered_name := ""
var _name_edit: LineEdit


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.theme = UiTheme.get_theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.06, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(560, 0)
	panel.add_child(col)
	var t := Label.new()
	t.text = title
	t.theme_type_variation = &"TitleLabel"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	for line in lines:
		var l := Label.new()
		l.text = line
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	if name_prompt != "":
		var np := Label.new()
		np.text = name_prompt
		np.add_theme_color_override("font_color", UiTheme.GOLD)
		np.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(np)
		_name_edit = LineEdit.new()
		_name_edit.max_length = 20
		_name_edit.placeholder_text = "Seu nome"
		_name_edit.text = entered_name
		_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(_name_edit)
	var first: Control
	for b: Array in buttons:
		var btn := Button.new()
		btn.text = b[1]
		btn.custom_minimum_size = Vector2(0, 60)
		btn.pressed.connect(_choose.bind(b[0]))
		col.add_child(btn)
		if first == null:
			first = btn
	if _name_edit:
		_name_edit.text_submitted.connect(func(_t: String) -> void: _choose(buttons[0][0]))
		first = _name_edit
	if first:
		first.call_deferred(&"grab_focus")
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _choose(id: StringName) -> void:
	if _name_edit:
		entered_name = _name_edit.text
	chosen.emit(id)
	queue_free()
