shader_type spatial;
render_mode cull_disabled;

void fragment() {
	float w = sin(UV.y * 52.0 - TIME * 1.65 + sin(UV.x * 26.0)) * 0.5 + 0.5;
	float glint = pow(w, 16.0) * 0.18;
	ALBEDO = mix(vec3(0.12, 0.34, 0.37), vec3(0.33, 0.62, 0.56), w * 0.36);
	ROUGHNESS = 0.32;
	METALLIC = 0.08;
	EMISSION = vec3(0.22, 0.48, 0.47) * glint;
}
