class_name HighscoresScreen
extends Control
## Recordes das duas campanhas. Com os arquivos do jogo, usa o painel do
## original ("HIGHSCORES"): moldura dourada, ícone do jogo, lista numerada com
## o nome entre asteriscos e os pontos alinhados à direita.

signal closed

var _game := GameData.Game.SC1
var _list: Control
var _assets: OriginalAssets


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.55 if OriginalUi.assets() else 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_assets = OriginalUi.assets()
	if _assets and OriginalUi.font(_assets):
		_build_original(center)
	else:
		_build_modern(center)


func _build_original(center: CenterContainer) -> void:
	var frame := OriginalUi.frame(_assets, 60, 34)
	center.add_child(frame)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(900, 0)
	col.add_theme_constant_override("separation", 6)
	OriginalUi.frame_body(frame).add_child(col)
	var title := OriginalUi.title_row(_assets, "RECORDES", 64)
	col.add_child(title)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 50)
	col.add_child(tabs)
	for game: int in [GameData.Game.SC1, GameData.Game.SC2, GameData.CAMPAIGN_BOTH]:
		var b := OriginalUi.gold_button(_assets, "AS DUAS" if game == GameData.CAMPAIGN_BOTH else "CAMPANHA %d" % (game + 1), 38)
		b.pressed.connect(func() -> void:
			_game = game
			_fill_original())
		tabs.add_child(b)
	_list = GridContainer.new()
	(_list as GridContainer).columns = 3
	(_list as GridContainer).add_theme_constant_override("h_separation", 26)
	(_list as GridContainer).add_theme_constant_override("v_separation", -4)
	col.add_child(_list)
	_fill_original()
	var back := OriginalUi.gold_button(_assets, "VOLTAR", 48)
	back.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	back.pressed.connect(close)
	col.add_child(back)
	back.call_deferred(&"grab_focus")


func _fill_original() -> void:
	for c in _list.get_children():
		c.queue_free()
	var entries := Highscores.get_entries(GameData.CAMPAIGN_IDS[_game])
	if entries.is_empty():
		var l := OriginalUi.gold_label(_assets, "SEM RECORDES AINDA", 40)
		_list.add_child(l)
		_list.add_child(Control.new())
		_list.add_child(Control.new())
		return
	for i in entries.size():
		var e: Dictionary = entries[i]
		var n := OriginalUi.gold_label(_assets, str(i + 1), 44)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		n.custom_minimum_size = Vector2(56, 0)
		_list.add_child(n)
		var name_label := OriginalUi.gold_label(_assets, "*%s*" % String(e["name"]).to_upper(), 44)
		name_label.custom_minimum_size = Vector2(520, 0)
		name_label.tooltip_text = "%s · %s" % [CampaignRules.DIFFICULTY_NAMES[e["difficulty"]], e["date"]]
		_list.add_child(name_label)
		var pts := OriginalUi.gold_label(_assets, str(e["score"]), 44)
		pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pts.custom_minimum_size = Vector2(220, 0)
		# Pontos em verde, como no painel do original.
		pts.modulate = Color(0.6, 1.0, 0.55)
		_list.add_child(pts)


func _build_modern(center: CenterContainer) -> void:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(1000, 0)
	center.add_child(col)
	var title := Label.new()
	title.text = "Recordes"
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(0, 560)
	col.add_child(tabs)
	for game: int in [GameData.Game.SC1, GameData.Game.SC2, GameData.CAMPAIGN_BOTH]:
		var page := VBoxContainer.new()
		page.name = ["Campanha 1", "Campanha 2", "As duas aventuras"][game]
		tabs.add_child(page)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 40)
		page.add_child(grid)
		for h in ["#", "Nome", "Pontos", "Dificuldade", "Data"]:
			var l := Label.new()
			l.text = h
			l.add_theme_color_override("font_color", UiTheme.GOLD)
			grid.add_child(l)
		var entries := Highscores.get_entries(GameData.CAMPAIGN_IDS[game])
		for i in entries.size():
			var e: Dictionary = entries[i]
			for v in [str(i + 1), e["name"], str(e["score"]), CampaignRules.DIFFICULTY_NAMES[e["difficulty"]], e["date"]]:
				var l := Label.new()
				l.text = v
				grid.add_child(l)
		if entries.is_empty():
			var l := Label.new()
			l.theme_type_variation = &"HintLabel"
			l.text = "Nenhum recorde ainda. Termine uma campanha para entrar aqui!"
			page.add_child(l)
	var back := Button.new()
	back.text = "Voltar"
	back.pressed.connect(close)
	col.add_child(back)
	back.call_deferred(&"grab_focus")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()
