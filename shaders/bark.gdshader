shader_type spatial;
// Boomschors: verticale groeven, mos aan één kant en onderaan.
#include "res://shaders/noise_inc.gdshaderinc"

uniform float inv_scale = 1.0;
uniform vec3 moss_color : source_color = vec3(0.2, 0.36, 0.1);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = wpos * inv_scale;
	float groove = vnoise(vec3(p.x * 2.5, p.y * 0.2, p.z * 2.5)) * 0.6 + vnoise(vec3(p.x * 7.0, p.y * 0.6, p.z * 7.0)) * 0.4;
	vec3 col = COLOR.rgb * (0.6 + 0.6 * groove);
	float m = COLOR.a * smoothstep(0.35, 0.7, fbm3(p * 0.5) + wnrm.z * 0.25 + max(wnrm.y, 0.0) * 0.5);
	col = mix(col, moss_color * (0.7 + 0.5 * groove), m);
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
