shader_type spatial;
// Regenboog-swirl die door de tijd heen schuift. Voor paddenstoelen, portalen, lava lamps…

uniform float swirl_scale = 1.0;
uniform float speed = 1.0;
uniform float glow = 1.4;
uniform float saturation = 0.85;

varying vec3 world_pos;

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = world_pos * swirl_scale;
	float t = TIME * speed;
	float h = fract(p.x * 0.31 + p.y * 0.23 + p.z * 0.27 + t * 0.15 + sin(p.y * 2.3 + t) * 0.15 + cos(p.x * 1.7 - t * 0.7) * 0.1);
	vec3 col = hsv2rgb(vec3(h, saturation, 1.0));
	float bands = 0.55 + 0.45 * sin((p.x + p.z) * 9.0 + p.y * 5.0 + t * 3.0);
	ALBEDO = col * 0.25;
	EMISSION = col * bands * glow;
	ROUGHNESS = 0.4;
}
