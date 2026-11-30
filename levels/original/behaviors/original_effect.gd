class_name OriginalEffect
extends CPUParticles3D
## Efeito de partículas dos jogos originais (effects\*.txt), com quadros da
## folha maps\effects.dds (grade 8×8 de 64 px).
##
## Campos: Emmision_Speed (s entre partículas), Particle_Lifetime,
## Lifetime_Randomize, First/Last_Frame, Fadein/Fadeout_Time,
## Start/End_Color_ARGB, Start/End_Size, Init_Dir_Theta, Gravitation.

const GRID := 8

static var _materials := {}  # assets -> StandardMaterial3D


static func parse(text: String) -> Dictionary:
	var out := {}
	for line in text.split("\n"):
		var parts := line.strip_edges().split("\t", false)
		if parts.size() >= 2:
			out[parts[0].strip_edges()] = parts[parts.size() - 1].strip_edges()
	return out


## Cria o efeito descrito em [param path] (ex.: "effects\\waypoint.txt").
static func create(assets: OriginalAssets, path: String, area_radius: float = 0.5, one_shot_burst: bool = false) -> OriginalEffect:
	var text := assets.archive.read_text(path)
	if text == "":
		return null
	var p := parse(text)
	var e := OriginalEffect.new()
	e.name = "Effect"
	var interval := maxf(_f(p, "Emmision_Speed", 0.1), 0.005)
	var life := maxf(_f(p, "Particle_Lifetime", 1.0), 0.05)
	e.lifetime = life
	e.amount = clampi(int(ceil(life / interval)), 1, 200)
	e.randomness = clampf(_f(p, "Lifetime_Randomize", 0.0), 0.0, 1.0)
	e.lifetime_randomness = e.randomness
	e.one_shot = one_shot_burst
	if one_shot_burst:
		e.explosiveness = 0.9
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	e.emission_sphere_radius = maxf(area_radius, 0.05)
	e.direction = Vector3.UP
	e.spread = rad_to_deg(_f(p, "Init_Dir_Theta", 0.3))
	e.initial_velocity_min = 0.2
	e.initial_velocity_max = 0.6
	e.gravity = _vec(p.get("Gravitation", "0 0 0"))
	var start_size := _f(p, "Start_Size", 1.0)
	var end_size := _f(p, "End_Size", start_size)
	var curve := Curve.new()
	curve.max_value = maxf(1.0, end_size / maxf(start_size, 0.01))
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, end_size / maxf(start_size, 0.01)))
	e.scale_amount_curve = curve
	var c0 := _argb(p.get("Start_Color_ARGB", "255 255 255 255"))
	var c1 := _argb(p.get("End_Color_ARGB", "255 255 255 255"))
	var grad := Gradient.new()
	var fin := clampf(_f(p, "Fadein_Time", 0.0) / life, 0.0, 0.5)
	var fout := clampf(_f(p, "Fadeout_Time", 0.0) / life, 0.0, 0.5)
	grad.set_color(0, Color(c0, 0.0 if fin > 0.0 else c0.a))
	grad.set_offset(0, 0.0)
	grad.set_color(1, Color(c1, 0.0 if fout > 0.0 else c1.a))
	grad.set_offset(1, 1.0)
	if fin > 0.0:
		grad.add_point(fin, c0.lerp(c1, fin))
	if fout > 0.0:
		grad.add_point(1.0 - fout, c0.lerp(c1, 1.0 - fout))
	e.color_ramp = grad
	var first := int(_f(p, "First_Frame", 0))
	var last := maxi(int(_f(p, "Last_Frame", first)), first)
	var total := float(GRID * GRID)
	e.anim_offset_min = first / total
	e.anim_offset_max = (last + 1) / total - 0.0005
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * start_size
	quad.material = _material(assets)
	e.mesh = quad
	return e


static func _material(assets: OriginalAssets) -> StandardMaterial3D:
	if _materials.has(assets):
		return _materials[assets]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.particles_anim_h_frames = GRID
	m.particles_anim_v_frames = GRID
	m.particles_anim_loop = false
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	m.albedo_texture = assets.get_texture("effects")
	_materials[assets] = m
	return m


static func _f(p: Dictionary, key: String, default: float) -> float:
	return String(p.get(key, str(default))).to_float() if p.has(key) else default


static func _vec(s: String) -> Vector3:
	var v := s.split(" ", false)
	if v.size() < 3:
		return Vector3.ZERO
	return Vector3(v[0].to_float(), v[1].to_float(), -v[2].to_float())


static func _argb(s: String) -> Color:
	var v := s.split(" ", false)
	if v.size() < 4:
		return Color.WHITE
	return Color(v[1].to_float() / 255.0, v[2].to_float() / 255.0, v[3].to_float() / 255.0, v[0].to_float() / 255.0)
