extends TestCase
## "Plataformas prontas" do editor: recorte das plataformas das fases originais.

const PATH := "user://test_prefabs.xpk"
const XFormat := preload("res://tests/unit/test_x_format.gd")

## Malha sintética: quadrado de x ∈ [-1, 3], z ∈ [-2, 2]; SCALING 100 = 4 × 4 m.
const ELEMENTS := """
ELEMENT	"TILE"
TYPE	RECTFORM
FILE	"gfx\\q.x"
SCALING	100

ELEMENT	"Plattform EXIT"
TYPE	EXIT
FILE	"gfx\\q.x"
SCALING	100
"""


func _assets(objects: Array) -> OriginalAssets:
	var lvl := StreamPeerBuffer.new()
	lvl.put_u32(objects.size())
	for o: Array in objects:
		var n := (o[0] as String).to_ascii_buffer()
		n.resize(32)
		lvl.put_data(n)
		for v: Vector3 in [o[1], o[1]]:
			lvl.put_float(v.x); lvl.put_float(v.y); lvl.put_float(v.z)
		lvl.put_u32(0)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_buffer(XpkArchive.build({"data\\elements.txt": ELEMENTS.to_ascii_buffer(),
		"gfx\\q.x": XFormat.x_file_bin(), "levels\\000.dat": lvl.data_array}))
	f.close()
	var a := XpkArchive.new()
	a.open(PATH)
	return OriginalAssets.new(a, "sc1")


func after_each() -> void:
	DirAccess.remove_absolute(PATH)


func test_clusters_of_touching_pieces() -> void:
	# Três peças encostadas, duas encostadas longe, uma sozinha e a saída.
	var assets := _assets([["TILE", Vector3(0, 0, 0)], ["TILE", Vector3(4, 0, 0)], ["TILE", Vector3(8, 0, 0)],
		["TILE", Vector3(40, 0, 0)], ["TILE", Vector3(40, 0, 4)], ["TILE", Vector3(80, 0, 0)],
		["Plattform EXIT", Vector3(120, 0, 0)]])
	var list := PlatformPrefabs.extract_all(assets)
	assert_eq(list.size(), 2, "duas plataformas (a peça sozinha fica de fora)")
	assert_eq(list[0].objects.size(), 3, "maior primeiro")
	assert_eq(list[1].objects.size(), 2)
	assert_true(list[0].name.begins_with("Fase 1 — plataforma 1 (3 peças"), list[0].name)
	# Posições relativas ao centro do topo da plataforma (a malha de teste vai de
	# x = -1 a 3, então o centro das três peças fica em x = 5).
	var xs: Array = list[0].objects.map(func(o: Dictionary) -> float: return roundf((o["pos"] as Vector3).x))
	xs.sort()
	assert_eq(xs, [-5.0, -1.0, 3.0])


func test_editor_places_prefab_as_group() -> void:
	var assets := _assets([["TILE", Vector3(0, 0, 0)], ["TILE", Vector3(4, 0, 0)], ["Plattform EXIT", Vector3(40, 0, 0)]])
	var ed := LevelEditor.new()
	ed.setup(CustomLevel.create("t"), {"sc1": assets})
	world.add_child(ed)
	await physics_frames(2)
	var entries := ed.catalog.in_category("Plataformas prontas")
	assert_eq(entries.size(), 1)
	ed.place(entries[0].id, Vector3(10, 2, 10))
	assert_eq(ed.level.objects.size(), 2, "as duas peças")
	var g := int(ed.level.objects[0]["group"])
	assert_gt(g, 0, "agrupadas")
	assert_eq(int(ed.level.objects[1]["group"]), g)
	assert_eq(ed.selection.size(), 2, "selecionadas juntas")
	ed.queue_free()
	await physics_frames(2)
