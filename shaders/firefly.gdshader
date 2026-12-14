shader_type spatial;
// Gloeiende stofdeeltjes / vuurvliegjes: altijd naar de camera gericht,
// HDR-kleur zodat ze oplichten via glow.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float boost = 1.6;

void vertex() {
	float sc = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * sc,
		INV_VIEW_MATRIX[1] * sc,
		INV_VIEW_MATRIX[2] * sc,
		MODEL_MATRIX[3]);
}

void fragment() {
	ALBEDO = COLOR.rgb * boost;
	ALPHA = COLOR.a;
}
