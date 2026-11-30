class_name Launcher
extends Control
## Tela inicial: configura os arquivos dos jogos originais (xmas.xpk da cópia
## do jogador) e inicia fases. Será substituída pelo menu definitivo na Etapa H,
## reaproveitando estas mesmas ações.

signal play_original_requested(game: int, level_file: String)
signal campaign_requested(game: int, difficulty: int)
signal play_prototype_requested
signal custom_levels_requested
signal quit_requested

var _rows := {}  # game -> {status, levels, play, inventory, remove, campaign, difficulty}
var _file_dialog: FileDialog
var _pending_game := -1
var _message: AcceptDialog
var _inventory: AcceptDialog
var _inventory_text: TextEdit


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	GameData.data_changed.connect(func(_g: int) -> void: refresh())
	refresh()


func refresh() -> void:
	for game: int in _rows:
		var row: Dictionary = _rows[game]
		var available := GameData.is_available(game)
		var status: Label = row["status"]
		var levels: OptionButton = row["levels"]
		var source: int = GameData.get_source(game)
		if available:
			status.text = "Arquivo (%s): %s" % [GameData.SOURCE_NAMES[source], GameData.get_game_path(game)]
		else:
			status.text = "Arquivos do jogo não configurados. Escolha o xmas.xpk ou copie o jogo para a pasta do jogo original."
		levels.clear()
		if available:
			var archive := GameData.get_archive(game)
			for f in archive.list_files("levels"):
				if f.get_extension().to_lower() in ["dat", "lvl"]:
					levels.add_item("Fase %s" % f.get_file().get_basename())
					levels.set_item_metadata(levels.item_count - 1, f)
		for key in ["levels", "play", "inventory", "campaign", "difficulty"]:
			(row[key] as Control).set("disabled", not available)
		# "Remover" só desfaz uma escolha manual; os encontrados automaticamente voltam sozinhos.
		(row["remove"] as Button).disabled = source != GameData.Source.MANUAL


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.1)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(1200, 0)
	col.add_theme_constant_override("separation", 18)
	center.add_child(col)

	var title := Label.new()
	title.text = "Santa Claus in Trouble — Reimagined"
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var hint := Label.new()
	hint.theme_type_variation = &"HintLabel"
	hint.text = "Indique o xmas.xpk da sua cópia de cada jogo. Os arquivos são lidos direto dela e nunca copiados."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)

	for game: int in [GameData.Game.SC1, GameData.Game.SC2]:
		col.add_child(_game_panel(game))

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(bottom)
	var custom := Button.new()
	custom.text = "Fases personalizadas e editor"
	custom.add_theme_color_override("font_color", UiTheme.GOLD)
	custom.pressed.connect(custom_levels_requested.emit)
	bottom.add_child(custom)
	var proto := Button.new()
	proto.text = "Fase protótipo"
	proto.pressed.connect(play_prototype_requested.emit)
	bottom.add_child(proto)
	var quit := Button.new()
	quit.text = "Voltar ao menu"
	quit.pressed.connect(quit_requested.emit)
	bottom.add_child(quit)
	custom.call_deferred(&"grab_focus")

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.use_native_dialog = true
	_file_dialog.filters = PackedStringArray(["*.xpk ; Arquivo de dados do jogo"])
	_file_dialog.title = "Selecione o xmas.xpk"
	_file_dialog.file_selected.connect(_on_file_selected)
	add_child(_file_dialog)

	_message = AcceptDialog.new()
	_message.title = "Aviso"
	add_child(_message)

	_inventory = AcceptDialog.new()
	_inventory.title = "Inventário de recursos"
	_inventory.size = Vector2i(900, 700)
	_inventory_text = TextEdit.new()
	_inventory_text.editable = false
	_inventory_text.custom_minimum_size = Vector2(860, 600)
	_inventory.add_child(_inventory_text)
	_inventory.add_button("Copiar", true, "copy")
	_inventory.custom_action.connect(func(_a: StringName) -> void: DisplayServer.clipboard_set(_inventory_text.text))
	add_child(_inventory)


func _game_panel(game: int) -> Control:
	var panel := PanelContainer.new()
	var v := VBoxContainer.new()
	panel.add_child(v)
	var name := Label.new()
	name.text = GameData.GAME_TITLES[game]
	name.add_theme_color_override("font_color", UiTheme.GOLD)
	v.add_child(name)
	var status := Label.new()
	status.theme_type_variation = &"HintLabel"
	status.clip_text = true
	v.add_child(status)
	var c := HBoxContainer.new()
	v.add_child(c)
	var campaign := Button.new()
	campaign.text = "Jogar campanha"
	campaign.pressed.connect(_on_campaign.bind(game))
	c.add_child(campaign)
	var diff := OptionButton.new()
	for d in CampaignRules.DIFFICULTY_NAMES:
		diff.add_item(d)
	diff.selected = CampaignRules.Difficulty.NORMAL
	diff.tooltip_text = "Fácil: 4 vidas, 10 min, pulo triplo · Normal: 3 vidas, 7 min · Difícil: 2 vidas, sem savepoints, bolas de neve, todos os presentes · Muito difícil: 1 vida, pulo no ar custa 5 s"
	c.add_child(diff)
	var h := HBoxContainer.new()
	v.add_child(h)
	var choose := Button.new()
	choose.text = "Selecionar xmas.xpk…"
	choose.pressed.connect(_open_dialog.bind(game))
	h.add_child(choose)
	var levels := OptionButton.new()
	levels.custom_minimum_size = Vector2(200, 0)
	h.add_child(levels)
	var play := Button.new()
	play.text = "Jogar fase"
	play.pressed.connect(_on_play.bind(game))
	h.add_child(play)
	var inv := Button.new()
	inv.text = "Inventário"
	inv.pressed.connect(_on_inventory.bind(game))
	h.add_child(inv)
	var remove := Button.new()
	remove.text = "Remover"
	remove.pressed.connect(GameData.clear_game_path.bind(game))
	h.add_child(remove)
	_rows[game] = {"status": status, "levels": levels, "play": play, "inventory": inv, "remove": remove,
		"campaign": campaign, "difficulty": diff}
	return panel


func _open_dialog(game: int) -> void:
	_pending_game = game
	_file_dialog.popup_centered_ratio(0.7)


func _on_file_selected(path: String) -> void:
	var err := GameData.set_game_path(_pending_game, path)
	if err != OK:
		show_message("Não foi possível usar este arquivo (%s).\nSelecione o xmas.xpk da pasta de instalação do jogo." % error_string(err))


func _on_play(game: int) -> void:
	var levels: OptionButton = _rows[game]["levels"]
	if levels.selected < 0:
		return
	play_original_requested.emit(game, levels.get_item_metadata(levels.selected))


func _on_campaign(game: int) -> void:
	campaign_requested.emit(game, (_rows[game]["difficulty"] as OptionButton).selected)


func _on_inventory(game: int) -> void:
	_inventory_text.text = GameData.build_inventory_report(game)
	_inventory.popup_centered()


func show_message(text: String) -> void:
	_message.dialog_text = text
	_message.popup_centered()
