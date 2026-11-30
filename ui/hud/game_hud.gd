class_name GameHud
extends CanvasLayer
## HUD discreto da partida: vidas, tempo, presentes, pontos e mensagens.

var rules: CampaignRules
var level_title := ""

var _lives: Label
var _time: Label
var _presents: Label
var _score: Label
var _title: Label
var _message: Label
var _message_tween: Tween


func _ready() -> void:
	layer = 20
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	_lives = _label(root, Control.PRESET_TOP_LEFT, Vector2(32, 24), 40)
	_time = _label(root, Control.PRESET_CENTER_TOP, Vector2(0, 24), 44)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_presents = _label(root, Control.PRESET_TOP_RIGHT, Vector2(-32, 24), 40)
	_presents.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score = _label(root, Control.PRESET_TOP_RIGHT, Vector2(-32, 76), 30)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_title = _label(root, Control.PRESET_BOTTOM_LEFT, Vector2(32, -56), 24)
	_title.text = level_title
	_message = _label(root, Control.PRESET_CENTER, Vector2(0, -120), 46)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_color_override("font_color", UiTheme.GOLD)
	_message.modulate.a = 0.0


func _label(parent: Control, preset: Control.LayoutPreset, offset: Vector2, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.1, 0.9))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.set_anchors_and_offsets_preset(preset)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER_TOP or preset == Control.PRESET_CENTER else (Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_TOP_RIGHT else Control.GROW_DIRECTION_END)
	l.position += offset
	return l


func show_message(text: String, duration: float = 2.5) -> void:
	_message.text = text
	if _message_tween and _message_tween.is_valid():
		_message_tween.kill()
	_message.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(duration)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.5)


func _process(_delta: float) -> void:
	if rules == null:
		visible = false
		return
	var t := int(ceil(rules.get_time_left()))
	_lives.text = "Vidas  %d" % rules.lives
	_time.text = "%d:%02d" % [t / 60, t % 60]
	_time.add_theme_color_override("font_color", Color(1, 0.4, 0.35) if t <= 30 else UiTheme.CREAM)
	_presents.text = "Presentes  %d/%d" % [rules.presents_collected, rules.presents_total]
	_score.text = "Pontos  %d" % (rules.total_score + rules.presents_collected * CampaignRules.POINTS_PER_PRESENT)
