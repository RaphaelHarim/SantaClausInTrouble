class_name DdsFallback
extends RefCounted
## Decodificador DDS para formatos sem compressão que o Godot não lê:
## paletizado de 8 bits (céu do SC1) e RGB/RGBA genérico por máscaras de bits.
## Decodifica apenas o primeiro nível; os mipmaps são gerados pelo Godot.

const DDPF_ALPHAPIXELS := 0x1
const DDPF_FOURCC := 0x4
const DDPF_PALETTEINDEXED8 := 0x20
const DDPF_RGB := 0x40


static func decode(bytes: PackedByteArray) -> Image:
	if bytes.size() < 128 or bytes.slice(0, 4).get_string_from_ascii() != "DDS ":
		return null
	var height := bytes.decode_u32(12)
	var width := bytes.decode_u32(16)
	var pf_flags := bytes.decode_u32(80)
	var bpp := bytes.decode_u32(88)
	if width == 0 or height == 0 or width > 8192 or height > 8192 or pf_flags & DDPF_FOURCC:
		return null
	var out := PackedByteArray()
	out.resize(width * height * 4)
	var count := width * height
	if pf_flags & DDPF_PALETTEINDEXED8:
		var pal_at := 128
		var px_at := pal_at + 1024
		if bytes.size() < px_at + count:
			return null
		var palette := bytes.slice(pal_at, px_at)
		for i in count:
			var c := bytes[px_at + i] * 4
			out[i * 4] = palette[c]
			out[i * 4 + 1] = palette[c + 1]
			out[i * 4 + 2] = palette[c + 2]
			out[i * 4 + 3] = 255
		return Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, out)
	if not (pf_flags & DDPF_RGB) or not bpp in [16, 24, 32]:
		return null
	var masks := [bytes.decode_u32(92), bytes.decode_u32(96), bytes.decode_u32(100),
		bytes.decode_u32(104) if pf_flags & DDPF_ALPHAPIXELS else 0]
	var shifts: Array[int] = []
	var scales: Array[float] = []
	for m: int in masks:
		var shift := 0
		while m != 0 and ((m >> shift) & 1) == 0:
			shift += 1
		shifts.append(shift)
		var maxv := (m >> shift) if m != 0 else 0
		scales.append(255.0 / maxv if maxv > 0 else 0.0)
	var step := bpp / 8
	if bytes.size() < 128 + count * step:
		return null
	for i in count:
		var p := 128 + i * step
		var v := 0
		match step:
			2: v = bytes.decode_u16(p)
			3: v = bytes[p] | (bytes[p + 1] << 8) | (bytes[p + 2] << 16)
			4: v = bytes.decode_u32(p)
		for ch in 3:
			out[i * 4 + ch] = int(((v & masks[ch]) >> shifts[ch]) * scales[ch])
		out[i * 4 + 3] = int(((v & masks[3]) >> shifts[3]) * scales[3]) if masks[3] != 0 else 255
	return Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, out)
