shader_type spatial;
// Hologram-blokken in de Starbreaker-simulator: doorschijnend, felle randen, scanlijnen.
// Werkt met een eenheidskubus die via de node-schaal op maat wordt gemaakt.
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;

uniform vec3 col : source_color = vec3(1.0, 0.4, 0.2);
uniform float fill = 0.10;
uniform float edge_w = 0.07;
uniform float glow = 1.6;

varying vec3 lp;
varying vec3 sz;

void vertex() {
	lp = VERTEX;
	sz = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	vec3 d = (0.5 - abs(lp)) * sz;
	float mn = min(d.x, min(d.y, d.z));
	float mx = max(d.x, max(d.y, d.z));
	float mid = d.x + d.y + d.z - mn - mx;
	float e = 1.0 - smoothstep(0.0, edge_w, mid);
	float grid = 0.0;
	vec3 w = lp * sz;
	vec3 g = abs(fract(w / 0.5) - 0.5);
	grid = (1.0 - smoothstep(0.0, 0.04, min(g.x, min(g.y, g.z)))) * 0.18;
	float scan = 0.55 + 0.45 * sin(w.y * 9.0 - TIME * 5.0);
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(0.6, 5.0, dist);
	// Ver weg: vooral de randen, nauwelijks vulling (anders smelten de rijen samen)
	float far = 1.0 - smoothstep(18.0, 80.0, dist);
	float a = (fill * scan + grid * 0.6) * (0.25 + 0.75 * far) + e * glow * (0.35 + 0.65 * far) + near * 0.25;
	ALBEDO = col * a;
}
