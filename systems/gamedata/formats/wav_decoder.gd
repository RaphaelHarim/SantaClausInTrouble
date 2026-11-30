class_name WavDecoder
extends RefCounted
## Carrega WAV para AudioStreamWAV, inclusive Microsoft ADPCM (formato 2), usado
## na música do SC1 (music\m02B.wav) e não suportado pelo Godot.
## Algoritmo MS ADPCM conforme a especificação pública da Microsoft.

const ADAPT := [230, 230, 230, 230, 307, 409, 512, 614, 768, 614, 512, 409, 307, 230, 230, 230]

static var last_error := ""


static func load_wav(bytes: PackedByteArray) -> AudioStreamWAV:
	last_error = ""
	if bytes.size() < 12 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		last_error = "não é WAV"
		return null
	var fmt := {}
	var data := PackedByteArray()
	var p := 12
	while p + 8 <= bytes.size():
		var id := bytes.slice(p, p + 4).get_string_from_ascii()
		var size := bytes.decode_u32(p + 4)
		var body := bytes.slice(p + 8, mini(p + 8 + size, bytes.size()))
		if id == "fmt ":
			fmt = {"format": body.decode_u16(0), "channels": body.decode_u16(2), "rate": body.decode_u32(4),
				"block_align": body.decode_u16(12), "bits": body.decode_u16(14), "extra": body.slice(16)}
		elif id == "data":
			data = body
		p += 8 + size + (size & 1)
	if fmt.is_empty() or data.is_empty():
		last_error = "WAV sem fmt/data"
		return null
	match int(fmt["format"]):
		1:
			return AudioStreamWAV.load_from_buffer(bytes)
		2:
			return _ms_adpcm(fmt, data)
	last_error = "formato WAV %d não suportado" % fmt["format"]
	return null


static func _ms_adpcm(fmt: Dictionary, data: PackedByteArray) -> AudioStreamWAV:
	var channels: int = fmt["channels"]
	var block_align: int = fmt["block_align"]
	var extra: PackedByteArray = fmt["extra"]
	if channels < 1 or channels > 2 or block_align <= 7 * channels or extra.size() < 4:
		last_error = "cabeçalho MS ADPCM inválido"
		return null
	var samples_per_block := extra.decode_u16(2)
	var ncoef := extra.decode_u16(4) if extra.size() >= 6 else 0
	var coef1 := PackedInt32Array()
	var coef2 := PackedInt32Array()
	for i in ncoef:
		coef1.append(extra.decode_s16(6 + i * 4))
		coef2.append(extra.decode_s16(8 + i * 4))
	if coef1.is_empty():
		coef1 = PackedInt32Array([256, 512, 0, 192, 240, 460, 392])
		coef2 = PackedInt32Array([0, -256, 0, 64, 0, -208, -232])
	# O último bloco pode estar incompleto: aproveita o que houver.
	var blocks := ceili(float(data.size()) / block_align)
	var out := PackedByteArray()
	out.resize(blocks * samples_per_block * channels * 2)
	var o := 0
	var c1 := PackedInt32Array([0, 0])
	var c2 := PackedInt32Array([0, 0])
	var delta := PackedInt32Array([0, 0])
	var s1 := PackedInt32Array([0, 0])
	var s2 := PackedInt32Array([0, 0])
	for b in blocks:
		var p := b * block_align
		if p + 7 * channels > data.size():
			break
		for ch in channels:
			var pred := clampi(data[p + ch], 0, coef1.size() - 1)
			c1[ch] = coef1[pred]
			c2[ch] = coef2[pred]
		p += channels
		for ch in channels:
			delta[ch] = data.decode_s16(p + ch * 2)
		p += channels * 2
		for ch in channels:
			s1[ch] = data.decode_s16(p + ch * 2)
		p += channels * 2
		for ch in channels:
			s2[ch] = data.decode_s16(p + ch * 2)
		p += channels * 2
		for ch in channels:
			out.encode_s16(o, s2[ch])
			o += 2
		for ch in channels:
			out.encode_s16(o, s1[ch])
			o += 2
		var end := mini((b + 1) * block_align, data.size())
		var ch := 0
		var written := 2
		while p < end and written < samples_per_block:
			var byte := data[p]
			p += 1
			for nib in [byte >> 4, byte & 15]:
				var signed: int = nib - 16 if nib >= 8 else nib
				var predicted := (s1[ch] * c1[ch] + s2[ch] * c2[ch]) >> 8
				var sample := clampi(predicted + signed * delta[ch], -32768, 32767)
				s2[ch] = s1[ch]
				s1[ch] = sample
				delta[ch] = maxi((ADAPT[nib] * delta[ch]) >> 8, 16)
				out.encode_s16(o, sample)
				o += 2
				ch = (ch + 1) % channels
				if ch == 0:
					written += 1
	out.resize(o)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = fmt["rate"]
	stream.stereo = channels == 2
	stream.data = out
	return stream
