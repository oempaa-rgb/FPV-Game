shader_type spatial;
// Verweerd materiaal voor het eiland: kleur uit de vertex-kleur (rgb), mos-hoeveelheid in alpha.
// Ruis in wereldcoördinaten, dus geen UV's nodig: vlekken, vuilstrepen, roest, houtnerf en mos.
#include "res://shaders/noise_inc.gdshaderinc"

uniform float inv_scale = 1.0;
uniform float roughness = 0.85;
uniform float metallic = 0.0;
uniform float grime = 0.5;
uniform float rust = 0.0;
uniform float grain = 0.0;
uniform float speckle = 0.0;
uniform float variation = 0.35;
uniform vec3 moss_color : source_color = vec3(0.22, 0.4, 0.12);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = wpos * inv_scale;
	float n = fbm3(p * 0.9);
	vec3 col = COLOR.rgb * (1.0 - variation * 0.5 + variation * n);
	// Houtnerf: fijne strepen langs de langste as (benaderd met twee richtingen)
	if (grain > 0.0) {
		float g = vnoise(vec3(p.x * 0.6, p.y * 9.0, p.z * 0.6)) * 0.5 + vnoise(vec3(p.x * 9.0, p.y * 0.6, p.z * 9.0)) * 0.5;
		col *= 1.0 - grain * 0.35 * smoothstep(0.35, 0.8, g);
	}
	// Spikkels (beton, steen)
	if (speckle > 0.0) {
		float sp = vnoise(p * 14.0);
		col *= 1.0 - speckle * 0.3 * step(0.78, sp);
	}
	// Vuilstrepen die naar beneden lopen
	float streak = vnoise(vec3(p.x * 3.0, p.y * 0.25, p.z * 3.0));
	col *= 1.0 - grime * 0.5 * smoothstep(0.5, 0.92, streak) * (1.0 - abs(wnrm.y));
	col *= 1.0 - grime * 0.25 * smoothstep(0.55, 0.85, fbm3(p * 2.1 + 4.0));
	// Roest
	float rn = fbm3(p * 1.8 + 7.0);
	float r = rust * smoothstep(0.48, 0.72, rn + (1.0 - wnrm.y) * 0.05);
	col = mix(col, vec3(0.42, 0.19, 0.07) * (0.7 + 0.6 * n), r);
	// Mos: bovenkanten eerst, daarna vlekken op de zijkanten
	float moss = COLOR.a;
	float mn = fbm3(p * 0.7 + 3.0);
	float m = moss * smoothstep(0.1, 0.7, wnrm.y * 0.8 + mn * 0.9 - 0.3);
	m = max(m, moss * 0.8 * smoothstep(0.58, 0.78, mn) * (1.0 - max(wnrm.y, 0.0)));
	m = clamp(m * 1.3, 0.0, 1.0);
	vec3 mc = moss_color * (0.65 + 0.7 * fbm3(p * 3.0 + 11.0));
	col = mix(col, mc, m);
	ALBEDO = col;
	ROUGHNESS = mix(clamp(roughness + r * 0.3, 0.0, 1.0), 0.95, m);
	METALLIC = metallic * (1.0 - m) * (1.0 - r * 0.7);
}
