shader_type spatial;
// Energieschild: bolle bel met zeshoekjes en een felle rand (fresnel). "power" 0..1 laat hem vervagen.
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;

uniform vec3 col : source_color = vec3(0.3, 0.7, 1.0);
uniform float power = 1.0;
uniform float hit = 0.0;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float fres = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.5);
	vec2 uv = UV * vec2(48.0, 24.0);
	vec2 r = vec2(1.0, 1.732);
	vec2 h = r * 0.5;
	vec2 a = mod(uv, r) - h;
	vec2 b = mod(uv - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	float hex = smoothstep(0.38, 0.48, max(abs(gv.x) * 0.866 + abs(gv.y) * 0.5, abs(gv.y)));
	float wave = 0.5 + 0.5 * sin(lp.y * 3.0 - TIME * 3.0);
	float a2 = (fres * 1.6 + hex * 0.12 * (0.4 + 0.6 * wave) + hit * 0.6) * power;
	ALBEDO = col * a2;
}
