@tool
class_name MaterialLibrary
extends RefCounted
## Biblioteca central de materiais procedurais (cacheados e compartilhados).
##
## Compartilhar instâncias de material reduz trocas de estado na GPU e
## mantém a identidade visual consistente. Para trocar por texturas
## licenciadas no futuro, basta alterar a fábrica aqui.

enum Surface { COBBLE, STONE, BRICK, ROOF_TILE, WOOD, PLASTER, SNOW, ICE, IRON, PAINTED_WOOD, EVERGREEN }

const SURFACE_SHADER := preload("res://assets/shaders/surface.gdshader")

static var _surface_cache: Dictionary = {}
static var _flat_cache: Dictionary = {}


## Material procedural de superfície. [param tint] multiplica as cores base.
static func surface(kind: Surface, tint: Color = Color.WHITE, snow: float = -1.0) -> ShaderMaterial:
	var key := "%d|%s|%.2f" % [kind, tint.to_html(), snow]
	if _surface_cache.has(key):
		return _surface_cache[key]
	var m := ShaderMaterial.new()
	m.shader = SURFACE_SHADER
	var p := _surface_params(kind)
	for name: String in p:
		var v: Variant = p[name]
		if v is Color and name != "mortar_color":
			v = (v as Color) * tint
		m.set_shader_parameter(name, v)
	if snow >= 0.0:
		m.set_shader_parameter("snow_amount", snow)
	_surface_cache[key] = m
	return m


## Material simples (StandardMaterial3D) — peças pequenas, emissivos etc.
static func flat(color: Color, roughness: float = 0.8, metallic: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [color.to_html(), roughness, metallic, emission]
	if _flat_cache.has(key):
		return _flat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_flat_cache[key] = m
	return m


static func _surface_params(kind: Surface) -> Dictionary:
	match kind:
		Surface.COBBLE:
			return {"pattern": 0, "color_a": Color(0.58, 0.6, 0.68), "color_b": Color(0.42, 0.45, 0.56),
				"mortar_color": Color(0.17, 0.18, 0.24), "pattern_scale": 1.15, "roughness_value": 0.82, "snow_amount": 0.3}
		Surface.STONE:
			return {"pattern": 0, "color_a": Color(0.5, 0.52, 0.58), "color_b": Color(0.36, 0.38, 0.46),
				"mortar_color": Color(0.2, 0.2, 0.25), "pattern_scale": 0.55, "roughness_value": 0.9, "snow_amount": 0.3}
		Surface.BRICK:
			return {"pattern": 1, "color_a": Color(0.62, 0.27, 0.2), "color_b": Color(0.46, 0.2, 0.17),
				"mortar_color": Color(0.55, 0.52, 0.5), "pattern_scale": 1.0, "roughness_value": 0.9, "snow_amount": 0.55}
		Surface.ROOF_TILE:
			return {"pattern": 2, "color_a": Color(0.3, 0.36, 0.55), "color_b": Color(0.22, 0.27, 0.44),
				"mortar_color": Color(0.08, 0.09, 0.14), "pattern_scale": 1.0, "roughness_value": 0.7, "snow_amount": 0.55,
				"object_space": true, "swap_uv": true}
		Surface.WOOD:
			return {"pattern": 3, "color_a": Color(0.5, 0.33, 0.2), "color_b": Color(0.36, 0.22, 0.13),
				"mortar_color": Color(0.12, 0.08, 0.05), "pattern_scale": 1.0, "roughness_value": 0.8, "snow_amount": 0.35}
		Surface.PAINTED_WOOD:
			return {"pattern": 3, "color_a": Color(0.92, 0.9, 0.86), "color_b": Color(0.8, 0.78, 0.74),
				"mortar_color": Color(0.5, 0.5, 0.52), "pattern_scale": 1.0, "roughness_value": 0.6, "snow_amount": 0.4}
		Surface.PLASTER:
			return {"pattern": 4, "color_a": Color(0.86, 0.8, 0.68), "color_b": Color(0.78, 0.7, 0.58),
				"mortar_color": Color(0.5, 0.45, 0.4), "pattern_scale": 1.0, "roughness_value": 0.95, "snow_amount": 0.2}
		Surface.SNOW:
			return {"pattern": 5, "color_a": Color(0.9, 0.93, 1.0), "color_b": Color(0.85, 0.89, 0.98),
				"mortar_color": Color(0.8, 0.85, 0.95), "pattern_scale": 1.0, "roughness_value": 0.6, "snow_amount": 1.0,
				"bump_strength": 0.6}
		Surface.ICE:
			return {"pattern": 4, "color_a": Color(0.62, 0.82, 0.98), "color_b": Color(0.5, 0.72, 0.95),
				"mortar_color": Color(0.4, 0.6, 0.85), "pattern_scale": 1.0, "roughness_value": 0.08, "snow_amount": 0.0,
				"bump_strength": 0.2}
		Surface.IRON:
			return {"pattern": 4, "color_a": Color(0.12, 0.12, 0.14), "color_b": Color(0.09, 0.09, 0.1),
				"mortar_color": Color(0.05, 0.05, 0.05), "pattern_scale": 1.0, "roughness_value": 0.45, "snow_amount": 0.5,
				"bump_strength": 0.2}
		Surface.EVERGREEN:
			return {"pattern": 4, "color_a": Color(0.1, 0.32, 0.18), "color_b": Color(0.06, 0.22, 0.13),
				"mortar_color": Color(0.03, 0.1, 0.05), "pattern_scale": 2.0, "roughness_value": 0.9, "snow_amount": 0.22}
	return {}
