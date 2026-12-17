shader_type sky;
// Ruimte: sterren, een nevel, een verre planeet met atmosfeer en de zon.

uniform vec3 planet_dir = vec3(-0.55, 0.25, -0.8);
uniform float planet_size = 0.32;

float h3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += vnoise(p) * a;
		p *= 2.1;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 col = vec3(0.004, 0.005, 0.012);
	// Nevel: paars/blauw met een oranje rand
	float neb = fbm(d * 2.2 + vec3(3.0));
	float band = exp(-pow(dot(d, normalize(vec3(0.3, 0.8, -0.4))) * 2.2, 2.0));
	float nv = smoothstep(0.45, 0.85, neb) * band;
	col += mix(vec3(0.12, 0.05, 0.22), vec3(0.05, 0.12, 0.3), fbm(d * 4.0)) * nv * 1.4;
	col += vec3(0.35, 0.12, 0.05) * smoothstep(0.62, 0.8, neb) * band * 0.6;
	// Sterren in twee lagen
	for (int k = 0; k < 2; k++) {
		float sc = k == 0 ? 160.0 : 380.0;
		vec3 p = d * sc;
		vec3 c = floor(p);
		float h = h3(c + float(k) * 17.0);
		if (h > (k == 0 ? 0.992 : 0.985)) {
			vec3 f = fract(p) - 0.5;
			float st = 1.0 - smoothstep(0.0, 0.35, length(f));
			vec3 tint = mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.7), h3(c + 3.0));
			col += tint * st * (k == 0 ? 3.0 : 1.2);
		}
	}
	// Zon
	vec3 ld = LIGHT0_DIRECTION;
	float sd = dot(d, ld);
	col += vec3(1.0, 0.95, 0.85) * pow(max(sd, 0.0), 1600.0) * 10.0;
	col += vec3(1.0, 0.7, 0.4) * pow(max(sd, 0.0), 12.0) * 0.12;
	// Planeet met atmosfeer, belicht door de zon
	vec3 pd = normalize(planet_dir);
	float pa = acos(clamp(dot(d, pd), -1.0, 1.0));
	if (pa < planet_size * 1.08) {
		// Normaal op de planeetbol benaderen vanuit de hoek
		vec3 side = normalize(d - pd * dot(d, pd));
		float r = clamp(pa / planet_size, 0.0, 1.0);
		vec3 pn = normalize(pd * -sqrt(max(1.0 - r * r, 0.0)) + side * r);
		pn = -pn;
		float lit = clamp(dot(-pn, -ld) * 0.5 + dot(pn, ld) * 0.5, 0.0, 1.0);
		lit = clamp(dot(normalize(pn), ld), 0.0, 1.0);
		float bands = fbm(vec3(pn.x * 3.0, pn.y * 12.0, pn.z * 3.0));
		vec3 surf = mix(vec3(0.55, 0.35, 0.2), vec3(0.85, 0.7, 0.5), bands);
		if (pa < planet_size) {
			col = surf * (0.03 + lit * 1.1);
		}
		float rim = smoothstep(planet_size * 0.85, planet_size, pa) * (1.0 - smoothstep(planet_size, planet_size * 1.08, pa));
		col += vec3(0.4, 0.6, 1.0) * rim * (0.15 + lit) * 0.8;
	}
	COLOR = col;
}
