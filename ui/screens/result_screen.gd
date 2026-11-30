class_name ResultScreen
extends CanvasLayer
## Painel modal de resultado (fase concluída, fim de jogo, campanha concluída).
## Cada botão emite chosen(id).

signal chosen(id: StringName)

var title := ""
var lines: PackedStringArray = []
var buttons: Array = []  # [[id, texto], ...]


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
	var first: Button
	for b: Array in buttons:
		var btn := Button.new()
		btn.text = b[1]
		btn.custom_minimum_size = Vector2(0, 60)
		btn.pressed.connect(_choose.bind(b[0]))
		col.add_child(btn)
		if first == null:
			first = btn
	if first:
		first.call_deferred(&"grab_focus")
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _choose(id: StringName) -> void:
	chosen.emit(id)
	queue_free()
