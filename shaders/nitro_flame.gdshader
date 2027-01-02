shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded;

// Apex Pass — Sleek Supersonic Asphalt 8 Plasma Nitro Exhaust Plume

uniform float intensity : hint_range(0.0, 2.0) = 1.25;
uniform float backfire : hint_range(0.0, 1.0) = 0.0;
uniform vec3 outer_color : source_color = vec3(0.02, 0.34, 1.0);
uniform vec3 mid_color : source_color = vec3(0.12, 0.86, 1.0);
uniform vec3 core_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 fire_color : source_color = vec3(1.0, 0.50, 0.12);

varying float v_t;
varying vec3 v_local_n;
varying vec3 v_view_dir;

void vertex() {
	v_t = clamp(UV.y, 0.0, 1.0);
	float t = v_t;
	float flutter = sin(TIME * 48.0 + t * 14.0) * 0.018 * t;
	float pinch = mix(0.95, 0.08, pow(t, 1.05));
	float wave = 1.0 + sin(TIME * 42.0 - t * 20.0) * 0.12 * smoothstep(0.06, 0.45, t);
	VERTEX.x = VERTEX.x * pinch * wave + flutter;
	VERTEX.y = VERTEX.y * pinch * wave + cos(TIME * 54.0 + t * 11.0) * 0.014 * t;
	v_local_n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 mv_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_view_dir = normalize(-mv_pos.xyz);
}

void fragment() {
	float ndv = abs(dot(normalize(v_local_n), normalize(v_view_dir)));
	float edge_soft = pow(clamp(ndv, 0.0, 1.0), 1.85);

	float t = v_t;
	float flow = fract(t * 2.8 - TIME * 12.5);
	float streak = 0.80 + 0.20 * sin(t * 24.0 - TIME * 44.0 + UV.x * 12.566);
	float shock = pow(max(0.0, sin((t * 4.5 - TIME * 3.4) * 3.14159)), 6.0) * (1.0 - t * 0.80);
	float tip_fade = smoothstep(1.0, 0.30, t);
	float base_fade = smoothstep(0.0, 0.04, t);

	vec3 o_col = mix(outer_color, fire_color, backfire * 0.85);
	vec3 m_col = mix(mid_color, vec3(1.0, 0.78, 0.24), backfire * 0.80);
	vec3 col = mix(o_col, m_col, smoothstep(0.18, 0.62, edge_soft));
	col = mix(col, core_color, smoothstep(0.56, 0.92, edge_soft) * (1.0 - t * 0.50) + shock * 0.70);

	float alpha = edge_soft * tip_fade * base_fade * streak * (0.78 + 0.22 * flow) * intensity;
	ALBEDO = col * (3.0 + shock * 1.6 + backfire * 0.8) * alpha;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
