shader_type spatial;
// Bladeren, varens, gras en palmbladeren: kleur per instantie, zachte wind, licht schijnt erdoorheen.
render_mode cull_disabled;
#include "res://shaders/noise_inc.gdshaderinc"

uniform float wind = 0.08;
uniform float inv_scale = 1.0;
uniform float translucency = 0.35;
uniform float variation = 0.25;

varying vec3 wpos;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * inv_scale;
	float k = max(VERTEX.y, 0.0);
	float t = TIME;
	VERTEX.x += sin(t * 1.3 + w.x * 0.15 + w.z * 0.1) * wind * k;
	VERTEX.z += cos(t * 1.05 + w.z * 0.13 + w.x * 0.05) * wind * 0.7 * k;
	VERTEX.y += sin(t * 2.1 + w.x * 0.4) * wind * 0.25 * k;
	wpos = w;
}

void fragment() {
	float n = vnoise(wpos * 1.3);
	vec3 col = COLOR.rgb * (1.0 - variation * 0.5 + variation * n);
	ALBEDO = col;
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = col * translucency;
}
