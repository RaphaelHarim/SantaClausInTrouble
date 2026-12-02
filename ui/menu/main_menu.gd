class_name MainMenu
extends Node
## Menu principal animado. Ao fundo: a cena de menu do próprio SC1
## (levels\100.dat), com o Papai Noel original e a câmera balançando como no
## original (ReverseSanta: 77,5° ± 22,5°). Sem os arquivos do jogo, usa a
## fase protótipo do projeto.

signal campaign_requested(game: int, difficulty: int)
signal custom_levels_requested
signal editor_requested
signal files_requested
signal quit_requested

const PROTOTYPE := "res://levels/prototype/rooftops_prototype.tscn"

## {"sc1": OriginalAssets, ...} — definido por quem cria o menu.
var assets: Dictionary = {}

var _background: Node3D
var _camera: Camera3D
var _focus: Vector3
var _time := 0.0
var _ui: Control
var _menu: VBoxContainer
var _difficulty_panel: ColorRect
var _pending_game := -1
var _message: AcceptDialog
var _overlay: Control
var _music: AudioStreamPlayer
var _santa: Node3D
## Jogo cuja cena de menu está ao fundo (música vem dele).
var _menu_assets: OriginalAssets
var _ground_tries := 0


func _ready() -> void:
	_build_background()
	_build_ui()


func _build_background() -> void:
	_background = Node3D.new()
	_background.name = "Background"
	add_child(_background)
	# Cena de menu do SC1 (100.dat); sem ela, a do SC2 (100.lvl).
	var scene_assets: OriginalAssets = null
	var level: Level = null
	for pair: Array in [["sc1", "levels\\100.dat"], ["sc2", "levels\\100.lvl"]]:
		var a: OriginalAssets = assets.get(pair[0])
		if a and a.archive.has_file(pair[1]):
			level = OriginalLevelBuilder.build(a, pair[1])
			if level:
				scene_assets = a
				break
	if level == null:
		level = (load(PROTOTYPE) as PackedScene).instantiate()
	# A fase fica ativa (elevadores, inimigos e presentes animados ao fundo).
	# Desativá-la tiraria as colisões do espaço físico.
	_background.add_child(level)
	var spawn := level.get_spawn_transform()
	_santa = level.player_visual if level.player_visual else SantaVisual.new()
	_background.add_child(_santa)
	_santa.position = spawn.origin
	_santa.basis = spawn.basis
	_ground_tries = 10
	_focus = spawn.origin + Vector3(0, 0.8, 0)
	_camera = Camera3D.new()
	_camera.fov = 55
	_camera.far = 2000
	_background.add_child(_camera)
	_camera.current = true
	var snow := Snowfall.new()
	snow.follow_target = _camera
	_background.add_child(snow)
	_menu_assets = scene_assets
	if scene_assets:
		_music = AudioStreamPlayer.new()
		_music.bus = &"Music"
		add_child(_music)


func _physics_process(_delta: float) -> void:
	if _ground_tries <= 0:
		return
	# Assenta o Papai Noel no chão logo abaixo do ponto de início (tenta por
	# alguns quadros: os corpos recém-criados entram no espaço físico no passo seguinte).
	_ground_tries -= 1
	var from := _santa.global_position + Vector3.UP * 2.0
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 30.0)
	var hit := _background.get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		_ground_tries = 0
		_santa.global_position.y = (hit["position"] as Vector3).y
		_focus.y = _santa.global_position.y + 1.0


