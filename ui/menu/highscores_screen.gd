class_name HighscoresScreen
extends Control
## Recordes das duas campanhas.

signal closed


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.92)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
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
	for game: int in [GameData.Game.SC1, GameData.Game.SC2]:
		var page := VBoxContainer.new()
		page.name = "Campanha 1" if game == GameData.Game.SC1 else "Campanha 2"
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
		var entries := Highscores.get_entries(GameData.GAME_IDS[game])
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
