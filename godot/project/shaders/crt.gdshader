// The phosphor screen over everything (CRTOverlay.swift): thin scan lines,
// a faint glow round bright text, a slow roll bar now and then, and a soft
// edge. Legibility first: the text itself is never blurred, bent or
// sprinkled with noise. `--no-crt` turns this off.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
// Physical pixels per scan line; one of them is the dark gap.
uniform float line_period = 3.0;
uniform float line_dark = 0.14;
uniform float glow_strength = 0.5;
uniform float glow_threshold = 0.42;
uniform float roll_strength = 0.04;
// Seconds per pass of the roll bar; it is off screen for part of each.
uniform float roll_period = 11.0;
uniform float edge = 0.22;

float luma(vec3 color) {
	return dot(color, vec3(0.299, 0.587, 0.114));
}

vec3 bright_part(vec2 uv) {
	vec3 color = texture(screen_tex, uv).rgb;
	return color * smoothstep(glow_threshold, 1.0, luma(color));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 pixel = SCREEN_PIXEL_SIZE;
	vec3 base = texture(screen_tex, uv).rgb;

	// The glow: two rings of taps round the pixel, bright parts only.
	vec3 glow = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.7853982;
		vec2 dir = vec2(cos(angle), sin(angle)) * pixel;
		glow += bright_part(uv + dir * 2.0) * 0.6;
		glow += bright_part(uv + dir * 5.0) * 0.4;
	}
	glow /= 8.0;

	// Scan lines on physical rows, so they stay one pixel thin.
	float scan = mod(floor(FRAGCOORD.y), line_period) < 1.0 ? 1.0 - line_dark : 1.0;

	// The roll bar: a soft band that drifts down the screen.
	float phase = fract(TIME / roll_period) * 1.6 - 0.3;
	float band = exp(-pow((uv.y - phase) * 7.0, 2.0));

	vec3 color = base * scan + glow * glow_strength;
	color *= 1.0 + band * roll_strength;
	vec2 centred = uv - 0.5;
	color *= 1.0 - edge * dot(centred, centred) * 1.6;
	COLOR = vec4(color, 1.0);
}
