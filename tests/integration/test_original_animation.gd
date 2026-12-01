extends TestCase
## Modelos animados originais (.x com esqueleto + .ani) e música MS ADPCM,
## com arquivos SINTÉTICOS gerados aqui.

const PATH := "user://test_anim.xpk"

var assets: OriginalAssets


## .x: Frame Root { Frame BoneA (y+1) { Mesh 3 vértices com pele em BoneA } }
## + AnimationSet { Root, BoneA }.
static func skinned_x() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	var name := func(s: String) -> void:
		b.put_u16(1); b.put_u32(s.length()); b.put_data(s.to_ascii_buffer())
	var ints := func(v: Array) -> void:
		b.put_u16(6); b.put_u32(v.size())
		for i: int in v: b.put_u32(i)
	var floats := func(v: Array) -> void:
		b.put_u16(7); b.put_u32(v.size())
		for f: float in v: b.put_float(f)
	var string := func(s: String) -> void:
		b.put_u16(2); b.put_u32(s.length() + 1); b.put_data(s.to_ascii_buffer() + PackedByteArray([0])); b.put_u16(20)
	name.call("Frame"); name.call("Root"); b.put_u16(10)
	name.call("FrameTransformMatrix"); b.put_u16(10)
	floats.call([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]); b.put_u16(11)
	name.call("Frame"); name.call("BoneA"); b.put_u16(10)
	name.call("FrameTransformMatrix"); b.put_u16(10)
	floats.call([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1, 0, 1]); b.put_u16(11)
	name.call("Mesh"); b.put_u16(10)
	ints.call([3])
	floats.call([0, 0, 0, 1, 0, 0, 0, 1, 0])
	ints.call([1, 3, 0, 1, 2])
	name.call("SkinWeights"); b.put_u16(10)
	string.call("BoneA")
	ints.call([3, 0, 1, 2])
	# pesos + matriz de deslocamento (inversa do repouso global de BoneA)
	floats.call([1, 1, 1, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, -1, 0, 1])
	b.put_u16(11)
	b.put_u16(11)  # Mesh
	b.put_u16(11)  # BoneA
	b.put_u16(11)  # Root
	name.call("AnimationSet"); b.put_u16(10)
	for bone in ["Root", "BoneA"]:
		name.call("Animation"); b.put_u16(10)
		b.put_u16(10); name.call(bone); b.put_u16(11)
		b.put_u16(11)
	b.put_u16(11)
	return "xof 0303bin 0032".to_ascii_buffer() + b.data_array


## .ani com [param count] animações; nós na ordem inversa do AnimationSet
## (BoneA, Root). Na animação 0, BoneA sobe de y=1 para y=3 em 1 s (4800 ticks).
static func ani_bytes(count: int = 1) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(count)
	for a in count:
		b.put_u32(5)
		b.put_data("ANIM".to_ascii_buffer() + PackedByteArray([0]))
		b.put_u32(2)
		for node in ["BoneA", "Root"]:
			b.put_u32(2)
			for k in 2:
				b.put_u32(k * 4800)
				var y := 0.0
				if node == "BoneA":
					y = 1.0 + (2.0 * k if a == 0 else 0.0)
				for f in [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, y, 0, 1, 1, 1, 1]:
					b.put_float(f)
	return b.data_array


func before_each() -> void:
	_make_archive(1)


func _make_archive(anim_count: int) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_buffer(XpkArchive.build({"data\\elements.txt": PackedByteArray([10]),
		"gfx\\boneco.x": skinned_x(), "gfx\\boneco.ani": ani_bytes(anim_count)}))
	f.close()
	var a := XpkArchive.new()
	a.open(PATH)
	assets = OriginalAssets.new(a, "sc1")


func after_each() -> void:
	DirAccess.remove_absolute(PATH)


func test_ani_parse() -> void:
	var ani := AniFile.parse(ani_bytes(3))
	assert_true(ani != null, "lido: %s" % AniFile.last_error)
	assert_eq(ani.animations.size(), 3, "3 animações")
	assert_almost(ani.get_length(0), 1.0, 0.0001, "4800 ticks = 1 s")
	var key: AniFile.AniKey = ani.animations[0][0][1]
	assert_almost(key.transform.origin.y, 3.0, 0.0001, "matriz da chave")


func test_ani_rejects_truncated() -> void:
	var bytes := ani_bytes(1)
	bytes.resize(bytes.size() - 10)
	assert_true(AniFile.parse(bytes) == null, "truncado recusado")


func test_skinned_model_and_animation_order() -> void:
	var xf := XFile.parse(skinned_x())
	var model := XModel.from_xfile(xf)
	assert_eq(model.bones.size(), 2, "dois ossos")
	assert_eq(model.bones[1].parent, 0, "hierarquia")
	assert_eq(model.animation_order, PackedStringArray(["BoneA", "Root"]), "ordem inversa do AnimationSet")
	assert_eq(model.parts.size(), 1, "uma parte")
	assert_true(model.parts[0].skinned, "com pele")


func test_model_plays_animation() -> void:
	var m := assets.instantiate_model("gfx\\boneco.ani")
	assert_true(m != null, "modelo animado: %s" % ", ".join(assets.warnings))
	if m == null:
		return
	world.add_child(m)
	assert_eq(m.skeleton.get_bone_count(), 2, "esqueleto")
	assert_true(m.play(0, 0.0), "toca anim_0")
	m.player.seek(0.5, true)
	m.player.pause()
	await physics_frames(2)
	var bone := m.skeleton.find_bone("BoneA")
	assert_almost(m.skeleton.get_bone_pose_position(bone).y, 2.0, 0.02, "osso animado (meio do caminho)")
	assert_false(m.play(5), "animação inexistente")


