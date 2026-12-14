shader_type canvas_item;
// Retro pixel-look: kleuren in stappen (posterize) met een lichte Bayer-dither.
// De lage resolutie zelf komt van de SubViewport (stretch_shrink).

uniform float color_levels : hint_range(4.0, 64.0) = 20.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.55;
uniform float pixel_size = 3.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.35;

const float BAYER[16] = float[](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	ivec2 p = ivec2(floor(FRAGCOORD.xy / pixel_size)) % 4;
	float threshold = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0 - 0.5;
	c = floor(c * color_levels + 0.5 + threshold * dither_strength) / color_levels;
	vec2 d = UV - 0.5;
	c *= 1.0 - vignette * dot(d, d) * 2.0;
	COLOR = vec4(c, 1.0);
}
