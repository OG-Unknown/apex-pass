shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded;

// Apex Pass — Volumetric Asphalt 8 Plasma Nitro Exhaust Plume
// Geometry extends from local Z = 0.0 (exhaust bore) to Z = 1.0 (plume tip).
// Scaling Z elongates the flame cleanly while keeping Z = 0.0 LOCKED inside the tailpipe!

uniform float intensity : hint_range(0.0, 2.5) = 1.0;
uniform float backfire : hint_range(0.0, 1.0) = 0.0;
uniform vec3 outer_color : source_color = vec3(0.02, 0.40, 1.0);
uniform vec3 mid_color : source_color = vec3(0.08, 0.82, 1.0);
uniform vec3 core_color : source_color = vec3(0.75, 0.96, 1.0);
uniform vec3 fire_color : source_color = vec3(1.0, 0.48, 0.12);

varying float v_t;
varying vec3 v_local_n;
varying vec3 v_view_dir;
varying vec3 v_axis_vs;

void vertex() {
	v_t = clamp(UV.y, 0.0, 1.0);
	float t = v_t;
	// Subtle high-frequency plasma flutter along trailing tail only (base stays pinned!)
	float flutter = sin(TIME * 46.0 + t * 14.0) * 0.025 * t;
	// Mesh already tapers smoothly; keep slight organic pinch so plume stays bold & vivid!
	float pinch = mix(1.0, 0.58, pow(t, 1.25));
	float wave = 1.0 + sin(TIME * 38.0 - t * 18.0) * 0.14 * smoothstep(0.06, 0.42, t);
	VERTEX.x = VERTEX.x * pinch * wave + flutter;
	VERTEX.y = VERTEX.y * pinch * wave + cos(TIME * 52.0 + t * 11.0) * 0.018 * t;
	v_local_n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_axis_vs = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	vec4 mv_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_view_dir = normalize(-mv_pos.xyz);
}

void fragment() {
	vec3 vn = normalize(v_local_n);
	vec3 vv = normalize(v_view_dir);
	vec3 va = normalize(v_axis_vs);

	// Soft side edges on side views, WITHOUT vanishing when chase cam looks down the tailpipe axis!
	float ndv = abs(dot(vn, vv));
	float side_soft = pow(clamp(ndv, 0.0, 1.0), 1.15);
	float head_on = pow(abs(dot(va, vv)), 1.6);
	float edge_soft = mix(side_soft, mix(0.68, 1.0, pow(ndv, 0.5)), head_on);

	// Scrolling turbulent plasma streaks + Mach shock-diamond bands near nozzle
	float t = v_t;
	float flow = fract(t * 2.6 - TIME * 12.5);
	float streak = 0.72 + 0.28 * sin(t * 22.0 - TIME * 42.0 + UV.x * 12.566);
	float shock = pow(max(0.0, sin((t * 4.5 - TIME * 3.2) * 3.14159)), 5.0) * (1.0 - t * 0.78);
	float tip_fade = smoothstep(1.0, 0.22, t);
	float base_fade = smoothstep(0.0, 0.14, t);

	vec3 o_col = mix(outer_color, fire_color, backfire * 0.85);
	vec3 m_col = mix(mid_color, vec3(1.0, 0.76, 0.24), backfire * 0.80);
	vec3 col = mix(o_col, m_col, smoothstep(0.22, 0.78, edge_soft));
	col = mix(col, core_color, smoothstep(0.68, 0.98, edge_soft) * (1.0 - t * 0.65) + shock * 0.35);

	float alpha = edge_soft * tip_fade * base_fade * streak * (0.72 + 0.28 * flow) * intensity;
	ALBEDO = col * (2.6 + shock * 1.4 + backfire * 0.8) * clamp(alpha, 0.0, 1.4);
	ALPHA = clamp(alpha, 0.0, 1.0);
}
