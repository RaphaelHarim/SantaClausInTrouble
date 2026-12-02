class_name OriginalResultScreen
extends CanvasLayer
## Tela de resultado no visual do original ("LEVEL COMPLETED"): moldura dourada
## de gui2.tga, fonte dourada e contagem animada dos pontos com score.wav,
## na mesma ordem do jogo de 2002: presentes, tempo restante, pontos da fase e
## total. Clique/tecla pula a contagem. Mesma interface do ResultScreen.

signal chosen(id: StringName)

const TITLE_COLOR := Color(0.78, 0.95, 0.35)
const LABEL_COLOR := Color(0.55, 0.85, 0.45)
const TICK := 0.05

var assets: OriginalAssets
var title := ""
## Linhas simples (sem contagem), como no ResultScreen.
var lines: PackedStringArray = []
var buttons: Array = []  # [[id, texto], ...]
var name_prompt := ""
var entered_name := ""
## Contagem da fase concluída: {presents, presents_total, present_value,
## seconds, second_value, previous_total}. Vazio = só as linhas.
var tally := {}

var _font: Font
var _name_edit: LineEdit
var _values := {}     # chave -> Label
var _details := {}    # chave -> Label
var _steps: Array = []
var _step := 0
var _t := 0.0
var _tick := 0.0
var _done := true
var _sound: AudioStreamPlayer
var _first: Control


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = OriginalFont.big_font(assets, UiTheme.get_theme().default_font) if assets else null
	var root := Control.new()
	root.theme = UiTheme.get_theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var frame := _frame()
	center.add_child(frame)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	frame.add_child(margin)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(980, 0)
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)
	var t := _gold(title.to_upper(), 64)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.modulate = TITLE_COLOR
	col.add_child(t)
	if tally.is_empty():
		for line in lines:
			var l := _gold(line, 44)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(l)
	else:
		_build_tally(col)
	if name_prompt != "":
		var np := Label.new()
		np.text = name_prompt
		np.add_theme_color_override("font_color", LABEL_COLOR)
		np.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(np)
		_name_edit = LineEdit.new()
		_name_edit.max_length = 20
		_name_edit.placeholder_text = "Seu nome"
		_name_edit.text = entered_name
		_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_edit.text_submitted.connect(func(_x: String) -> void: _choose(buttons[0][0]))
		col.add_child(_name_edit)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 60)
	col.add_child(row)
	for b: Array in buttons:
		var btn := Button.new()
		btn.text = String(b[1]).to_upper()
		btn.flat = true
		if _font:
			btn.add_theme_font_override("font", _font)
		btn.add_theme_font_size_override("font_size", 52)
		btn.add_theme_color_override("font_hover_color", Color(1, 0.45, 0.3))
		btn.add_theme_color_override("font_focus_color", Color(1, 0.45, 0.3))
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		btn.pressed.connect(_choose.bind(b[0]))
		row.add_child(btn)
		if _first == null:
			_first = btn
	if _name_edit:
		_first = _name_edit
	if _first:
		_first.call_deferred(&"grab_focus")
	_sound = AudioStreamPlayer.new()
	_sound.bus = &"SFX"
	add_child(_sound)
	if assets:
		var path := assets.get_sound_path(6)
		_sound.stream = assets.get_sound(path if path != "" else "sfx\\score.wav")
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Moldura dourada do original (gui2.tga, região 87×68 com bordas de 18/19 px).
func _frame() -> Control:
	var tex: Texture2D = assets.get_texture("gui2") if assets else null
	if tex == null:
		return PanelContainer.new()
	var n := NinePatchRect.new()
	n.texture = tex
	n.region_rect = Rect2(0, 0, 87, 68)
	n.patch_margin_left = 18
	n.patch_margin_right = 18
	n.patch_margin_top = 19
	n.patch_margin_bottom = 19
	n.draw_center = true
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	holder.add_child(n)
	n.show_behind_parent = true
	n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return holder


