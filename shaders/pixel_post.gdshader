shader_type canvas_item;
// Retro pixel-look: kleuren in stappen (posterize) met een lichte Bayer-dither.
// De lage resolutie zelf komt van de SubViewport (stretch_shrink).

uniform float color_levels : hint_range(4.0, 64.0) = 20.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.55;
uniform float pixel_size = 3.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.35;
// 0 = normaal, 1 = volle trip (golven, kleurverschuiving, chromatische aberratie)
uniform float trip : hint_range(0.0, 1.0) = 0.0;

vec3 hue_shift(vec3 c, float a) {
	const vec3 k = vec3(0.57735);
	float ca = cos(a);
	return c * ca + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - ca);
}

const float BAYER[16] = float[](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

void fragment() {
	vec2 uv = UV;
	if (trip > 0.001) {
		uv += vec2(sin(UV.y * 28.0 + TIME * 4.0), cos(UV.x * 22.0 + TIME * 3.1)) * 0.008 * trip;
	}
	vec3 c = texture(TEXTURE, uv).rgb;
	if (trip > 0.001) {
		vec2 off = vec2(0.006 * trip, 0.0);
		c.r = texture(TEXTURE, uv + off).r;
		c.b = texture(TEXTURE, uv - off).b;
		c = mix(c, hue_shift(c, TIME * 2.0 + UV.x * 6.0 + UV.y * 3.0), trip * 0.85);
		c *= 1.0 + 0.25 * trip * sin(TIME * 9.0);
	}
	ivec2 p = ivec2(floor(FRAGCOORD.xy / pixel_size)) % 4;
	float threshold = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0 - 0.5;
	c = floor(c * color_levels + 0.5 + threshold * dither_strength) / color_levels;
	vec2 d = UV - 0.5;
	c *= 1.0 - vignette * dot(d, d) * 2.0;
	COLOR = vec4(c, 1.0);
}
