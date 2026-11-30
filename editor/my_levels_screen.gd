class_name MyLevelsScreen
extends Control
## "Fases personalizadas": lista as fases salvas e oferece criar, editar,
## jogar, duplicar, renomear, excluir, exportar, importar e converter fases
## originais em fases editáveis.

signal edit_requested(level: CustomLevel)
signal play_requested(level: CustomLevel)
signal back_requested

var available_games: PackedStringArray = []   ## ex.: ["sc1"]
var original_levels := {}                      ## jogo -> PackedStringArray de fases

var _list: ItemList
var _details: Label
var _buttons := {}
var _infos: Array = []
var _rename: ConfirmationDialog
var _rename_edit: LineEdit
var _delete: ConfirmationDialog
var _export_dialog: FileDialog
var _import_dialog: FileDialog
var _convert: ConfirmationDialog
var _convert_list: OptionButton
var _message: AcceptDialog


func _ready() -> void:
	theme = UiTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.1)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(1300, 780)
	center.add_child(col)
	var title := Label.new()
	title.text = "Fases personalizadas"
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(h)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(700, 0)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(_i: int) -> void: _update_buttons())
	_list.item_activated.connect(func(_i: int) -> void: _on_edit())
	h.add_child(_list)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(420, 0)
	h.add_child(side)
	for spec: Array in [["new", "Nova fase", _on_new], ["edit", "Editar", _on_edit], ["play", "Jogar", _on_play],
			["dup", "Duplicar", _on_duplicate], ["rename", "Renomear", _on_rename], ["delete", "Excluir", _on_delete],
			["export", "Exportar…", _on_export], ["import", "Importar…", _on_import],
			["convert", "Copiar fase original para editar…", _on_convert], ["back", "Voltar", back_requested.emit]]:
		var b := Button.new()
		b.text = spec[1]
		b.pressed.connect(spec[2])
		side.add_child(b)
		_buttons[spec[0]] = b
	_details = Label.new()
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.theme_type_variation = &"HintLabel"
	side.add_child(_details)
	_build_dialogs()
	refresh()


func _build_dialogs() -> void:
	_message = AcceptDialog.new()
	add_child(_message)
	_rename = ConfirmationDialog.new()
	_rename.title = "Renomear fase"
	_rename_edit = LineEdit.new()
	_rename.add_child(_rename_edit)
	_rename.confirmed.connect(func() -> void:
		LevelStore.rename(_selected_info().path, _rename_edit.text)
		refresh())
	add_child(_rename)
	_delete = ConfirmationDialog.new()
	_delete.title = "Excluir fase"
	_delete.confirmed.connect(func() -> void:
		LevelStore.delete(_selected_info().path)
		refresh())
	add_child(_delete)
	_export_dialog = FileDialog.new()
	_export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_export_dialog.use_native_dialog = true
	_export_dialog.filters = PackedStringArray(["*.sclvl ; Fase de Santa Claus in Trouble"])
	_export_dialog.file_selected.connect(func(path: String) -> void:
		var err := LevelStore.export_to(_selected_info().path, path)
		show_message("Fase exportada." if err == OK else "Falha ao exportar: %s" % error_string(err)))
	add_child(_export_dialog)
	_import_dialog = FileDialog.new()
	_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_import_dialog.use_native_dialog = true
	_import_dialog.filters = PackedStringArray(["*.sclvl ; Fase de Santa Claus in Trouble"])
	_import_dialog.file_selected.connect(func(path: String) -> void:
		var l := LevelStore.import_from(path)
		show_message("Fase \"%s\" importada." % l.name if l else "Arquivo inválido: %s" % LevelStore.last_error)
		refresh())
	add_child(_import_dialog)
	_convert = ConfirmationDialog.new()
	_convert.title = "Copiar fase original"
	_convert.dialog_text = "Escolha a fase. Uma cópia editável será criada (a original não muda)."
	_convert_list = OptionButton.new()
	_convert.add_child(_convert_list)
	_convert.confirmed.connect(_do_convert)
	add_child(_convert)


