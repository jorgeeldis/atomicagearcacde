// Procedural rosewood grain for the TV cabinet body.
shader_type canvas_item;

uniform vec4 dark_color : source_color = vec4(0.17, 0.05, 0.03, 1.0);
uniform vec4 mid_color : source_color = vec4(0.33, 0.11, 0.06, 1.0);
uniform vec4 light_color : source_color = vec4(0.48, 0.20, 0.11, 1.0);
uniform vec2 size = vec2(1024.0, 600.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p *= 2.0;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = UV * size / 100.0;
	// Grain runs horizontally: long in x, tight in y, warped by low-frequency noise.
	float warp = fbm(vec2(p.x * 0.25, p.y * 1.2)) * 2.2;
	float rings = sin((p.y * 2.6 + warp * 2.4) * 3.14159);
	float band = smoothstep(-0.3, 1.0, rings);
	float fine = fbm(vec2(p.x * 0.6, p.y * 22.0));
	vec3 col = mix(dark_color.rgb, mid_color.rgb, band);
	col = mix(col, light_color.rgb, fine * 0.35 * band);
	// Satin lacquer sheen across the upper third.
	col += vec3(0.04, 0.025, 0.015) * smoothstep(0.35, 0.0, abs(UV.y - 0.22));
	COLOR = vec4(col, 1.0);
}
