class_name OriginalUi
extends RefCounted
## Peças de interface no visual dos jogos originais, lidas da cópia do jogador:
## moldura dourada (maps\gui2.tga), fonte dourada e o ícone do jogo (Game.ico
## da pasta do jogo). Sem os arquivos, quem chama usa o visual do projeto.

static var _assets: OriginalAssets
static var _assets_archive: XpkArchive


## Arquivos do jogo para a interface (SC1, senão SC2), ou null.
static func assets() -> OriginalAssets:
	for game: int in [GameData.Game.SC1, GameData.Game.SC2]:
		var archive := GameData.get_archive(game)
		if archive == null:
			continue
		if _assets == null or _assets_archive != archive:
			_assets = OriginalAssets.new(archive, GameData.GAME_IDS[game])
			_assets_archive = archive
		return _assets
	return null


static func font(a: OriginalAssets) -> Font:
	return OriginalFont.big_font(a, UiTheme.get_theme().default_font) if a else null


## Moldura dourada (região 87×68 de gui2.tga, bordas de 18/19 px) como
## contêiner: os filhos ficam dentro, com margem.
static func frame(a: OriginalAssets, margin_x: int = 56, margin_y: int = 36) -> Container:
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var tex: Texture2D = a.get_texture("gui2") if a else null
	if tex:
		var n := NinePatchRect.new()
		n.texture = tex
		n.region_rect = Rect2(0, 0, 87, 68)
		n.patch_margin_left = 18
		n.patch_margin_right = 18
		n.patch_margin_top = 19
		n.patch_margin_bottom = 19
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.show_behind_parent = true
		holder.add_child(n)
		n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", margin_x)
	margin.add_theme_constant_override("margin_right", margin_x)
	margin.add_theme_constant_override("margin_top", margin_y)
	margin.add_theme_constant_override("margin_bottom", margin_y)
	holder.add_child(margin)
	return holder


## O conteúdo do frame() (onde adicionar os filhos).
static func frame_body(frame_node: Container) -> MarginContainer:
	for c in frame_node.get_children():
		if c is MarginContainer:
			return c
	return null


## Rótulo na fonte dourada.
static func gold_label(a: OriginalAssets, text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	var f := font(a)
	if f:
		l.add_theme_font_override("font", f)
	else:
		l.add_theme_color_override("font_color", UiTheme.GOLD)
	l.add_theme_font_size_override("font_size", size)
	return l


## Botão sem fundo na fonte dourada (laranja no foco, como no original).
static func gold_button(a: OriginalAssets, text: String, size: int = 46) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	var f := font(a)
	if f:
		b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", size)
	for state in ["font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]:
		b.add_theme_color_override(state, Color(1.0, 0.42, 0.25))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


## Título dourado com o ícone do jogo ao lado.
static func title_row(a: OriginalAssets, text: String, size: int = 64) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	var icon := game_icon(a)
	if icon:
		var r := TextureRect.new()
		r.texture = icon
		r.custom_minimum_size = Vector2(size, size)
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(r)
	row.add_child(gold_label(a, text, size))
	return row


## Ícone do jogo (Game.ico ao lado do xmas.xpk), ou null.
static func game_icon(a: OriginalAssets) -> Texture2D:
	if a == null:
		return null
	if a.has_meta(&"game_icon"):
		return a.get_meta(&"game_icon")
	var tex: Texture2D = null
	var img := game_icon_image(a)
	if img:
		tex = ImageTexture.create_from_image(img)
	a.set_meta(&"game_icon", tex)
	return tex


static func game_icon_image(a: OriginalAssets) -> Image:
	var dir := a.archive.path.get_base_dir()
	for n in ["Game.ico", "game.ico", "GAME.ICO"]:
		var p := dir.path_join(n)
		if FileAccess.file_exists(p):
			return IcoFile.load_largest(FileAccess.get_file_as_bytes(p))
	return null


## Usa o ícone do jogo como ícone da janela (se existir na pasta do jogo).
static func apply_window_icon(a: OriginalAssets) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var img := game_icon_image(a) if a else null
	if img:
		DisplayServer.set_icon(img)
