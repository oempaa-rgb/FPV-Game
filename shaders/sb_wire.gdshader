shader_type spatial;
// Draadmodel-hologram (verre bol van het Sterrenfort, hekken van de baan).
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;

uniform vec3 col : source_color = vec3(1.0, 0.25, 0.2);
uniform float density = 24.0;
uniform float strength = 0.5;
uniform bool sphere = false;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 uv = UV * density;
	vec2 g = abs(fract(uv - 0.5) - 0.5);
	float l = 1.0 - smoothstep(0.0, 0.05, min(g.x, g.y));
	float a = l * strength;
	if (sphere) {
		// Geul rond de evenaar en een krater
		float trench = 1.0 - smoothstep(0.0, 0.012, abs(UV.y - 0.5));
		a += trench * 1.2;
		vec3 n = normalize(lp);
		float crater = 1.0 - smoothstep(0.0, 0.02, abs(distance(n, normalize(vec3(0.5, 0.45, 0.7))) - 0.28));
		a += crater * 1.5;
		a *= 0.5 + 0.5 * sin(TIME * 1.5 + UV.y * 40.0) * 0.3 + 0.35;
	}
	ALBEDO = col * a;
}
