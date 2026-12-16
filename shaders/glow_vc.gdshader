shader_type spatial;
// Lichtgevend (neon, schermen, lampen) met kleur uit de vertex-kleur; alpha = sterkte / 8.
render_mode shadows_disabled;
uniform float flicker = 0.0;

void fragment() {
	ALBEDO = COLOR.rgb * 0.4;
	float f = 1.0 - flicker * step(0.93, fract(sin(floor(TIME * 9.0)) * 43758.5453));
	EMISSION = COLOR.rgb * COLOR.a * 8.0 * f;
	ROUGHNESS = 0.4;
}
