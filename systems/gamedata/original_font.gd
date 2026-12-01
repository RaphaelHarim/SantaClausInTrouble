class_name OriginalFont
extends RefCounted
## Fonte bitmap dourada dos jogos originais (gui\big_font.txt + maps\big_font0N.dds),
## convertida em FontFile do Godot.
##
## Formato (engenharia reversa própria): "Char página código u0 v0 u1 v1 a b c",
## com UV na textura da página e a/b/c = espaço à esquerda, largura e espaço à
## direita em frações da altura da célula (uma linha da página).
## Caracteres ausentes (ex.: "ã", "õ") caem na fonte de reserva.

const CACHE_META := &"original_big_font"


## Fonte dourada de [param assets] (ou null se os arquivos não existirem).
## Cache em meta do OriginalAssets.
static func big_font(assets: OriginalAssets, fallback: Font = null) -> FontFile:
	if assets == null:
		return null
	if assets.has_meta(CACHE_META):
		return assets.get_meta(CACHE_META)
	var font := build(assets.archive.read_text("gui\\big_font.txt"), func(page: int) -> Image:
		var tex := assets.get_texture("big_font%02d" % page)
		return tex.get_image() if tex else null)
	if font and fallback:
		font.fallbacks = [fallback]
	assets.set_meta(CACHE_META, font)
	return font


## [param page_image] recebe o número da página e devolve a Image (ou null).
static func build(definition: String, page_image: Callable) -> FontFile:
	var glyphs: Array = []
	var pages := {}
	for line in definition.split("\n"):
		var t := line.strip_edges().split(" ", false)
		if t.size() < 9 or t[0] != "Char":
			continue
		glyphs.append(t)
		pages[t[1].to_int()] = true
	if glyphs.is_empty():
		return null
	var images := {}
	for p: int in pages:
		var img: Image = page_image.call(p)
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		images[p] = img
	if images.is_empty():
		return null
	var sample: Image = images.values()[0]
	var tex_h := sample.get_height()
	var tex_w := sample.get_width()
	# Altura da célula = altura da linha de glifos (v1 - v0) da primeira entrada.
	var cell := roundi((glyphs[0][6].to_float() - glyphs[0][4].to_float()) * tex_h)
	var size := Vector2i(cell, 0)
	var font := FontFile.new()
	font.fixed_size = cell
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	font.generate_mipmaps = true
	for p: int in images:
		font.set_texture_image(0, size, p, images[p])
	var ascent := cell * 0.8
	font.set_cache_ascent(0, cell, ascent)
	font.set_cache_descent(0, cell, cell - ascent)
	for t: PackedStringArray in glyphs:
		var page := t[1].to_int()
		if not images.has(page):
			continue
		var code := t[2].to_int()
		var uv := Rect2(t[3].to_float() * tex_w, t[4].to_float() * tex_h,
			(t[5].to_float() - t[3].to_float()) * tex_w, (t[6].to_float() - t[4].to_float()) * tex_h)
		var a := t[7].to_float() * cell
		var b := t[8].to_float() * cell
		var c := t[9].to_float() * cell if t.size() > 9 else 0.0
		font.set_glyph_texture_idx(0, size, code, page)
		font.set_glyph_uv_rect(0, size, code, uv)
		font.set_glyph_size(0, size, code, uv.size)
		font.set_glyph_offset(0, size, code, Vector2(a, -ascent))
		font.set_glyph_advance(0, cell, code, Vector2(a + b + c, 0))
	# Espaço (não está no arquivo): meia célula.
	font.set_glyph_advance(0, cell, 32, Vector2(cell * 0.35, 0))
	font.set_glyph_size(0, size, 32, Vector2.ZERO)
	return font


## Texto já sem caracteres que a fonte não tem? (útil para escolher palavras)
static func has_all_chars(font: Font, text: String) -> bool:
	for ch in text:
		if ch != " " and not font.has_char(ch.unicode_at(0)):
			return false
	return true
