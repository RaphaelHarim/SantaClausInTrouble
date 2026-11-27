extends TestCase
## Formatos binários dos jogos originais, com arquivos SINTÉTICOS gerados aqui:
## deflate/MSZIP, DirectX .x binário e DDS sem compressão.


## Fluxo deflate bruto gerado pelo próprio Godot (zlib sem cabeçalho/adler).
static func raw_deflate(data: PackedByteArray) -> PackedByteArray:
	var z := data.compress(FileAccess.COMPRESSION_DEFLATE)
	if z.size() > 6 and z[0] == 0x78:
		return z.slice(2, z.size() - 4)
	return z


## Gera o stream de tokens de um .x com Frame (translação +1 em X) e um quadrado.
static func x_tokens() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	var name := func(s: String) -> void:
		b.put_u16(1); b.put_u32(s.length()); b.put_data(s.to_ascii_buffer())
	var ints := func(v: Array) -> void:
		b.put_u16(6); b.put_u32(v.size())
		for i: int in v: b.put_u32(i)
	var floats := func(v: Array) -> void:
		b.put_u16(7); b.put_u32(v.size())
		for f: float in v: b.put_float(f)
	name.call("Frame"); name.call("Raiz"); b.put_u16(10)
	name.call("FrameTransformMatrix"); b.put_u16(10)
	floats.call([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 0, 0, 1]); b.put_u16(11)
	name.call("Mesh"); b.put_u16(10)
	ints.call([4])
	floats.call([-2, 0, -2, 2, 0, -2, 2, 0, 2, -2, 0, 2])
	ints.call([1, 4, 0, 1, 2, 3])
	name.call("MeshMaterialList"); b.put_u16(10)
	ints.call([1, 1, 0])
	name.call("Material"); b.put_u16(10)
	floats.call([0.5, 0.25, 1, 1, 10, 0, 0, 0, 0, 0, 0])
	name.call("TextureFilename"); b.put_u16(10)
	b.put_u16(2); b.put_u32(13); b.put_data("D:\\a\\tex.tga".to_ascii_buffer() + PackedByteArray([0])); b.put_u16(20)
	b.put_u16(11)  # TextureFilename
	b.put_u16(11)  # Material
	b.put_u16(11)  # MeshMaterialList
	b.put_u16(11)  # Mesh
	b.put_u16(11)  # Frame
	return b.data_array


static func x_file_bin() -> PackedByteArray:
	return "xof 0303bin 0032".to_ascii_buffer() + x_tokens()


static func x_file_mszip() -> PackedByteArray:
	var tokens := x_tokens()
	var raw := raw_deflate(tokens)
	var b := StreamPeerBuffer.new()
	b.put_data("xof 0303bzip0032".to_ascii_buffer())
	b.put_u32(tokens.size() + 16)
	b.put_u16(tokens.size())
	b.put_u16(raw.size() + 2)
	b.put_data("CK".to_ascii_buffer())
	b.put_data(raw)
	return b.data_array


func test_inflate_matches_original() -> void:
	var src := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 6000:
		src.append(rng.randi_range(0, 255) if i % 7 == 0 else ("Papai Noel " .to_ascii_buffer()[i % 11]))
	var out := Inflate.inflate(raw_deflate(src))
	assert_eq(out.size(), src.size(), "tamanho")
	assert_true(out == src, "conteúdo idêntico")


func test_inflate_rejects_garbage_without_hanging() -> void:
	var inf := Inflate.new()
	var err := inf.feed(PackedByteArray([0xFF, 0xFF, 0xFF, 0xFF, 0x00, 0x13]))
	assert_true(err != OK, "dados inválidos recusados")


func test_x_binary_mesh() -> void:
	for bytes: PackedByteArray in [x_file_bin(), x_file_mszip()]:
		var xf := XFile.parse(bytes)
		assert_true(xf != null, "lido: %s" % XFile.last_error)
		if xf == null:
			continue
		var md := xf.build_mesh_data()
		assert_eq(md.surfaces.size(), 1, "uma superfície")
		var s := md.surfaces[0]
		assert_eq(s.vertices.size(), 6, "quadrado -> 2 triângulos")
		assert_almost(md.aabb.position.x, -1.0, 0.0001, "translação do Frame aplicada")
		assert_almost(md.aabb.size.z, 4.0, 0.0001, "profundidade")
		assert_eq(s.material.texture, "D:\\a\\tex.tga", "textura do material")
		assert_almost(s.material.color.g, 0.25, 0.0001, "cor do material")


func test_x_rejects_text_format() -> void:
	assert_true(XFile.parse("xof 0303txt 0032 Mesh {}".to_ascii_buffer()) == null, ".x texto não suportado")


func test_texture_name_mapping() -> void:
	assert_eq(OriginalAssets._texture_base_name("D:\\XProject\\Data\\Work\\Xmas\\Haus2.TGA"), "haus2", "caminho absoluto -> maps\\nome")


func _dds_header(w: int, h: int, flags: int, bpp: int, masks: Array) -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.put_data("DDS ".to_ascii_buffer())
	b.put_u32(124); b.put_u32(0x1007); b.put_u32(h); b.put_u32(w)
	for i in 14: b.put_u32(0)  # pitch, depth, mips, reservado[11] -> offset 76
	b.put_u32(32); b.put_u32(flags); b.put_u32(0); b.put_u32(bpp)
	for m: int in masks: b.put_u32(m)
	for i in 5: b.put_u32(0)
	return b


func test_dds_palette8() -> void:
	var b := _dds_header(2, 1, DdsFallback.DDPF_PALETTEINDEXED8, 8, [0, 0, 0, 0])
	assert_eq(b.data_array.size(), 128, "cabeçalho de 128 bytes")
	var pal := PackedByteArray()
	pal.resize(1024)
	pal[4] = 255; pal[5] = 128; pal[6] = 0  # cor 1 = laranja
	b.put_data(pal)
	b.put_data(PackedByteArray([1, 0]))
	var img := DdsFallback.decode(b.data_array)
	assert_true(img != null, "decodificado")
	if img:
		assert_true(img.get_pixel(0, 0).is_equal_approx(Color(1, 128 / 255.0, 0)), "cor da paleta")
		assert_true(img.get_pixel(1, 0).is_equal_approx(Color(0, 0, 0)), "índice 0")


func test_dds_rgb565() -> void:
	var b := _dds_header(1, 1, DdsFallback.DDPF_RGB, 16, [0xF800, 0x7E0, 0x1F, 0])
	b.put_u16(0xF800)
	var img := DdsFallback.decode(b.data_array)
	assert_true(img != null and img.get_pixel(0, 0).is_equal_approx(Color(1, 0, 0)), "vermelho 565")
