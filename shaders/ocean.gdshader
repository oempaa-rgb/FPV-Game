shader_type spatial;
// Tropische zee: golfjes, ondiep turquoise naar diep blauw (via een hoogtekaart van het eiland)
// en schuim langs de kust.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://shaders/noise_inc.gdshaderinc"

uniform float inv_scale = 1.0;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform vec4 map_rect = vec4(-400.0, -760.0, 800.0, 880.0); // x0, z0, breedte, diepte (whoop-eenheden)
uniform float h_min = -30.0;
uniform float h_max = 30.0;
uniform vec3 shallow : source_color = vec3(0.25, 0.85, 0.8);
uniform vec3 deep : source_color = vec3(0.02, 0.18, 0.4);
uniform vec3 foam_color : source_color = vec3(0.95, 0.98, 1.0);
uniform float water_level = 0.0;

varying vec3 wpos;

float ground(vec2 xz) {
	vec2 uv = (xz - map_rect.xy) / map_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return h_min;
	}
	return mix(h_min, h_max, texture(height_map, uv).r);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 p = wpos * inv_scale;
	float w = sin(p.x * 0.11 + TIME * 1.1) * 0.25 + sin(p.z * 0.09 + TIME * 0.8) * 0.3 + sin((p.x + p.z) * 0.21 + TIME * 1.7) * 0.1;
	VERTEX.y += w / inv_scale * 0.5;
}

void fragment() {
	vec3 p = wpos * inv_scale;
	float depth = water_level - ground(p.xz);
	// Ver landinwaarts ligt het water onder het terrein: weglaten, anders zie je het in de bunker.
	if (depth < -3.0) {
		discard;
	}
	float t = TIME;
	// Golf-normaal uit twee bewegende ruislagen
	float e = 0.6;
	float h0 = fbm3(vec3(p.x * 0.18 + t * 0.12, t * 0.05, p.z * 0.18));
	float hx = fbm3(vec3((p.x + e) * 0.18 + t * 0.12, t * 0.05, p.z * 0.18));
	float hz = fbm3(vec3(p.x * 0.18 + t * 0.12, t * 0.05, (p.z + e) * 0.18));
	vec3 n = normalize(vec3((h0 - hx) * 2.2, 1.0, (h0 - hz) * 2.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float sh = smoothstep(0.0, 9.0, depth);
	vec3 col = mix(shallow, deep, sh);
	// Kaustiek-achtige lichtvlekjes in ondiep water
	float caust = vnoise(vec3(p.x * 0.7 + t * 0.4, t * 0.3, p.z * 0.7));
	col += vec3(0.25, 0.3, 0.25) * smoothstep(0.7, 0.95, caust) * (1.0 - sh) * 0.6;
	// Schuim aan de kust
	float fn = vnoise(vec3(p.x * 0.8, t * 0.6, p.z * 0.8));
	float foam = smoothstep(0.9, 0.0, depth + sin(t * 1.5 + p.x * 0.05) * 0.25) * (0.55 + 0.45 * fn);
	foam += smoothstep(0.72, 0.95, fbm3(vec3(p.x * 0.3, t * 0.2, p.z * 0.3))) * 0.12 * sh;
	col = mix(col, foam_color, clamp(foam, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(mix(0.55, 0.97, sh) + foam, 0.0, 1.0);
	ROUGHNESS = mix(0.06, 0.6, clamp(foam, 0.0, 1.0));
	METALLIC = 0.15;
	SPECULAR = 0.6;
}
