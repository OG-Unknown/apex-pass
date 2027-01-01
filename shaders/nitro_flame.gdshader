shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded;

// Apex Pass — Volumetric Asphalt 8 Plasma Nitro Exhaust Plume
// Geometry extends from local Z = 0.0 (exhaust bore) to Z = 1.0 (plume tip).
// Scaling Z elongates the flame cleanly while keeping Z = 0.0 LOCKED inside the tailpipe!

uniform float intensity : hint_range(0.0, 2.0) = 1.0;
uniform float backfire : hint_range(0.0, 1.0) = 0.0;
uniform vec3 outer_color : source_color = vec3(0.06, 0.56, 1.0);
uniform vec3 mid_color : source_color = vec3(0.28, 0.90, 1.0);
uniform vec3 core_color : source_color = vec3(0.95, 0.99, 1.0);
uniform vec3 fire_color : source_color = vec3(1.0, 0.48, 0.12);

varying float v_t;
varying vec3 v_local_n;
varying vec3 v_view_dir;

void vertex() {
	v_t = clamp(UV.y, 0.0, 1.0);
	float t = v_t;
	// Subtle high-frequency plasma flutter along the trailing tail only (base stays pinned!)
	float flutter = sin(TIME * 46.0 + t * 14.0) * 0.022 * t;
	float pinch = mix(1.0, 0.14, pow(t, 1.15));
	float wave = 1.0 + sin(TIME * 38.0 - t * 18.0) * 0.14 * smoothstep(0.08, 0.45, t);
	VERTEX.x = VERTEX.x * pinch * wave + flutter;
	VERTEX.y = VERTEX.y * pinch * wave + cos(TIME * 52.0 + t * 11.0) * 0.016 * t;
	v_local_n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 mv_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v_view_dir = normalize(-mv_pos.xyz);
}

void fragment() {
	// Grazing-angle soft edge falloff so plume never reads as a hard solid plastic cone!
	float ndv = abs(dot(normalize(v_local_n), normalize(v_view_dir)));
	float edge_soft = pow(clamp(ndv, 0.0, 1.0), 1.45);

	// Scrolling turbulent plasma streaks + Mach shock-diamond bands near nozzle
	float t = v_t;
	float flow = fract(t * 2.6 - TIME * 11.5);
	float streak = 0.72 + 0.28 * sin(t * 22.0 - TIME * 42.0 + UV.x * 12.566);
	float shock = pow(max(0.0, sin((t * 4.2 - TIME * 3.0) * 3.14159)), 6.0) * (1.0 - t * 0.85);
	float tip_fade = smoothstep(1.0, 0.34, t);
	float base_fade = smoothstep(0.0, 0.06, t);

	vec3 o_col = mix(outer_color, fire_color, backfire * 0.85);
	vec3 m_col = mix(mid_color, vec3(1.0, 0.76, 0.24), backfire * 0.80);
	vec3 col = mix(o_col, m_col, smoothstep(0.20, 0.72, edge_soft));
	col = mix(col, core_color, smoothstep(0.58, 0.96, edge_soft) * (1.0 - t * 0.65) + shock * 0.55);

	float alpha = edge_soft * tip_fade * base_fade * streak * (0.68 + 0.32 * flow) * intensity;
	ALBEDO = col * (2.6 + shock * 1.4 + backfire * 0.8) * alpha;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
