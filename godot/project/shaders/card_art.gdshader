// The card art (docs/design/decisions.md, "Card art"): a greyscale picture
// shown on a green monochrome monitor, with scanlines, glow on the
// highlights, grain and a slow refresh bar. When a card arrives, falling
// glyph rain decrypts the picture first, then settles into the monitor.
//
// TEXTURE is the picture, from godot/project/art/cards/. Every card shares one
// material (card_art.tres), so a card's own settings come in its
// self_modulate color, which CardArtView sets:
//   r  seconds since the card arrived, / 4; 1 means at rest
//   g  1 when the card cannot be played
//   b  a seed for the rain in [0, 0.5); plus 0.5 when the card has no picture
shader_type canvas_item;

uniform sampler2D glyphs : filter_linear_mipmap, repeat_disable;
uniform vec2 glyph_grid = vec2(16.0, 2.0);
uniform float glyph_count = 32.0;
// Glyph cells across and down, and scanlines down.
uniform vec2 cells = vec2(46.0, 18.0);
uniform float lines = 55.0;

// The card's settings, from self_modulate. The fragment's COLOR already has
// the picture multiplied in, so they are read in vertex().
varying vec4 settings;

const float DECRYPT_END = 2.0;
const float SETTLE_END = 2.8;

float h11(float n) { return fract(sin(n * 127.1 + 0.31) * 43758.5453); }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// Black through the phosphor greens to a near-white highlight.
vec3 ramp(float x) {
	vec3 k0 = vec3(0.0, 0.035, 0.015);
	vec3 k1 = vec3(0.10, 0.42, 0.18);
	vec3 k2 = vec3(0.20, 0.85, 0.35);
	vec3 k3 = vec3(0.50, 1.0, 0.62);
	vec3 k4 = vec3(0.88, 1.0, 0.90);
	x = clamp(x, 0.0, 1.15);
	if (x < 0.35) return mix(k0, k1, x / 0.35);
	if (x < 0.65) return mix(k1, k2, (x - 0.35) / 0.30);
	if (x < 0.88) return mix(k2, k3, (x - 0.65) / 0.23);
	return mix(k3, k4, clamp((x - 0.88) / 0.2, 0.0, 1.0));
}

float bayer4(vec2 p) {
	p = mod(floor(p), 4.0);
	float b = mod(p.x, 2.0) * 2.0 + mod(p.y, 2.0);
	b = b == 1.0 ? 2.0 : (b == 2.0 ? 3.0 : (b == 3.0 ? 1.0 : 0.0));
	float a = floor(p.x / 2.0) * 2.0 + floor(p.y / 2.0);
	a = a == 1.0 ? 2.0 : (a == 2.0 ? 3.0 : (a == 3.0 ? 1.0 : 0.0));
	return (b * 4.0 + a) / 16.0;
}

