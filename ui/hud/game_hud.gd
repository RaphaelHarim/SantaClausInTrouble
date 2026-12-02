class_name GameHud
extends CanvasLayer
## HUD discreto da partida: vidas, tempo, presentes, pontos e mensagens.

var rules: CampaignRules
var level_title := ""
## Arquivos do jogo original: com eles, o HUD usa o visual do original
## (fonte dourada, Papai Noel e presente dourados, "FASE N" embaixo).
var assets: OriginalAssets

var _original := false
## Fase mostrada embaixo à esquerda (fixa durante a fase; 0 = pelas regras).
var level_number := 0
var _level_label: Label
var _banner: Label

var _lives: Label
var _time: Label
var _presents: Label
var _score: Label
var _title: Label
var _message: Label
var _message_tween: Tween
## Contadores por tipo de presente (SC2: A, B e C = roxos, amarelos e
## coloridos, como na ajuda do Santa Claus in Trouble HD), empilhados no canto
## direito como no HD.
var _tier_row: VBoxContainer
var _tier_labels: Array[Label] = []
const TIER_COLORS := [Color(0.82, 0.5, 1.0), Color(1.0, 0.9, 0.3), Color(0.5, 1.0, 0.7)]


func _ready() -> void:
	layer = 20
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	var font := OriginalFont.big_font(assets, UiTheme.get_theme().default_font) if assets else null
	if font:
		_build_original(root, font)
		return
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


## Layout do original (conferido no vídeo da campanha): Papai Noel dourado e
## vidas no alto à esquerda, tempo no centro, presentes e o presente dourado à
## direita, "FASE N" embaixo à esquerda e o total de pontos embaixo à direita.
func _build_original(root: Control, font: Font) -> void:
	_original = true
	# Ícone de vidas do original: o Papai Noel dourado de maps\\joymania.dds.
	var joy := assets.get_texture("joymania")
	if joy:
		var at := AtlasTexture.new()
		at.atlas = joy
		at.region = Rect2(4, 144, 64, 91)
		var icon := TextureRect.new()
		icon.texture = at
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2(62, 88)
		icon.position = Vector2(26, 8)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(icon)
	_lives = _gold(root, font, 64, Control.PRESET_TOP_LEFT, Vector2(112, 22))
	_time = _gold(root, font, 64, Control.PRESET_CENTER_TOP, Vector2(0, 16))
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_presents = _gold(root, font, 64, Control.PRESET_TOP_RIGHT, Vector2(-112, 22))
	_presents.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var present_mesh := assets.get_mesh("gfx\\present.x")
	if present_mesh:
		var picon := ModelIcon.new()
		picon.mesh = present_mesh
		picon.material_override = ModelIcon.gold_material(assets.get_texture("extralive"))
		picon.icon_size = Vector2i(80, 80)
		picon.yaw_deg = 35.0
		picon.pitch_deg = -25.0
		root.add_child(picon)
		picon.anchor_left = 1.0
		picon.anchor_right = 1.0
		picon.offset_left = -100
		picon.offset_right = -20
		picon.offset_top = 12
		picon.offset_bottom = 92
	_level_label = _gold(root, font, 56, Control.PRESET_BOTTOM_LEFT, Vector2(24, -84))
	_score = _gold(root, font, 56, Control.PRESET_BOTTOM_RIGHT, Vector2(-24, -84))
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_message = _gold(root, font, 60, Control.PRESET_CENTER, Vector2(0, -160))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.modulate.a = 0.0
	_banner = _gold(root, font, 120, Control.PRESET_CENTER, Vector2(0, -60))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0


## Linha com os três tipos de presente embaixo do total, no canto direito.
func _build_tiers() -> void:
	var root := get_child(0) as Control
	_tier_row = VBoxContainer.new()
	_tier_row.add_theme_constant_override("separation", -2)
	_tier_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_tier_row)
	_tier_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_tier_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tier_row.offset_right = -24
	_tier_row.offset_top = 128 if _original else 118
	for t in 3:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 28)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.add_theme_color_override("font_color", TIER_COLORS[t])
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tier_row.add_child(l)
		_tier_labels.append(l)


func _gold(parent: Control, font: Font, size: int, preset: Control.LayoutPreset, offset: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("shadow_offset_x", 3)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.set_anchors_and_offsets_preset(preset)
	match preset:
		Control.PRESET_CENTER_TOP, Control.PRESET_CENTER:
			l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT:
			l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_:
			l.grow_horizontal = Control.GROW_DIRECTION_END
	if preset == Control.PRESET_BOTTOM_LEFT or preset == Control.PRESET_BOTTOM_RIGHT:
		l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	l.position += offset
	return l


## Título grande ao começar a fase ("FASE 1", como o "LEVEL 1" do original).
func show_banner(text: String, duration: float = 2.2) -> void:
	var target := _banner if _banner else _message
	target.text = text
	target.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(duration)
	tw.tween_property(target, "modulate:a", 0.0, 0.8)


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
	if rules.has_tiers():
		if _tier_row == null:
			_build_tiers()
		for t in 3:
			var done: bool = rules.tier_totals[t] > 0 and rules.tier_collected[t] >= rules.tier_totals[t]
			_tier_labels[t].text = "%s%d/%d %s" % ["✓ " if done else "", rules.tier_collected[t], rules.tier_totals[t], CampaignRules.TIER_NAMES[t]]
	var t := int(ceil(rules.get_time_left()))
	if _original:
		_lives.text = str(rules.lives)
		_time.text = "%d:%02d" % [t / 60, t % 60]
		_time.modulate = Color(1, 0.45, 0.4) if t <= 30 and t % 2 == 0 else Color.WHITE
		_presents.text = "%d/%d" % [rules.presents_collected, rules.presents_total]
		# Como no original: o total só muda ao concluir a fase.
		_score.text = str(rules.total_score)
		_level_label.text = "FASE %d" % (level_number if level_number > 0 else rules.current_level_number())
		return
	_lives.text = "Vidas  %d" % rules.lives
	_time.text = "%d:%02d" % [t / 60, t % 60]
	_time.add_theme_color_override("font_color", Color(1, 0.4, 0.35) if t <= 30 else UiTheme.CREAM)
	_presents.text = "Presentes  %d/%d" % [rules.presents_collected, rules.presents_total]
	_score.text = "Pontos  %d" % (rules.total_score + rules.presents_score())
