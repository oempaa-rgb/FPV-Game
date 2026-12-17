shader_type spatial;
// Thema-huid voor obstakels in de races (in plaats van het psychedelische patroon).
// mode: 0 voetbal, 1 basketbal, 2 waarschuwingsstrepen (geel/zwart), 3 roest, 4 steen,
//       5 karton met tape, 6 speelgoedplastic, 7 graffiti (felle vlekken)
uniform int mode = 0;
uniform vec4 col_a : source_color = vec4(1.0);
uniform vec4 col_b : source_color = vec4(0.05, 0.05, 0.06, 1.0);
uniform float scale = 1.0;

varying vec3 lp;
varying vec3 wp;

void vertex() {
	lp = VERTEX;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.1;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec3 c = col_a.rgb;
	float rough = 0.6;
	float metal = 0.0;
	vec3 n = normalize(lp);
	if (mode == 0) {
		// Voetbal: zwarte vlakjes op de 12 hoekpunten van een icosaëder
		float phi = 1.618034;
		vec3 vs[6] = vec3[](vec3(0, 1, phi), vec3(0, -1, phi), vec3(1, phi, 0), vec3(-1, phi, 0), vec3(phi, 0, 1), vec3(phi, 0, -1));
		float m = 0.0;
		for (int i = 0; i < 6; i++) {
			m = max(m, abs(dot(n, normalize(vs[i]))));
		}
		c = m > 0.93 ? col_b.rgb : col_a.rgb;
		rough = 0.45;
	} else if (mode == 1) {
		// Basketbal: oranje met zwarte naden
		float l = min(abs(n.x), min(abs(n.y), abs(abs(n.z) - 0.5 * (1.0 - n.y * n.y))));
		c = l < 0.035 ? col_b.rgb : col_a.rgb * (0.85 + 0.15 * noise(lp * 40.0 / scale));
		rough = 0.8;
	} else if (mode == 2) {
		// Geel/zwarte schuine strepen
		float st = fract((wp.x + wp.y + wp.z) * 1.3 / scale);
		c = st < 0.5 ? col_a.rgb : col_b.rgb;
		rough = 0.55;
	} else if (mode == 3) {
		// Roest: vlekkerig oranjebruin met kale metalen plekken
		float f = fbm(wp * 2.2 / scale);
		float f2 = fbm(wp * 7.0 / scale + 3.0);
		c = mix(col_a.rgb, col_b.rgb, smoothstep(0.35, 0.7, f));
		c *= 0.75 + 0.35 * f2;
		metal = f > 0.62 ? 0.6 : 0.1;
		rough = f > 0.62 ? 0.45 : 0.9;
	} else if (mode == 4) {
		// Steen: grijsbruin met spikkels en scheurtjes
		float f = fbm(wp * 1.8 / scale);
		float sp = noise(wp * 25.0 / scale);
		c = mix(col_a.rgb, col_b.rgb, f) * (0.8 + 0.3 * sp);
		rough = 0.95;
	} else if (mode == 5) {
		// Karton met een strook bruine tape over het midden
		float f = noise(wp * 18.0 / scale);
		c = col_a.rgb * (0.9 + 0.12 * f);
		if (abs(lp.x) < 0.12 * scale && n.y > 0.0) {
			c = col_b.rgb;
			rough = 0.3;
		} else {
			rough = 0.95;
		}
	} else if (mode == 6) {
		// Speelgoedplastic: glad en glimmend
		c = col_a.rgb;
		rough = 0.25;
	} else if (mode == 7) {
		// Graffiti: felle verfvlekken over een grijze ondergrond
		float f = fbm(wp * 1.4 / scale);
		float g = fbm(wp * 1.4 / scale + 7.3);
		vec3 paint = 0.5 + 0.5 * cos(6.2831 * (g * 1.5 + vec3(0.0, 0.33, 0.67)));
		c = mix(col_b.rgb, paint, smoothstep(0.45, 0.55, f));
		rough = 0.7;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
}