// The picture as falling glyphs. Each cell holds a glyph; the picture is in
// how bright it is.
vec3 rain(sampler2D picture, vec2 uv, float t, float reveal, float seed, bool no_picture) {
	vec2 g = uv * cells;
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float row = cell.y;
	vec2 d = 0.25 / cells;
	vec2 c0 = (cell + 0.5) / cells;
	float lum = 0.25 * (texture(picture, c0 + d).r + texture(picture, c0 - d).r
		+ texture(picture, c0 + vec2(d.x, -d.y)).r + texture(picture, c0 + vec2(-d.x, d.y)).r);
	if (no_picture) lum = 0.0;
	float col = cell.x + seed * 61.0;
	float speed = mix(9.0, 20.0, h11(col * 3.1));
	float len = mix(5.0, 14.0, h11(col * 7.7));
	float period = cells.y + len + mix(6.0, 50.0, h11(col * 1.3));
	float head = mod(t * speed + h11(col) * period, period);
	float dy = head - row;
	float trail = (dy >= 0.0 && dy < len) ? 1.0 - dy / len : 0.0;
	float is_head = (dy >= 0.0 && dy < 1.0) ? 1.0 : 0.0;
	float streams = step(h11(col * 9.2 + floor(t * 0.15 + h11(col * 4.4)) * 1.7), 0.3);
	float rspeed = mix(16.0, 30.0, h11(col * 5.5));
	float rd = (reveal - h11(col * 2.3) * 0.7) * rspeed - row;
	float shown = no_picture ? 0.0 : smoothstep(0.0, 2.5, rd);
	float stream_trail = (rd >= 0.0 && rd < 10.0) ? 1.0 - rd / 10.0 : 0.0;
	float stream_head = (rd >= 0.0 && rd < 1.0) ? 1.0 : 0.0;
	float img = clamp(lum * 1.9, 0.0, 1.15);
	float v = img * shown;
	v = max(v, trail * streams * shown * (0.25 + 0.6 * img));
	v = max(v, trail * 0.32 * (1.0 - shown));
	v = max(v, stream_trail * 0.8);
	v += stream_head * 0.9 + is_head * streams * shown * 0.55;
	float rate = mix(0.5, 16.0, max(trail * streams, stream_trail));
	float gid = floor(h21(cell * 1.37 + seed + floor(t * rate + h21(cell) * 7.0) * vec2(0.71, 0.33)) * glyph_count);
	vec2 gp = vec2(mod(gid, glyph_grid.x), floor(gid / glyph_grid.x));
	float a = texture(glyphs, (gp + f) / glyph_grid).r;
	return ramp(v) * clamp(a * 1.7, 0.0, 1.0) + ramp(v) * 0.3;
}

// The picture on a green monitor.
vec3 monitor(sampler2D picture, vec2 uv, vec2 texel, vec2 pixel, float t, float seed) {
	float li = floor(uv.y * lines);
	float lf = fract(uv.y * lines);
	float grain = h21(pixel + fract(t * 7.0) * 91.0);
	float tick = floor(t * 6.0);
	float tear = step(0.985, h11(tick + seed)) * step(abs(li - h11(tick + 3.0) * lines), 1.5);
	vec2 suv = vec2(uv.x + tear * 0.025, (li + 0.5) / lines);
	float lum = texture(picture, suv).r;
	vec2 rad = texel * 5.0;
	float blur = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7854;
		blur += texture(picture, suv + vec2(cos(a), sin(a)) * rad).r;
	}
	blur /= 8.0;
	float w = 0.5 + 0.5 * lum;
	float beam = 1.0 - smoothstep(w * 0.5, w * 0.5 + 0.35, abs(lf - 0.5));
	float v = lum * beam * 1.12 + blur * blur * 0.45 + (grain - 0.5) * 0.06;
	v = floor(v * 12.0 + bayer4(pixel)) / 12.0;
	float band = exp(-pow((fract(uv.y - t * 0.08) - 0.5) * 7.0, 2.0));
	return ramp(v * (1.0 + 0.08 * band));
}

void vertex() {
	settings = COLOR;
}

void fragment() {
	float t = TIME;
	float reveal = settings.r >= 0.999 ? 100.0 : settings.r * 4.0;
	float dim = settings.g;
	bool no_picture = settings.b >= 0.5;
	float seed = (no_picture ? settings.b - 0.5 : settings.b) * 194.0;
	float settle = no_picture ? 0.0 : smoothstep(DECRYPT_END, SETTLE_END, reveal);
	vec3 c;
	if (settle >= 1.0) {
		c = monitor(TEXTURE, UV, TEXTURE_PIXEL_SIZE, FRAGCOORD.xy, t, seed);
	} else if (settle <= 0.0) {
		c = rain(TEXTURE, UV, t, reveal, seed, no_picture);
	} else {
		c = mix(rain(TEXTURE, UV, t, reveal, seed, no_picture), monitor(TEXTURE, UV, TEXTURE_PIXEL_SIZE, FRAGCOORD.xy, t, seed), settle);
	}
	COLOR = vec4(c * (1.0 - 0.55 * dim), 1.0);
}