func _process(delta: float) -> void:
	_time += delta
	var yaw := deg_to_rad(77.5) + sin(_time * 0.35) * deg_to_rad(22.5)
	var offset := Vector3(sin(yaw), 0.0, cos(yaw)) * 6.5 + Vector3(0, 2.2, 0)
	_camera.position = _focus + offset
	_camera.look_at(_focus + Vector3(0, 0.3, 0))
	if _santa.has_method(&"animate"):
		_santa.call(&"animate", delta, 0.0, 1.0, 0.0, true, false)
	if _music and _music.stream == null:
		var stream: AudioStream = _menu_assets.get_music()
		if stream:
			_music.stream = stream
			_music.play()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	_ui = Control.new()
	_ui.theme = UiTheme.get_theme()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_ui)
	var font := OriginalFont.big_font(_menu_assets, UiTheme.get_theme().default_font) if _menu_assets else null
	if font and _menu_assets.get_texture("sc"):
		_build_original_ui(font)
		return
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.09, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 720
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	col.offset_left = 80
	col.offset_right = 680
	col.offset_top = 70
	col.offset_bottom = -40
	col.add_theme_constant_override("separation", 12)
	_ui.add_child(col)
	var title := Label.new()
	title.text = "Santa Claus\nin Trouble"
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 76)
	title.add_theme_constant_override("line_spacing", -12)
	col.add_child(title)
	var sub := Label.new()
	sub.text = "Reimagined — as duas aventuras e o editor de fases"
	sub.theme_type_variation = &"HintLabel"
	sub.add_theme_font_size_override("font_size", 24)
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	col.add_child(gap)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 10)
	col.add_child(_menu)
	var delay := 0.0
	for e: Array in _entries():
		var b := Button.new()
		b.text = e[0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 56)
		b.pressed.connect(e[2])
		_menu.add_child(b)
		b.modulate.a = 0.0
		var tw := b.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(b, "modulate:a", 1.0, 0.35)
		delay += 0.05
	(_menu.get_child(0) as Button).call_deferred(&"grab_focus")
	_build_difficulty_panel()
	_message = AcceptDialog.new()
	_message.title = "Santa Claus in Trouble"
	_ui.add_child(_message)


## Itens do menu: [texto moderno, texto no estilo do original, ação].
func _entries() -> Array:
	return [
		["Santa Claus in Trouble — Campanha original", "CAMPANHA ORIGINAL", _on_campaign.bind(GameData.Game.SC1)],
		["Santa Claus in Trouble 2 — Segunda aventura", "SEGUNDA AVENTURA", _on_campaign.bind(GameData.Game.SC2)],
		["As duas aventuras — campanha completa (1 + 2)", "AS DUAS AVENTURAS", _on_campaign.bind(GameData.CAMPAIGN_BOTH)],
		["Fases personalizadas", "FASES PERSONALIZADAS", custom_levels_requested.emit],
		["Editor de fases", "EDITOR DE FASES", editor_requested.emit],
		["Recordes", "RECORDES", _show_overlay.bind("scores")],
		["Configurações", "AJUSTES", _show_overlay.bind("settings")],
		["Arquivos dos jogos", "ARQUIVOS DOS JOGOS", files_requested.emit],
		["Créditos", "CRÉDITOS", _show_overlay.bind("credits")],
		["Sair", "SAIR", quit_requested.emit],
	]


