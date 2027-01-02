shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Pass 08B — AgX-Calibrated Asphalt 8 Plasma Nitro (vivid royal violet-purple + electric cyan!)
// Kept below AgX white-clipping on the body/tail so rich violet-magenta-purple shines boldly!
uniform float intensity : hint_range(0.0, 3.0) = 1.0;
uniform float backfire : hint_range(0.0, 1.0) = 0.0;
uniform vec3 outer_color : source_color = vec3(0.62, 0.02, 1.0);
uniform vec3 mid_color : source_color = vec3(0.08, 0.28, 1.0);
uniform vec3 core_color : source_color = vec3(0.88, 0.92, 1.0);
uniform vec3 fire_color : source_color = vec3(1.0, 0.44, 0.10);

varying float v_t;
varying float v_u;

void vertex() {
	v_t = clamp(UV.y, 0.0, 1.0);
	v_u = UV.x;
	float t = v_t;
	float flutter = sin(TIME * 54.0 + t * 14.0) * 0.024 * t;
	float pinch = mix(0.98, 0.16, pow(t, 0.85));
	float wave = 1.0 + sin(TIME * 46.0 - t * 22.0) * 0.18 * smoothstep(0.06, 0.36, t);
	VERTEX.x = VERTEX.x * pinch * wave + flutter;
	VERTEX.y = VERTEX.y * pinch * wave + cos(TIME * 60.0 + t * 12.0) * 0.018 * t;
}

void fragment() {
	float t = v_t;
	float edge_x = sin(v_u * 3.14159);
	float rib_core = pow(abs(edge_x), 1.12);
	float flow = fract(t * 3.6 - TIME * 17.5);
	float streak = 0.72 + 0.28 * sin(t * 30.0 - TIME * 52.0 + v_u * 12.566);
	float shock = pow(max(0.0, sin((t * 5.6 - TIME * 4.5) * 3.14159)), 5.0) * (1.0 - t * 0.55);

	// Tight white-hot ignition core ONLY at exhaust mouth -> vivid royal violet-purple tail under AgX!
	float hot_core = exp(-pow((t - 0.05) / 0.08, 2.0)) * smoothstep(0.62, 0.98, rib_core);
	float tip_fade = smoothstep(1.0, 0.08, t);
	float base_fade = smoothstep(0.0, 0.10, t);

	vec3 body_col = mix(mid_color, outer_color, smoothstep(0.08, 0.42, t));
	vec3 col = mix(outer_color * vec3(1.18, 0.45, 1.15), body_col, smoothstep(0.28, 0.88, rib_core));
	float core_w = clamp(smoothstep(0.86, 0.995, rib_core) * (1.0 - t * 1.9) + shock * 0.18 + hot_core * 0.85, 0.0, 1.0);
	col = mix(col, core_color, core_w);
	col = mix(col, fire_color, backfire * 0.85);

	float alpha = rib_core * tip_fade * base_fade * streak * (0.78 + 0.22 * flow) * intensity;
	// Controlled HDR so AgX preserves deep saturated violet-purple instead of clipping solid white!
	float hdr = 1.08 + hot_core * 1.65 + shock * 0.65 + backfire * 0.55;
	ALBEDO = col * hdr * clamp(alpha, 0.0, 0.95);
	ALPHA = clamp(alpha, 0.0, 0.92);
}