func _build_tally(col: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 2)
	col.add_child(grid)
	var p: int = tally.get("presents", 0)
	var s: int = tally.get("seconds", 0)
	var present_pts: int = tally.get("presents_points", p * int(tally.get("present_value", 0)))
	var pts := present_pts + s * int(tally.get("second_value", 0))
	var prev: int = tally.get("previous_total", 0)
	var rows: Array = []   # [chave, rótulo]
	_steps = []
	if tally.has("tiers"):
		# SC2/HD: uma linha por tipo (roxos, amarelos, coloridos), cada um com seu valor.
		for t in 3:
			var total: int = tally["tier_totals"][t]
			if total <= 0:
				continue
			var got: int = tally["tiers"][t]
			var val: int = tally["tier_values"][t]
			var key := "tier%d" % t
			rows.append([key, "Presentes %s:" % CampaignRules.TIER_NAMES[t]])
			rows.append([key + "_d", ""])
			_steps.append([key, 0, got, func(x: int) -> String: return "%d/%d%s" % [x, total, "  ✓" if x >= total else ""],
				key + "_d", "%d x %d = %d" % [got, val, got * val]])
	else:
		rows.append(["presents", "Presentes coletados:"])
		rows.append(["presents_d", ""])
		_steps.append(["presents", 0, p, func(x: int) -> String: return "%d/%d" % [x, tally.get("presents_total", p)],
			"presents_d", "%d x %d = %d" % [p, tally.get("present_value", 0), present_pts]])
	rows.append_array([["time", "Tempo restante:"], ["time_d", ""], ["points", "Pontos:"], ["total", "Total de pontos:"]])
	_steps.append_array([
		["time", 0, s, func(x: int) -> String: return "%d:%02d" % [x / 60, x % 60],
			"time_d", "%d s x %d = %d" % [s, tally.get("second_value", 0), s * int(tally.get("second_value", 0))]],
		["points", 0, pts, func(x: int) -> String: return str(x), "", ""],
		["total", prev, prev + pts, func(x: int) -> String: return str(x), "", ""],
	])
	for item: Array in rows:
		var key: String = item[0]
		var label := Label.new()
		label.text = item[1]
		label.add_theme_color_override("font_color", LABEL_COLOR)
		label.add_theme_font_size_override("font_size", 34 if key != "total" else 42)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(label)
		var v := _gold("", 46 if not key.ends_with("_d") else 36)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.custom_minimum_size = Vector2(420, 0)
		grid.add_child(v)
		if key.ends_with("_d"):
			_details[key] = v
		else:
			_values[key] = v
	if tally.has("level_time"):
		# Como no HD: tempo da fase e o melhor tempo já feito nela.
		var bt := Label.new()
		var used: float = tally["level_time"]
		var best: float = tally.get("best_time", used)
		bt.text = "Tempo da fase %s   ·   Melhor tempo %s%s" % [_clock(used), _clock(best),
			"  (novo recorde!)" if tally.get("new_best", false) else ""]
		bt.add_theme_color_override("font_color", LABEL_COLOR)
		bt.add_theme_font_size_override("font_size", 30)
		bt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(bt)
	for st: Array in _steps:
		(_values[st[0]] as Label).text = (st[3] as Callable).call(st[1])
	_done = false
	_step = 0
	_t = 0.0


static func _clock(sec: float) -> String:
	var t := int(sec)
	return "%d:%02d" % [t / 60, t % 60]


func _process(delta: float) -> void:
	if _done:
		return
	var st: Array = _steps[_step]
	var dur := 1.1
	_t += delta
	var f := clampf(_t / dur, 0.0, 1.0)
	var v := roundi(lerpf(st[1], st[2], f))
	(_values[st[0]] as Label).text = (st[3] as Callable).call(v)
	_tick -= delta
	if _tick <= 0.0 and f < 1.0 and st[2] != st[1]:
		_tick = TICK
		if _sound.stream:
			_sound.play()
	if f >= 1.0:
		if st[4] != "":
			(_details[st[4]] as Label).text = st[5]
		_step += 1
		_t = -0.25
		if _step >= _steps.size():
			_done = true


## Pula a contagem (mostra tudo).
func finish_tally() -> void:
	if _done:
		return
	for st: Array in _steps:
		(_values[st[0]] as Label).text = (st[3] as Callable).call(st[2])
		if st[4] != "":
			(_details[st[4]] as Label).text = st[5]
	_done = true


func _unhandled_input(event: InputEvent) -> void:
	if not _done and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed():
		finish_tally()
		get_viewport().set_input_as_handled()


func _gold(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	if _font:
		l.add_theme_font_override("font", _font)
	else:
		l.add_theme_color_override("font_color", UiTheme.GOLD)
	l.add_theme_font_size_override("font_size", size)
	return l


func _choose(id: StringName) -> void:
	if not _done:
		finish_tally()
	if _name_edit:
		entered_name = _name_edit.text
	chosen.emit(id)
	queue_free()
