shader_type spatial;
// Eindeloze grond van de zwerm-arena: zand, aarde, mosplekken en korrels (wereld-coördinaten,
// dus het patroon schuift niet mee als het grondvlak met de drone meeverhuist).
#include "res://shaders/noise_inc.gdshaderinc"
uniform float inv_scale = 1.0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = wp * inv_scale;
	float n1 = fbm3(vec3(p.x * 0.025, 0.0, p.z * 0.025));
	float n2 = fbm3(vec3(p.x * 0.22, 1.0, p.z * 0.22));
	float n3 = vnoise(vec3(p.x * 2.4, 2.0, p.z * 2.4));
	float n4 = fbm3(vec3(p.x * 0.045, 3.0, p.z * 0.045));
	vec3 sand = vec3(0.66, 0.5, 0.34);
	vec3 soil = vec3(0.34, 0.23, 0.15);
	vec3 moss = vec3(0.24, 0.36, 0.12);
	vec3 c = mix(sand, soil, smoothstep(0.38, 0.62, n1));
	c = mix(c, moss, smoothstep(0.6, 0.72, n4) * 0.75);
	c *= 0.8 + 0.35 * n2;
	c = mix(c, vec3(0.85, 0.76, 0.62), step(0.8, n3) * 0.55);
	c = mix(c, c * 0.55, step(n3, 0.12) * 0.5);
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
