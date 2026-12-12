// CRT overlay for the picture tube: rounded tube corners, scanlines, vignette,
// glass highlight, static noise and the power-on warm-up.
shader_type canvas_item;

uniform vec2 resolution = vec2(640.0, 480.0);
uniform float corner_radius = 42.0;
uniform float static_amount : hint_range(0.0, 1.0) = 0.0;
uniform float warmup : hint_range(0.0, 1.0) = 1.0;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.22;
uniform float vignette_strength : hint_range(0.0, 2.0) = 1.1;
uniform vec4 recess_color : source_color = vec4(0.07, 0.03, 0.02, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	vec2 c = uv - 0.5;

	// Darkening layer: scanlines + vignette.
	float line = 0.5 + 0.5 * sin(uv.y * resolution.y * 3.14159);
	float dark = scanline_strength * (1.0 - line);
	dark = max(dark, clamp(dot(c, c) * vignette_strength * 1.6, 0.0, 0.85));
	vec4 outc = vec4(0.0, 0.0, 0.0, dark);

	// Glass highlight, top-left.
	float glare = smoothstep(0.45, 0.0, length(uv - vec2(0.28, 0.18))) * 0.07;
	outc.rgb = mix(outc.rgb, vec3(1.0), glare);
	outc.a = outc.a + glare * (1.0 - outc.a);

	// Static snow, animated.
	float n = hash(floor(uv * resolution * 0.5) + vec2(floor(TIME * 60.0) * 1.7, floor(TIME * 60.0) * 3.1));
	outc = mix(outc, vec4(vec3(n * 0.9 + 0.05), 1.0), static_amount);

	// Warm-up: a bright line opens horizontally, then expands to fill the tube.
	float ex = smoothstep(0.0, 0.35, warmup) * 0.5;
	float ey = max(smoothstep(0.25, 1.0, warmup) * 0.5, 0.003);
	float inside = step(abs(c.x), ex) * step(abs(c.y), ey);
	float flash = (1.0 - smoothstep(0.6, 1.0, warmup)) * smoothstep(ey + 0.02, 0.0, abs(c.y)) * inside;
	outc.rgb = mix(outc.rgb, vec3(1.0, 0.97, 0.9), flash * 0.8);
	outc.a = max(outc.a, flash * 0.8);
	outc = mix(vec4(0.0, 0.0, 0.0, 1.0), outc, inside);

	// Rounded picture-tube corners.
	vec2 p = c * resolution;
	vec2 b = resolution * 0.5 - vec2(corner_radius);
	float d = length(max(abs(p) - b, 0.0)) - corner_radius;
	outc = mix(outc, recess_color, smoothstep(-1.0, 1.0, d));

	COLOR = outc;
}
