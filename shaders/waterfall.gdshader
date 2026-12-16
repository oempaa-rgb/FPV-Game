shader_type spatial;
// Vallend water: strepen die naar beneden schuiven, wit schuim, half doorzichtig.
render_mode cull_disabled, shadows_disabled;
#include "res://shaders/noise_inc.gdshaderinc"

uniform float inv_scale = 1.0;
uniform float speed = 6.0;
uniform vec3 tint : source_color = vec3(0.75, 0.9, 1.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = wpos * inv_scale;
	float t = TIME * speed;
	float s1 = vnoise(vec3(p.x * 2.2 + p.z * 2.2, p.y * 0.12 + t * 0.35, 0.0));
	float s2 = vnoise(vec3(p.x * 6.0 + p.z * 6.0, p.y * 0.4 + t * 0.9, 3.0));
	float streak = s1 * 0.6 + s2 * 0.4;
	vec3 col = mix(tint * 0.75, vec3(1.0), smoothstep(0.45, 0.8, streak));
	ALBEDO = col;
	EMISSION = col * 0.15;
	ALPHA = clamp(0.45 + streak * 0.55, 0.0, 0.95);
	ROUGHNESS = 0.2;
}
