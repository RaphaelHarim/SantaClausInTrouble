class_name IcoFile
extends RefCounted
## Leitor de ícones do Windows (.ico) com imagens BMP de 4, 8, 24 ou 32 bits
## (ou PNG embutido). Usado para o Game.ico da pasta do jogo original.


## Maior imagem do arquivo, ou null se não for um .ico legível.
static func load_largest(data: PackedByteArray) -> Image:
	if data.size() < 6 or data.decode_u16(2) != 1:
		return null
	var count := data.decode_u16(4)
	var best := -1
	var best_size := 0
	for i in count:
		var e := 6 + i * 16
		if e + 16 > data.size():
			return null
		var w := data[e] if data[e] != 0 else 256
		if w > best_size:
			best_size = w
			best = i
	if best < 0:
		return null
	var entry := 6 + best * 16
	var size := data.decode_u32(entry + 8)
	var offset := data.decode_u32(entry + 12)
	if offset + size > data.size():
		return null
	var blob := data.slice(offset, offset + size)
	if blob.slice(0, 4) == PackedByteArray([0x89, 0x50, 0x4E, 0x47]):
		var png := Image.new()
		return png if png.load_png_from_buffer(blob) == OK else null
	return _decode_dib(blob)


static func _decode_dib(d: PackedByteArray) -> Image:
	if d.size() < 40:
		return null
	var header := d.decode_u32(0)
	var w := d.decode_s32(4)
	var h := d.decode_s32(8) / 2  # altura inclui a máscara AND
	var bpp := d.decode_u16(14)
	var colors := d.decode_u32(32)
	if w <= 0 or h <= 0 or w > 512 or h > 512:
		return null
	var pal_count := colors if colors > 0 else (1 << bpp if bpp <= 8 else 0)
	var pal_off := header
	var px_off := pal_off + pal_count * 4
	var row := ((w * bpp + 31) / 32) * 4
	var mask_row := ((w + 31) / 32) * 4
	var mask_off := px_off + row * h
	var has_mask := mask_off + mask_row * h <= d.size()
	if px_off + row * h > d.size():
		return null
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var src_y := h - 1 - y  # de baixo para cima
		var base := px_off + src_y * row
		for x in w:
			var c := Color(0, 0, 0, 1)
			match bpp:
				32:
					var p := base + x * 4
					c = Color8(d[p + 2], d[p + 1], d[p], d[p + 3])
				24:
					var p := base + x * 3
					c = Color8(d[p + 2], d[p + 1], d[p])
				8, 4:
					var idx := d[base + x] if bpp == 8 else ((d[base + x / 2] >> (4 if x % 2 == 0 else 0)) & 0xF)
					var p := pal_off + idx * 4
					c = Color8(d[p + 2], d[p + 1], d[p])
				_:
					return null
			if bpp != 32 and has_mask:
				var mb := d[mask_off + src_y * mask_row + x / 8]
				if (mb >> (7 - x % 8)) & 1:
					c.a = 0.0
			img.set_pixel(x, y, c)
	return img
