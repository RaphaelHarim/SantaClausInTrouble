// Céu noturno natalino: degradê, estrelas cintilantes e lua (posicionada pela
// primeira DirectionalLight3D da cena).
shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.015, 0.025, 0.09);
uniform vec3 horizon_color : source_color = vec3(0.09, 0.13, 0.33);
uniform vec3 ground_color : source_color = vec3(0.03, 0.04, 0.09);
uniform float star_density : hint_range(0.0, 0.02) = 0.006;
uniform vec3 moon_color : source_color = vec3(1.0, 0.97, 0.86);
uniform float moon_size : hint_range(0.995, 0.99999) = 0.9993;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon_color, zenith_color, smoothstep(0.0, 0.65, h));
	col = mix(col, ground_color, 1.0 - smoothstep(-0.2, 0.0, h));

	if (!AT_CUBEMAP_PASS && h > -0.02) {
		vec3 p = d * 260.0;
		vec3 cell = floor(p);
		float r = hash31(cell);
		if (r < star_density) {
			vec3 f = fract(p) - 0.5;
			float tw = 0.6 + 0.4 * sin(TIME * (1.5 + r * 400.0) + r * 1000.0);
			float star = smoothstep(0.22, 0.0, length(f)) * tw;
			col += vec3(0.9, 0.93, 1.0) * star * smoothstep(-0.02, 0.2, h) * 1.4;
		}
	}

	if (LIGHT0_ENABLED) {
		float m = dot(d, LIGHT0_DIRECTION);
		float disc = smoothstep(moon_size, moon_size + 0.00025, m);
		float halo = pow(max(m, 0.0), 300.0) * 0.35 + pow(max(m, 0.0), 30.0) * 0.06;
		col += moon_color * (disc * 2.2 + halo);
	}

	COLOR = col;
}
