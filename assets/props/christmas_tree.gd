@tool
class_name ChristmasTree
extends StaticBody3D
## Pinheiro com neve; opcionalmente decorado (bolas, luzes e estrela).
## Origem na base do tronco.

@export var height := 4.0:
	set(v):
		height = maxf(v, 1.0)
		_queue_rebuild()
@export var decorated := true:
	set(v):
		decorated = v
		_queue_rebuild()
@export var star_light := true:
	set(v):
		star_light = v
		_queue_rebuild()
@export var variation_seed := 7:
	set(v):
		variation_seed = v
		_queue_rebuild()

const ORNAMENT_COLORS: Array[Color] = [
	Color(0.85, 0.1, 0.12), Color(0.95, 0.75, 0.2), Color(0.2, 0.45, 0.95), Color(0.85, 0.85, 0.9), Color(0.6, 0.15, 0.7)
]

var _pending := false


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _pending:
		return
	_pending = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_pending = false
	PropUtil.clear_generated(self)
	var rng := RandomNumberGenerator.new()
	rng.seed = variation_seed
	var green := MaterialLibrary.surface(MaterialLibrary.Surface.EVERGREEN)
	var bark := MaterialLibrary.flat(Color(0.3, 0.19, 0.11), 0.9)
	var trunk_h := height * 0.14
	var radius := height * 0.34
	PropUtil.mesh(self, PropUtil.cylinder(radius * 0.12, radius * 0.16, trunk_h, 10), bark, Vector3(0, trunk_h * 0.5, 0))

	var tiers := 4
	var tier_h := (height - trunk_h) / tiers * 1.45
	var ornaments: Array[Transform3D] = []
	var ornament_colors: Array[Color] = []
	var bulbs: Array[Transform3D] = []
	for t in tiers:
		var k := float(t) / tiers
		var r := radius * (1.0 - k * 0.62)
		var y := trunk_h + (height - trunk_h - tier_h) * k
		PropUtil.mesh(self, PropUtil.cylinder(0.0, r, tier_h, 14), green, Vector3(0, y + tier_h * 0.5, 0))
		if decorated:
			var count := int(6 + r * 5.0)
			for i in count:
				var a := rng.randf() * TAU
				var hh := rng.randf_range(0.1, 0.55)
				var rr := r * (1.0 - hh) + 0.04
				var p := Vector3(cos(a) * rr, y + tier_h * hh, sin(a) * rr)
				if i % 2 == 0:
					ornaments.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), p))
					ornament_colors.append(ORNAMENT_COLORS[rng.randi() % ORNAMENT_COLORS.size()])
				else:
					bulbs.append(Transform3D(Basis.IDENTITY, p))

	if decorated:
		var ball_mat := StandardMaterial3D.new()
		ball_mat.vertex_color_use_as_albedo = true
		ball_mat.metallic = 0.7
		ball_mat.roughness = 0.22
		PropUtil.multimesh(self, PropUtil.sphere(height * 0.025, 10), ball_mat, ornaments, ornament_colors)
		PropUtil.multimesh(self, PropUtil.sphere(height * 0.012, 6), MaterialLibrary.flat(Color(1.0, 0.85, 0.5), 0.5, 0.0, 6.0), bulbs)
		var gold := MaterialLibrary.flat(Color(1.0, 0.82, 0.3), 0.3, 0.6, 3.5)
		var star_y := height + height * 0.04
		var star := Node3D.new()
		star.position = Vector3(0, star_y, 0)
		star.set_meta(PropUtil.GENERATED_META, true)
		add_child(star)
		var s := height * 0.06
		PropUtil.mesh(star, PropUtil.sphere(s * 0.45, 10), gold)
		for i in 5:
			var ang := TAU * i / 5.0
			var arm := PropUtil.mesh(star, PropUtil.cylinder(0.0, s * 0.4, s * 1.4, 4), gold, Vector3(sin(ang), cos(ang), 0) * s * 0.7, Vector3(0, 0, -rad_to_deg(ang)))
			arm.scale = Vector3(1.0, 1.0, 0.35)
		if star_light:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.8, 0.45)
			light.light_energy = 1.6
			light.omni_range = height * 1.6
			light.position = Vector3(0, star_y, 0)
			light.set_meta(PropUtil.GENERATED_META, true)
			add_child(light)

	PropUtil.cylinder_shape(self, radius * 0.55, height, Vector3(0, height * 0.5, 0))
