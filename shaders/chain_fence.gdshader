shader_type spatial;
// Gaashek (ruitjespatroon van dunne draden). De rest is doorzichtig, dus je kijkt erdoorheen.
// Zacht randje met fwidth en op afstand vervaagt het tot een lichte waas (geen flikkerende moiré).
render_mode cull_disabled, depth_draw_opaque;
uniform vec4 wire : source_color = vec4(0.62, 0.64, 0.66, 1.0);
uniform float cell = 0.35;
uniform float thick = 0.06;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Patroon langs de muur: horizontaal = x+z (de muur loopt langs één van beide), verticaal = y
	vec2 p = vec2(wp.x + wp.z, wp.y) / cell;
	vec2 q = vec2(p.x + p.y, p.x - p.y) * 0.5;
	vec2 d1 = abs(fract(q) - 0.5);
	float m = min(d1.x, d1.y);
	float fw = max(fwidth(q.x), fwidth(q.y));
	float a = 1.0 - smoothstep(thick - fw * 0.5, thick + fw * 0.5, m);
	// Hoe kleiner de ruitjes op het scherm, hoe meer het een zachte waas wordt
	float far = smoothstep(0.08, 0.35, fw);
	a = mix(a, 0.22, far);
	if (a < 0.02) {
		discard;
	}
	ALBEDO = wire.rgb;
	ALPHA = a;
	METALLIC = 0.7;
	ROUGHNESS = 0.4;
}
