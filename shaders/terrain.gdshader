shader_type spatial;
// Eiland-terrein: kleur per vertex (strand, gras, jungle, modder, paden) + rots op steile hellingen.
#include "res://shaders/noise_inc.gdshaderinc"

uniform float inv_scale = 1.0;
uniform vec3 rock_color : source_color = vec3(0.4, 0.38, 0.35);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = NORMAL;
}

void fragment() {
	vec3 p = wpos * inv_scale;
	float n = fbm3(p * vec3(0.25, 0.1, 0.25));
	float d = vnoise(p * 1.7);
	vec3 col = COLOR.rgb * (0.8 + 0.4 * n) * (0.92 + 0.16 * d);
	// Graspolletjes / bladeren-patroon
	col *= 0.93 + 0.14 * step(0.6, vnoise(p * vec3(4.0, 1.0, 4.0)));
	float slope = 1.0 - wnrm.y;
	vec3 rock = rock_color * (0.65 + 0.6 * fbm3(p * vec3(0.6, 2.2, 0.6) + 5.0));
	float rm = smoothstep(0.32, 0.55, slope + (n - 0.5) * 0.25);
	col = mix(col, rock, rm);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.85, rm);
}
