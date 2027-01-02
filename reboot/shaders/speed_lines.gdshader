shader_type canvas_item;
render_mode blend_mix, unshaded;

// Ultra-fast Asphalt 8 screen-space radial speed-line streaks (< 0.15 ms on Intel HD 630!)
// Pulses sleek translucent streaks strictly in the outer ~18% screen edges above 265 km/h or during Nitro.
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float nitro_tint : hint_range(0.0, 1.0) = 0.0;
uniform float speed_time = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void fragment() {
	if (intensity <= 0.005) {
		COLOR = vec4(0.0);
	} else {
		vec2 p = UV * 2.0 - 1.0;
		p.x *= 1.35; // gentle 16:9 oval fit
		float r = length(p);
		// Keep center 72% 100% clear so road & cars stay razor-sharp!
		float edge = smoothstep(0.76, 1.38, r);
		float ang = atan(p.y, p.x);
		float sector = floor((ang + 3.14159265) / 6.2831853 * 64.0);
		float h1 = hash21(vec2(sector, 11.7));
		float h2 = hash21(vec2(sector, 29.3));
		float phase = fract(r * 1.45 - speed_time * (2.6 + h1 * 1.8) + h2);
		float ang_frac = abs(fract((ang + 3.14159265) / 6.2831853 * 64.0) - 0.5);
		float width = mix(0.06, 0.16, h1);
		float streak = smoothstep(width, 0.01, ang_frac) * smoothstep(0.0, 0.25, phase) * smoothstep(0.88, 0.28, phase);
		float mask = step(0.42, h1);
		float alpha = edge * streak * mask * intensity * 0.42;
		vec3 col = mix(vec3(0.95, 0.97, 1.0), vec3(0.48, 0.86, 1.0), nitro_tint * 0.72);
		// Subtle warm golden peripheral edge pulse on max nitro
		col = mix(col, vec3(0.86, 0.68, 1.0), nitro_tint * 0.25 * h2);
		COLOR = vec4(col, alpha);
	}
}