func test_static_animation_detection() -> void:
	_make_archive(3)
	# anim 0 move BoneA (só 2 chaves também) -> todas têm <= 2 chaves: a primeira é a "parada".
	assert_eq(assets.static_animation_index("gfx\\boneco.ani"), 0, "parada detectada")


func test_santa_visual_clip_selection() -> void:
	_make_archive(9)
	var v := OriginalSantaVisual.new()
	v.setup(assets.instantiate_model("gfx\\boneco.ani"))
	world.add_child(v)
	var clip := func() -> String: return String(v.model.player.current_animation)
	v.animate(0.016, 5.0, 6.0, 0.0, true, false)
	assert_eq(clip.call(), "anim_0", "andando")
	v.animate(0.016, 0.0, 6.0, 0.0, true, false)
	assert_eq(clip.call(), "anim_1", "parado")
	v.animate(0.016, 0.0, 6.0, 8.0, false, false)
	assert_eq(clip.call(), "anim_2", "subindo")
	# Mapeamento do executável original (0x404850): descendo = 3, vazio = 8.
	v.animate(0.016, 0.0, 6.0, -10.0, false, false)
	assert_eq(clip.call(), "anim_3", "caindo")
	v.play_jump(true)
	assert_eq(clip.call(), "anim_2", "pulo duplo: mesma animação de subida")
	v.play_void_fall()
	assert_eq(clip.call(), "anim_8", "caindo no vazio")
	v.animate(0.016, 5.0, 6.0, 0.0, true, false)
	assert_eq(clip.call(), "anim_8", "fica na queda até renascer")
	v.reset_pose()
	assert_eq(clip.call(), "anim_1", "renasce parado")
	v.play_cheer()
	assert_eq(clip.call(), "anim_7", "comemoração")


func test_ms_adpcm_decoding() -> void:
	# 1 bloco mono: preditor 0 (coef 256/0), delta 16, s1=100, s2=50, nibbles 0 e 1.
	var fmt := StreamPeerBuffer.new()
	fmt.put_u16(2); fmt.put_u16(1); fmt.put_u32(22050); fmt.put_u32(11025); fmt.put_u16(8); fmt.put_u16(4)
	fmt.put_u16(32); fmt.put_u16(4)  # extra: tamanho, amostras por bloco
	fmt.put_u16(1); fmt.put_16(256); fmt.put_16(0)  # 1 coeficiente
	var block := StreamPeerBuffer.new()
	block.put_u8(0); block.put_16(16); block.put_16(100); block.put_16(50)
	block.put_u8(0x01)  # nibbles: 0 (mantém), 1 (+1×delta)
	var w := StreamPeerBuffer.new()
	w.put_data("RIFF".to_ascii_buffer()); w.put_u32(0); w.put_data("WAVE".to_ascii_buffer())
	w.put_data("fmt ".to_ascii_buffer()); w.put_u32(fmt.data_array.size()); w.put_data(fmt.data_array)
	w.put_data("data".to_ascii_buffer()); w.put_u32(block.data_array.size()); w.put_data(block.data_array)
	var stream := WavDecoder.load_wav(w.data_array)
	assert_true(stream != null, "decodificado: %s" % WavDecoder.last_error)
	if stream == null:
		return
	var s := stream.data
	assert_eq(s.size(), 8, "4 amostras de 16 bits")
	assert_eq([s.decode_s16(0), s.decode_s16(2), s.decode_s16(4), s.decode_s16(6)], [50, 100, 100, 116], "amostras")
	assert_eq(stream.mix_rate, 22050, "taxa")


func test_pcm_wav_passthrough() -> void:
	var data := PackedByteArray([0, 0, 255, 127])
	var w := StreamPeerBuffer.new()
	w.put_data("RIFF".to_ascii_buffer()); w.put_u32(36 + data.size()); w.put_data("WAVE".to_ascii_buffer())
	w.put_data("fmt ".to_ascii_buffer()); w.put_u32(16)
	w.put_u16(1); w.put_u16(1); w.put_u32(8000); w.put_u32(16000); w.put_u16(2); w.put_u16(16)
	w.put_data("data".to_ascii_buffer()); w.put_u32(data.size()); w.put_data(data)
	assert_true(WavDecoder.load_wav(w.data_array) != null, "PCM carregado")


func test_ms_adpcm_partial_last_block() -> void:
	# Mesmo bloco declarado com 16 bytes, mas o arquivo termina antes.
	var fmt := StreamPeerBuffer.new()
	fmt.put_u16(2); fmt.put_u16(1); fmt.put_u32(22050); fmt.put_u32(11025); fmt.put_u16(16); fmt.put_u16(4)
	fmt.put_u16(32); fmt.put_u16(20); fmt.put_u16(1); fmt.put_16(256); fmt.put_16(0)
	var block := PackedByteArray([0, 16, 0, 100, 0, 50, 0, 0x00])
	var w := StreamPeerBuffer.new()
	w.put_data("RIFF".to_ascii_buffer()); w.put_u32(0); w.put_data("WAVE".to_ascii_buffer())
	w.put_data("fmt ".to_ascii_buffer()); w.put_u32(fmt.data_array.size()); w.put_data(fmt.data_array)
	w.put_data("data".to_ascii_buffer()); w.put_u32(block.size()); w.put_data(block)
	var stream := WavDecoder.load_wav(w.data_array)
	assert_true(stream != null and stream.data.size() == 8, "bloco final parcial aproveitado")
