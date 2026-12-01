class_name OriginalModel
extends Node3D
## Personagem/objeto animado dos jogos originais: Skeleton3D + malhas com pele
## + AnimationPlayer com as animações do .ani ("anim_0", "anim_1", ...).
## Criado por OriginalAssets.instantiate_model(); recursos compartilhados.

## Dados compartilhados entre instâncias do mesmo modelo.
class Template:
	var model: XModel
	var meshes: Array = []   # [[ArrayMesh, Skin ou null, osso_rígido]]
	var library: AnimationLibrary
	var animation_count := 0

var skeleton: Skeleton3D
var player: AnimationPlayer
var animation_count := 0


func setup(t: Template) -> void:
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	add_child(skeleton)
	for b in t.model.bones:
		var i := skeleton.add_bone(b.name)
		if b.parent >= 0:
			skeleton.set_bone_parent(i, b.parent)
		skeleton.set_bone_rest(i, b.rest)
		skeleton.set_bone_pose(i, b.rest)
	for entry: Array in t.meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = entry[0]
		if entry[1]:
			mi.skin = entry[1]
			skeleton.add_child(mi)
			mi.skeleton = NodePath("..")
		else:
			var att := BoneAttachment3D.new()
			skeleton.add_child(att)
			att.bone_idx = entry[2]
			att.add_child(mi)
	player = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	add_child(player)
	if t.library:
		player.add_animation_library(&"", t.library)
	animation_count = t.animation_count


## Toca a animação [param index] (com mistura suave). Retorna false se não existe.
func play(index: int, blend: float = 0.15, speed: float = 1.0) -> bool:
	if index < 0 or index >= animation_count:
		return false
	var anim_name := StringName("anim_%d" % index)
	# A velocidade vai sempre em speed_scale: misturar com o custom_speed do
	# play() multiplicaria as duas.
	if player.current_animation != anim_name or not player.is_playing():
		player.play(anim_name, blend)
	player.speed_scale = speed
	return true


## Toca [param index] desde o começo, mesmo se já estiver tocando
## (ex.: cada salto do boneco de neve).
func restart(index: int, blend: float = 0.05, speed: float = 1.0) -> bool:
	if index < 0 or index >= animation_count:
		return false
	player.play(StringName("anim_%d" % index), blend)
	player.seek(0.0, true)
	player.speed_scale = speed
	return true


func get_length(index: int) -> float:
	var a := player.get_animation(StringName("anim_%d" % index))
	return a.length if a else 0.0


## Constrói o template (malhas, pele, animações) a partir de um .x e um .ani.
static func build_template(model: XModel, ani: AniFile, material_for: Callable, loop: bool = true) -> Template:
	var t := Template.new()
	t.model = model
	for part in model.parts:
		if part.vertices.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part.vertices
		arrays[Mesh.ARRAY_NORMAL] = part.normals
		arrays[Mesh.ARRAY_TEX_UV] = part.uvs
		var skin: Skin = null
		if part.skinned:
			arrays[Mesh.ARRAY_BONES] = part.bones
			arrays[Mesh.ARRAY_WEIGHTS] = part.weights
			skin = Skin.new()
			for b: Array in part.binds:
				skin.add_named_bind(b[0], b[1])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material_for.call(part.material))
		t.meshes.append([mesh, skin, part.frame_bone])
	if ani:
		t.library = AnimationLibrary.new()
		t.animation_count = ani.animations.size()
		for a in ani.animations.size():
			t.library.add_animation(StringName("anim_%d" % a), _make_animation(model, ani, a, loop))
	return t


static func _make_animation(model: XModel, ani: AniFile, index: int, loop: bool) -> Animation:
	var anim := Animation.new()
	anim.length = maxf(ani.get_length(index), 0.034)
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var nodes: Array = ani.animations[index]
	for k in mini(nodes.size(), model.animation_order.size()):
		var bone := model.animation_order[k]
		if model.find_bone(bone) < 0:
			continue
		var keys: Array = nodes[k]
		if keys.is_empty():
			continue
		var path := NodePath("Skeleton3D:%s" % bone)
		var tp := anim.add_track(Animation.TYPE_POSITION_3D)
		var tr := anim.add_track(Animation.TYPE_ROTATION_3D)
		var ts := anim.add_track(Animation.TYPE_SCALE_3D)
		for track in [tp, tr, ts]:
			anim.track_set_path(track, path)
		for key: AniFile.AniKey in keys:
			var b := key.transform.basis
			anim.position_track_insert_key(tp, key.time, key.transform.origin)
			anim.rotation_track_insert_key(tr, key.time, b.get_rotation_quaternion())
			anim.scale_track_insert_key(ts, key.time, b.get_scale())
	return anim
