shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec3 fog_color : source_color = vec3(0.76, 0.79, 0.82);
uniform vec3 warm_color : source_color = vec3(0.98, 0.80, 0.55);
uniform float opacity : hint_range(0.0, 1.0) = 0.32;
uniform float warm_mix : hint_range(0.0, 1.0) = 0.35;
uniform float speed = 0.015;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 uv = UV;
	float edge_x = sin(uv.x * 3.14159265);
	float edge_y = sin(uv.y * 3.14159265);
	float mask = pow(max(edge_x * edge_y, 0.0), 1.6);
	float n = noise(uv * vec2(3.6, 2.2) + vec2(TIME * speed, 0.0)) * 0.65
	        + noise(uv * vec2(7.8, 4.5) - vec2(TIME * speed * 0.6, 0.2)) * 0.35;
	ALBEDO = mix(fog_color, warm_color, warm_mix * (0.4 + 0.6 * uv.y));
	ALPHA = clamp(mask * smoothstep(0.22, 0.82, n) * opacity, 0.0, 1.0);
}
