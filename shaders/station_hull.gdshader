shader_type spatial;
// Romp van het ruimtestation: panelen (triplanair op de bol), donkere groeven op breedtegraden,
// rijen verlichte raampjes, de geul (trench) en de lenskrater.

uniform float inv_s = 1.0;
uniform vec3 trench_n = vec3(1.0, 0.0, 0.0);
uniform float trench_half = 0.05;
uniform vec3 crater_dir = vec3(0.0, 1.0, 0.0);
uniform float crater_ang = 0.2;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

float h3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void fragment() {
	vec3 n = normalize(lp);
	float rad = length(lp) * inv_s;
	vec3 w = lp * inv_s;
	vec3 a = abs(n);
	vec2 uv;
	float face;
	if (a.x > a.y && a.x > a.z) { uv = w.yz; face = 0.0; }
	else if (a.y > a.z) { uv = w.xz; face = 1.0; }
	else { uv = w.xy; face = 2.0; }
	// Grote platen met naden, kleinere platen erin
	vec2 c1 = floor(uv / 7.0);
	vec2 f1 = fract(uv / 7.0);
	float hb = h3(vec3(c1, face));
	vec2 c2 = floor(uv / 1.75);
	float hs = h3(vec3(c2, face + 4.0));
	float tone = 0.30 + 0.13 * hb + (hs - 0.5) * 0.06;
	float e1 = min(min(f1.x, 1.0 - f1.x), min(f1.y, 1.0 - f1.y));
	vec2 f2 = fract(uv / 1.75);
	float e2 = min(min(f2.x, 1.0 - f2.x), min(f2.y, 1.0 - f2.y));
	float seam = (1.0 - smoothstep(0.0, 0.025, e1)) * 0.55 + (1.0 - smoothstep(0.0, 0.03, e2)) * 0.18;
	vec3 col = vec3(tone) * vec3(0.93, 0.96, 1.0) * (1.0 - seam);
	// Sommige platen zijn donker (luiken, koelvlakken)
	if (hb > 0.9) col *= 0.45;
	// Groeven op vaste breedtegraden
	float lat = asin(clamp(n.y, -1.0, 1.0)) * rad;
	float g = abs(fract(lat / 36.0) - 0.5) * 36.0;
	float groove = 1.0 - smoothstep(0.6, 1.2, g);
	col *= 1.0 - groove * 0.55;
	// Raampjes: in sommige grote platen een rij lichtjes
	vec3 emit = vec3(0.0);
	if (hb > 0.72 && hb < 0.9) {
		vec2 wq = uv / 0.55;
		vec2 wc = floor(wq);
		vec2 wf = fract(wq);
		float row = step(0.35, f1.y) * step(f1.y, 0.45);
		float on = step(0.35, h3(vec3(wc, 9.0 + face)));
		float lit = step(0.25, wf.x) * step(wf.x, 0.75) * row * on;
		emit += vec3(1.0, 0.88, 0.62) * lit * 2.2;
	}
	// Lichtjes langs de groeven
	if (groove > 0.5) {
		float blink = step(0.85, fract(dot(uv, vec2(0.37, 0.21)) * 0.25));
		emit += vec3(1.0, 0.25, 0.15) * blink * groove * 1.5;
	}
	// ---- 2D-details (in plaats van losse 3D-objecten) ----
	// Gele/zwarte waarschuwingsstrepen langs de randen van de groeven
	float edge = smoothstep(1.2, 1.5, g) * (1.0 - smoothstep(1.5, 2.1, g));
	float hz = step(0.5, fract((uv.x + uv.y) * 0.9));
	col = mix(col, mix(vec3(0.08), vec3(0.85, 0.62, 0.1), hz), edge * 0.85);
	// Ventilatieroosters: fijne donkere lamellen op sommige platen
	if (hb > 0.12 && hb < 0.2) {
		float slat = step(0.5, fract(f1.x * 14.0));
		float inside = step(0.2, f1.y) * step(f1.y, 0.8) * step(0.2, f1.x) * step(f1.x, 0.8);
		col *= 1.0 - slat * inside * 0.5;
	}
	// Grote geschilderde markeringen: pijlen en nummerblokken op enkele platen
	if (hb > 0.2 && hb < 0.245) {
		float ch = abs(fract(f1.y * 3.0) - 0.5) * 2.0;
		float arrow = step(abs(f1.x - 0.5 - (ch - 0.5) * 0.25), 0.07) * step(0.15, f1.y) * step(f1.y, 0.85);
		col = mix(col, vec3(0.75, 0.75, 0.72), arrow * 0.8);
	}
	// Lichtpuntjes in een raster die rustig pulseren (landingsvelden, dekken)
	if (hb > 0.5 && hb < 0.56) {
		vec2 lq = fract(f1 * 5.0) - 0.5;
		float dot_l = 1.0 - smoothstep(0.05, 0.11, length(lq));
		float pulse = 0.5 + 0.5 * sin(TIME * 2.0 + (f1.x + f1.y) * 8.0 + hb * 40.0);
		emit += vec3(0.35, 0.8, 1.0) * dot_l * (0.4 + 1.6 * pulse);
	}
	// Looplichtjes langs de lengtegraden: oranje streepjes die rondlopen
	float lon_c = abs(fract(atan(n.z, n.x) * rad / 24.0) - 0.5) * 24.0;
	float run = (1.0 - smoothstep(0.1, 0.25, lon_c)) * step(0.82, fract(lat * 0.25 - TIME * 0.6));
	emit += vec3(1.0, 0.55, 0.15) * run * 1.8 * (1.0 - groove);
	// De geul: bodem donkerder met een lichtstreep in het midden
	float td = abs(dot(n, trench_n)) * rad;
	if (td < trench_half) {
		col *= 0.55;
		float mid = 1.0 - smoothstep(0.1, 0.35, td);
		float dash = step(0.5, fract(lat / 3.0 + uv.x * 0.0));
		emit += vec3(1.0, 0.55, 0.2) * mid * dash * 2.0;
	}
	// Lenskrater: concentrische ringen, donker, met een gloeiende kern
	float ca = acos(clamp(dot(n, crater_dir), -1.0, 1.0));
	if (ca < crater_ang) {
		float r = ca * rad;
		float rings = abs(fract(r / 3.0) - 0.5);
		col = mix(col, vec3(0.16, 0.17, 0.19) * (0.8 + rings * 0.6), 0.85);
		float spokes = abs(fract(atan(n.z - crater_dir.z, n.x - crater_dir.x) * 12.0 / 6.2831) - 0.5);
		col *= 1.0 - (1.0 - smoothstep(0.0, 0.04, spokes)) * 0.4;
		emit += vec3(1.0, 0.2, 0.1) * (1.0 - smoothstep(0.0, 6.0, r)) * 3.0;
		emit += vec3(1.0, 0.35, 0.15) * (1.0 - smoothstep(0.0, 0.25, abs(r - crater_ang * rad * 0.97))) * 1.5;
	}
	ALBEDO = col;
	METALLIC = 0.55;
	ROUGHNESS = 0.5 + hb * 0.25;
	EMISSION = emit;
}