## Visual do menu do jogo original (vídeo da campanha): faixa "CDV FunLine" no
## alto, logo do jogo, opções na fonte dourada embaixo à esquerda (laranja ao
## passar o mouse) e logo da Joymania no canto. Tudo lido da cópia do jogador.
func _build_original_ui(font: Font) -> void:
	var sc := _menu_assets.get_texture("sc")
	var bar := ColorRect.new()
	bar.color = Color(0.04, 0.04, 0.05)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = 66
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(bar)
	var funline := _atlas(sc, Rect2(0, 0, 418, 42), Vector2(627, 63))
	funline.position = Vector2(0, 2)
	_ui.add_child(funline)
	var cdv := _atlas(sc, Rect2(300, 44, 118, 44), Vector2(177, 66))
	_ui.add_child(cdv)
	cdv.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	cdv.offset_left = -197
	cdv.offset_right = -20
	cdv.offset_bottom = 66
	var logo := _atlas(sc, Rect2(0, 90, 458, 166), Vector2(596, 216))
	logo.position = Vector2(24, 80)
	_ui.add_child(logo)
	var sub := Label.new()
	sub.text = "Reimagined"
	sub.add_theme_font_override("font", font)
	sub.add_theme_font_size_override("font_size", 34)
	sub.position = Vector2(372, 286)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(sub)
	var joy_tex := _menu_assets.get_texture("joymania")
	if joy_tex:
		var joy := _atlas(joy_tex, Rect2(4, 6, 248, 58), Vector2(248, 58))
		_ui.add_child(joy)
		joy.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		joy.offset_left = -268
		joy.offset_top = -78
		joy.offset_right = -20
		joy.offset_bottom = -20
	var copy := Label.new()
	copy.text = "Jogo original (c) 2002 CDV Software Entertainment AG / Joymania Development"
	copy.add_theme_font_size_override("font_size", 18)
	copy.add_theme_color_override("font_color", Color(0.8, 0.8, 0.85, 0.8))
	_ui.add_child(copy)
	copy.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	copy.offset_left = 24
	copy.offset_top = -34
	copy.grow_vertical = Control.GROW_DIRECTION_BEGIN
	OriginalCursor.apply(_menu_assets)
	OriginalUi.apply_window_icon(_menu_assets)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", -6)
	_ui.add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_menu.offset_left = 28
	_menu.offset_bottom = -52
	_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var delay := 0.0
	for e: Array in _entries():
		var b := Button.new()
		b.text = e[1]
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 42)
		for state in ["font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]:
			b.add_theme_color_override(state, Color(1.0, 0.42, 0.25))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(e[2])
		_menu.add_child(b)
		b.modulate.a = 0.0
		var tw := b.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(b, "modulate:a", 1.0, 0.35)
		delay += 0.05
	(_menu.get_child(0) as Button).call_deferred(&"grab_focus")
	_build_difficulty_panel()
	_message = AcceptDialog.new()
	_message.title = "Santa Claus in Trouble"
	_ui.add_child(_message)


static func _atlas(tex: Texture2D, region: Rect2, size: Vector2) -> TextureRect:
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = region
	var r := TextureRect.new()
	r.texture = at
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = size
	r.custom_minimum_size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _build_difficulty_panel() -> void:
	_difficulty_panel = ColorRect.new()
	_difficulty_panel.color = Color(0.01, 0.02, 0.06, 0.6)
	_difficulty_panel.visible = false
	_ui.add_child(_difficulty_panel)
	_difficulty_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_difficulty_panel.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.name = "Options"
	v.custom_minimum_size = Vector2(620, 0)
	panel.add_child(v)
	var t := Label.new()
	t.text = "Escolha a dificuldade"
	t.add_theme_color_override("font_color", UiTheme.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var desc := ["4 vidas · 10 min · pulo triplo", "3 vidas · 7 min", "2 vidas · sem savepoints · bolas de neve · todos os presentes", "1 vida · pulo no ar custa 5 s"]
	for i in CampaignRules.DIFFICULTY_NAMES.size():
		var b := Button.new()
		b.text = "%s — %s" % [CampaignRules.DIFFICULTY_NAMES[i], desc[i]]
		b.pressed.connect(func() -> void:
			_difficulty_panel.visible = false
			campaign_requested.emit(_pending_game, i))
		v.add_child(b)
	var back := Button.new()
	back.text = "Voltar"
	back.pressed.connect(func() -> void:
		_difficulty_panel.visible = false
		(_menu.get_child(0) as Button).grab_focus())
	v.add_child(back)


func _on_campaign(game: int) -> void:
	var games := [GameData.Game.SC1, GameData.Game.SC2] if game == GameData.CAMPAIGN_BOTH else [game]
	for g: int in games:
		var id: String = GameData.GAME_IDS[g]
		if not assets.has(id):
			_message.dialog_text = "%s precisa dos arquivos da sua cópia de %s.\nAbra \"Arquivos dos jogos\" e selecione o xmas.xpk." % [
				GameData.CAMPAIGN_TITLES[game], GameData.GAME_TITLES[g]]
			_message.popup_centered()
			return
		if Main.campaign_level_list(assets[id]).is_empty():
			_message.dialog_text = "Nenhuma fase jogável foi encontrada nos arquivos de %s." % GameData.GAME_TITLES[g]
			_message.popup_centered()
			return
	_pending_game = game
	_difficulty_panel.visible = true
	var options := _difficulty_panel.find_child("Options", true, false)
	(options.get_child(2) as Button).grab_focus()


func _show_overlay(kind: String) -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	match kind:
		"settings":
			var s := SettingsScreen.new()
			s.closed.connect(_overlay_closed)
			_overlay = s
		"credits":
			var c := CreditsScreen.new()
			c.closed.connect(_overlay_closed)
			_overlay = c
		"scores":
			var h := HighscoresScreen.new()
			h.closed.connect(_overlay_closed)
			_overlay = h
	_ui.add_child(_overlay)


func _unhandled_input(event: InputEvent) -> void:
	if _difficulty_panel.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_difficulty_panel.visible = false
		(_menu.get_child(0) as Button).grab_focus()


func _overlay_closed() -> void:
	_overlay = null
	(_menu.get_child(0) as Button).grab_focus()
