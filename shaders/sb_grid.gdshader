shader_type spatial;
// Vloer van de simulator: zwart met een neon-raster en felle baanranden.
render_mode unshaded, shadows_disabled;

uniform vec3 line_col : source_color = vec3(0.15, 0.6, 1.0);
uniform vec3 lane_col : source_color = vec3(0.3, 0.95, 1.0);
uniform float cell = 1.0;
uniform float lane_half = 5.0;
uniform float inv_s = 1.0;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Anti-aliased rasterlijnen: dunne lijnen vervagen als ze kleiner dan een pixel worden.
float lines(vec2 p, float c, float w) {
	vec2 q = p / c;
	vec2 fw = max(fwidth(q), vec2(0.0001));
	vec2 g = abs(fract(q - 0.5) - 0.5);
	vec2 wl = vec2(w / c);
	vec2 l = 1.0 - smoothstep(wl, wl + fw * 1.5, g);
	vec2 fade = clamp(1.0 - (fw - wl) * 4.0, 0.0, 1.0);
	return max(l.x * fade.x, l.y * fade.y);
}

void fragment() {
	vec2 p = wp.xz * inv_s;
	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(20.0, 140.0, dist * inv_s);
	float l1 = lines(p, cell, 0.03) * 0.35;
	float l5 = lines(p, cell * 5.0, 0.05) * 0.8;
	float ew = 0.06 + fwidth(p.x) * 1.5;
	float edge = (1.0 - smoothstep(0.0, ew, abs(abs(p.x) - lane_half))) * clamp(0.08 / ew, 0.0, 1.0);
	float inside = step(abs(p.x), lane_half);
	vec3 c = vec3(0.01, 0.015, 0.03) + line_col * (l1 + l5) * fade * (0.35 + 0.65 * inside);
	c += lane_col * edge * 1.8 * (0.2 + 0.8 * fade);
	// Lichtpuls die over de baan naar je toe rolt
	float pulse = pow(0.5 + 0.5 * sin(p.y * 0.25 + TIME * 6.0), 12.0) * inside * fade;
	c += lane_col * pulse * 0.25;
	ALBEDO = c;
}
