shader_type sky;
// Survival-lucht met dagverloop: kleurverloop, zon, en 's nachts sterren en een volle maan.

uniform vec3 top_color = vec3(0.25, 0.3, 0.62);
uniform vec3 horizon_color = vec3(1.0, 0.62, 0.42);
uniform vec3 ground_color = vec3(0.2, 0.22, 0.2);
uniform vec3 sun_dir = vec3(0.0, 0.2, 1.0);
uniform vec3 sun_color = vec3(1.0, 0.7, 0.45);
uniform float sun_vis = 1.0;
uniform vec3 moon_dir = vec3(0.4, 0.64, 0.65);
uniform float night = 0.0;
uniform float time_s = 0.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, clamp(pow(max(h, 0.0), 0.55), 0.0, 1.0));
	if (h < 0.0) {
		col = mix(horizon_color, ground_color, clamp(-h * 5.0, 0.0, 1.0));
	}
	// Zon: schijf met gloed
	vec3 sd = normalize(sun_dir);
	float sa = dot(d, sd);
	col += sun_color * (smoothstep(0.9985, 0.9993, sa) * 6.0 + pow(max(sa, 0.0), 60.0) * 0.6 + pow(max(sa, 0.0), 6.0) * 0.12) * sun_vis;
	// Sterren (alleen boven de horizon, twinkelen)
	if (night > 0.01 && h > 0.0) {
		vec3 q = floor(d * 260.0);
		float r = hash(q);
		float star = step(0.9965, r) * (0.6 + 0.4 * sin(time_s * (2.0 + r * 8.0) + r * 40.0));
		float big = step(0.9993, r);
		col += vec3(0.85, 0.9, 1.0) * (star * 1.4 + big * 2.0) * night * smoothstep(0.0, 0.2, h);
	}
	// Volle maan: lichte schijf met wat donkere vlekken en een zachte halo
	vec3 md = normalize(moon_dir);
	float ma = dot(d, md);
	if (night > 0.01) {
		float disc = smoothstep(0.99905, 0.99925, ma);
		vec3 lp = d - md * ma;
		float spots = hash(floor(lp * 900.0)) * 0.12 + hash(floor(lp * 300.0 + 3.0)) * 0.18;
		col += vec3(1.0, 0.97, 0.88) * disc * (2.6 - spots * 2.0) * night;
		col += vec3(0.55, 0.65, 1.0) * (pow(max(ma, 0.0), 300.0) * 0.5 + pow(max(ma, 0.0), 20.0) * 0.08) * night;
	}
	COLOR = col;
}
