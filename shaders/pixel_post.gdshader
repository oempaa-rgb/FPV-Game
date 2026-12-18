shader_type canvas_item;
// Retro pixel-look: kleuren in stappen (posterize) met een lichte Bayer-dither.
// De lage resolutie zelf komt van de SubViewport (stretch_shrink).

uniform float color_levels : hint_range(4.0, 64.0) = 20.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.55;
uniform float pixel_size = 3.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.35;
// 0 = normaal, 1 = volle trip (golven, kleurverschuiving, chromatische aberratie)
uniform float trip : hint_range(0.0, 1.0) = 0.0;
// Soort trip: 0 = regenboog (vrije maps), 1 = slang (races: door een slang vliegen)
uniform int trip_style = 0;
// Videoverbinding: 0 = schoon, 1 = analoog (ruis/sneeuw), 2 = digitaal HD (blokjes/haperen)
uniform int link_mode = 0;
uniform float link_loss : hint_range(0.0, 1.0) = 0.0;
// Fisheye: het midden wordt vergroot en de randen samengedrukt (hoeken blijven hoeken).
uniform float fisheye : hint_range(0.0, 0.8) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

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
	if (fisheye > 0.001) {
		float asp = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
		vec2 fd = (uv - 0.5) * vec2(asp, 1.0);
		float rc2 = 0.25 * (asp * asp + 1.0);
		fd *= (1.0 - fisheye) + fisheye * dot(fd, fd) / rc2;
		uv = fd / vec2(asp, 1.0) + 0.5;
	}
	if (trip > 0.001) {
		if (trip_style == 1) {
			// Slang: het beeld kronkelt als een S die langs glijdt
			uv.x += sin(uv.y * 9.0 - TIME * 5.0) * 0.022 * trip;
			uv.y += sin(uv.x * 5.0 + TIME * 2.0) * 0.006 * trip;
		} else {
			uv += vec2(sin(UV.y * 28.0 + TIME * 4.0), cos(UV.x * 22.0 + TIME * 3.1)) * 0.008 * trip;
		}
	}
	float loss = clamp(link_loss, 0.0, 1.0);
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	if (link_mode == 1) {
		// Analoog: lijnen verspringen horizontaal, beeld rolt een beetje bij veel storing
		float line = floor(uv.y * res.y / 3.0);
		float jit = hash12(vec2(line, floor(TIME * 30.0))) - 0.5;
		uv.x += jit * 0.035 * loss * loss;
		uv.y = fract(uv.y + step(0.8, loss) * sin(TIME * 2.0) * 0.02 * (loss - 0.8) * 5.0);
	} else if (link_mode == 2 && loss > 0.3) {
		// Digitaal: macroblokken die blijven hangen of verspringen
		float bs = mix(12.0, 48.0, loss) / res.x;
		vec2 blk = floor(uv / vec2(bs, bs * res.x / res.y));
		float h = hash12(blk + floor(TIME * mix(4.0, 14.0, loss)));
		if (h < (loss - 0.3) * 1.6) {
			vec2 cell = vec2(bs, bs * res.x / res.y);
			uv = (blk + 0.5) * cell + (vec2(hash12(blk + 7.0), hash12(blk + 3.0)) - 0.5) * cell * 2.0 * loss;
		}
	}
	vec3 c = texture(TEXTURE, uv).rgb;
	if (link_mode == 1) {
		float lum = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(c, vec3(lum), loss * 0.55);
		float n = hash12(floor(FRAGCOORD.xy / 2.0) + fract(TIME * 37.0) * 400.0);
		float amount = 0.04 + loss * loss * 0.85;
		c = mix(c, vec3(n), amount * 0.75);
		// Witte stippen ("sneeuw") en lichte scanlines
		c += step(1.0 - loss * 0.08, hash12(FRAGCOORD.xy + TIME * 91.0)) * 0.8;
		c *= 0.94 + 0.06 * sin(FRAGCOORD.y * 3.14159);
	} else if (link_mode == 2 && loss > 0.75) {
		// Bijna weg: beeld wordt grauw en bevriest in stappen
		c = mix(c, vec3(dot(c, vec3(0.33))) * 0.6, (loss - 0.75) * 3.0);
	}
	if (trip > 0.001) {
		vec2 off = vec2(0.006 * trip, 0.0);
		c.r = texture(TEXTURE, uv + off).r;
		c.b = texture(TEXTURE, uv - off).b;
		if (trip_style == 1) {
			// Slangenhuid: groen-gouden kleuren en schubben die vanaf de randen over het beeld kruipen
			float lum = dot(c, vec3(0.3, 0.59, 0.11));
			vec3 skin = mix(vec3(0.05, 0.35, 0.12), vec3(0.95, 0.8, 0.2), smoothstep(0.2, 0.8, lum + 0.25 * sin(UV.y * 14.0 - TIME * 3.0)));
			c = mix(c, skin * (0.6 + lum), trip * 0.55);
			vec2 sc = vec2(UV.x * 16.0, UV.y * 9.0 - TIME * 1.5);
			sc.x += floor(sc.y) * 0.5;
			vec2 f = fract(sc) - 0.5;
			float scale = smoothstep(0.42, 0.5, abs(f.x) + abs(f.y));
			float edge = smoothstep(0.18, 0.5, length(UV - 0.5)) * trip;
			c = mix(c, mix(vec3(0.1, 0.5, 0.15), vec3(0.85, 0.75, 0.15), f.y + 0.5) * 0.8, edge * (0.35 + 0.5 * scale));
			c *= 1.0 + 0.15 * trip * sin(TIME * 6.0);
		} else {
			c = mix(c, hue_shift(c, TIME * 2.0 + UV.x * 6.0 + UV.y * 3.0), trip * 0.85);
			c *= 1.0 + 0.25 * trip * sin(TIME * 9.0);
		}
	}
	ivec2 p = ivec2(floor(FRAGCOORD.xy / pixel_size)) % 4;
	float threshold = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0 - 0.5;
	c = floor(c * color_levels + 0.5 + threshold * dither_strength) / color_levels;
	vec2 d = UV - 0.5;
	c *= 1.0 - vignette * dot(d, d) * 2.0;
	COLOR = vec4(c, 1.0);
}
