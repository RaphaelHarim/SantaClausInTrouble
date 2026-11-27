// Superfície procedural com neve — usada por todos os blocos/cenários.
// Padrões: 0 = pedras (calçamento), 1 = tijolos, 2 = telhas, 3 = madeira, 4 = liso, 5 = neve
// Projeção por eixo dominante da normal (box mapping) em coordenadas de mundo
// (ou de objeto), então a textura não estica ao redimensionar os blocos.
// Relevo via "bump mapping" por derivadas (sem precisar de tangentes/UVs).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform int pattern = 0;
uniform vec3 color_a : source_color = vec3(0.55, 0.57, 0.63);
uniform vec3 color_b : source_color = vec3(0.40, 0.43, 0.52);
uniform vec3 mortar_color : source_color = vec3(0.16, 0.17, 0.22);
uniform float pattern_scale = 1.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;
uniform float bump_strength = 1.0;
uniform float snow_amount : hint_range(0.0, 1.0) = 0.35;
uniform vec3 snow_color : source_color = vec3(0.88, 0.92, 1.0);
uniform bool object_space = false;
uniform bool swap_uv = false;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;

varying vec3 p_pos;
varying vec3 p_nrm;
varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	p_pos = object_space ? VERTEX : w_pos;
	p_nrm = object_space ? NORMAL : w_nrm;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

// x = máscara da peça (1 = peça, 0 = rejunte), y = variação aleatória, z = "altura"
vec3 cobble(vec2 uv) {
	vec2 c = floor(uv);
	vec2 f = fract(uv);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 id = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(c + g) * 0.7 + 0.15;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; id = c + g; }
			else if (d < d2) { d2 = d; }
		}
	}
	float edge = sqrt(d2) - sqrt(d1);
	float mask = smoothstep(0.04, 0.14, edge);
	return vec3(mask, hash12(id), smoothstep(0.0, 0.45, edge));
}

vec3 bricks(vec2 uv) {
	vec2 size = vec2(0.5, 0.22);
	vec2 b = uv / size;
	float row = floor(b.y);
	b.x += mod(row, 2.0) * 0.5;
	vec2 f = fract(b);
	vec2 id = floor(b);
	vec2 dist = min(f, 1.0 - f) * size;
	float m = min(dist.x, dist.y);
	float mask = smoothstep(0.008, 0.02, m);
	return vec3(mask, hash12(id), smoothstep(0.0, 0.05, m));
}

vec3 tiles(vec2 uv) {
	vec2 size = vec2(0.42, 0.3);
	vec2 b = uv / size;
	float row = floor(b.y);
	b.x += mod(row, 2.0) * 0.5;
	vec2 f = fract(b);
	vec2 id = floor(b);
	float side = min(f.x, 1.0 - f.x) * size.x;
	float round_bottom = f.y - 0.18 * (1.0 - sin(f.x * 3.14159));
	float mask = smoothstep(0.0, 0.06, round_bottom) * smoothstep(0.004, 0.012, side);
	return vec3(mask, hash12(id), mix(0.4, 1.0, f.y));
}

vec3 planks(vec2 uv) {
	float w = 0.28;
	float row = floor(uv.y / w);
	float f = fract(uv.y / w);
	float offset = hash12(vec2(row, 3.0)) * 7.0;
	float seg = floor((uv.x + offset) / 2.2);
	float fx = fract((uv.x + offset) / 2.2);
	float m = min(min(f, 1.0 - f) * w, min(fx, 1.0 - fx) * 2.2);
	float mask = smoothstep(0.004, 0.012, m);
	float grain = fbm(vec2(uv.x * 0.8, uv.y * 22.0) + row * 13.0);
	return vec3(mask, hash12(vec2(row, seg)) * 0.6 + grain * 0.4, smoothstep(0.0, 0.03, m));
}

void fragment() {
	vec3 n = normalize(p_nrm);
	vec3 an = abs(n);
	vec2 uv;
	if (an.y >= an.x && an.y >= an.z) { uv = p_pos.xz; }
	else if (an.x >= an.z) { uv = p_pos.zy; }
	else { uv = p_pos.xy; }
	if (swap_uv) { uv = uv.yx; }
	uv *= pattern_scale;

	vec3 pat = vec3(1.0, fbm(uv * 1.5), 1.0);
	if (pattern == 0) { pat = cobble(uv * 2.4); }
	else if (pattern == 1) { pat = bricks(uv); }
	else if (pattern == 2) { pat = tiles(uv); }
	else if (pattern == 3) { pat = planks(uv); }

	float detail = fbm(uv * 4.0);
	vec3 piece = mix(color_a, color_b, pat.y) * (0.82 + 0.36 * detail);
	if (pattern == 2) { piece *= pat.z; }
	vec3 albedo = mix(mortar_color, piece, pat.x);
	float rough = roughness_value;
	float height = pat.x * pat.z;

	// Neve: superfícies voltadas para cima, em manchas e acumulada nos rejuntes.
	float up = smoothstep(0.35, 0.85, w_nrm.y);
	float patches = smoothstep(0.5, 0.62, fbm(w_pos.xz * 0.45) + snow_amount * 0.55 - 0.1);
	float in_gaps = (1.0 - pat.x) * smoothstep(0.1, 0.4, snow_amount);
	float snow = clamp(max(patches * snow_amount * 1.6, in_gaps), 0.0, 1.0) * up;
	if (pattern == 5) { snow = 1.0; }
	snow = clamp(snow, 0.0, 1.0);

	albedo = mix(albedo, snow_color * (0.93 + 0.07 * detail), snow);
	rough = mix(rough, 0.55, snow);
	height = mix(height, 1.0, snow);

	// Brilhos da neve dependentes do ângulo de visão.
	vec2 cell = floor(w_pos.xz * 38.0 + w_pos.y * 17.0);
	float h = hash12(cell);
	float glint = step(0.96, fract(h * 7.31 + dot(VIEW, vec3(1.7, 2.3, 1.1)) * 1.6)) * step(0.93, h);
	EMISSION = emission_color * emission_energy + snow_color * glint * snow * 0.6;

	// Relevo por derivadas (Mikkelsen, "bump mapping unparametrized surfaces").
	float hb = height * 0.035 * bump_strength;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(hb) * r1 + dFdy(hb) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);

	ALBEDO = albedo;
	ROUGHNESS = rough;
	AO = mix(0.55, 1.0, max(pat.x * pat.z, snow));
	AO_LIGHT_AFFECT = 0.4;
}