func refresh() -> void:
	_infos = LevelStore.list()
	_list.clear()
	for info: LevelStore.Info in _infos:
		var req := "" if info.required_games.is_empty() else "  [precisa: %s]" % ", ".join(info.required_games).to_upper()
		_list.add_item("%s  —  %d objetos%s" % [info.name, info.object_count, req])
	if _infos.is_empty():
		_list.add_item("(nenhuma fase ainda — clique em \"Nova fase\")")
		_list.set_item_disabled(0, true)
	_update_buttons()


func _selected_info() -> LevelStore.Info:
	var s := _list.get_selected_items()
	if s.is_empty() or s[0] >= _infos.size():
		return null
	return _infos[s[0]]


func _update_buttons() -> void:
	var info := _selected_info()
	for k in ["edit", "play", "dup", "rename", "delete", "export"]:
		(_buttons[k] as Button).disabled = info == null
	(_buttons["convert"] as Button).disabled = available_games.is_empty()
	if info:
		_details.text = "%s\n\n%s\n\nModificada em %s" % [info.name, info.description if info.description != "" else "(sem descrição)",
			Time.get_datetime_string_from_unix_time(info.modified, true)]
		var missing := _missing_games(info.required_games)
		if not missing.is_empty():
			_details.text += "\n\n⚠ Precisa dos arquivos de: %s" % ", ".join(missing).to_upper()
	else:
		_details.text = "Selecione uma fase."


func _missing_games(required: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	for g in required:
		if not available_games.has(g):
			out.append(g)
	return out


func _on_new() -> void:
	edit_requested.emit(CustomLevel.create())


func _on_edit() -> void:
	var info := _selected_info()
	if info:
		var l := LevelStore.load_level(info.path)
		if l:
			edit_requested.emit(l)
		else:
			show_message("Não foi possível abrir: %s" % LevelStore.last_error)


func _on_play() -> void:
	var info := _selected_info()
	if info == null:
		return
	var missing := _missing_games(info.required_games)
	if not missing.is_empty():
		show_message("Esta fase usa elementos de %s. Configure o xmas.xpk em \"Arquivos dos jogos\" no menu principal." % ", ".join(missing).to_upper())
		return
	var l := LevelStore.load_level(info.path)
	if l:
		play_requested.emit(l)


func _on_duplicate() -> void:
	var info := _selected_info()
	if info and LevelStore.duplicate_level(info.path) == null:
		show_message("Falha ao duplicar.")
	refresh()


func _on_rename() -> void:
	var info := _selected_info()
	if info:
		_rename_edit.text = info.name
		_rename.popup_centered(Vector2i(500, 120))


func _on_delete() -> void:
	var info := _selected_info()
	if info:
		_delete.dialog_text = "Excluir \"%s\"? Esta ação não pode ser desfeita." % info.name
		_delete.popup_centered()


func _on_export() -> void:
	var info := _selected_info()
	if info:
		_export_dialog.current_file = info.name.validate_filename() + ".sclvl"
		_export_dialog.popup_centered_ratio(0.7)


func _on_import() -> void:
	_import_dialog.popup_centered_ratio(0.7)


func _on_convert() -> void:
	_convert_list.clear()
	for g: String in original_levels:
		for f: String in original_levels[g]:
			_convert_list.add_item("%s — fase %s" % [g.to_upper(), f.get_file().get_basename()])
			_convert_list.set_item_metadata(_convert_list.item_count - 1, [g, f])
	_convert.popup_centered(Vector2i(560, 160))


## Chamado ao confirmar; o Main faz a conversão (precisa dos OriginalAssets).
signal convert_requested(game: String, level_file: String)


func _do_convert() -> void:
	if _convert_list.selected < 0:
		return
	var m: Array = _convert_list.get_item_metadata(_convert_list.selected)
	convert_requested.emit(m[0], m[1])


func show_message(text: String) -> void:
	_message.dialog_text = text
	_message.popup_centered()
