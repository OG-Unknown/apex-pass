shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Apex Pass — Sunlit Dolomites / Alps Snow-Capped Mountain Peaks (Asphalt 8 Alps Aesthetic!)

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform float is_foothill = 0.0;
uniform float fast_mode = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_norm);
	float elev = v_world_pos.y;
	float slope = clamp(n.y, 0.0, 1.0);
	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);

	// Layered craggy rock variation (no smooth clay cones!)
	float n_crag = vnoise(v_world_pos.xz * 0.0095 + vec2(elev * 0.007, 0.0));
	float n_rib = abs(vnoise(vec2(v_world_pos.x * 0.022 + v_world_pos.z * 0.011, elev * 0.016)) * 2.0 - 1.0);
	float n_det = vnoise(v_world_pos.xz * 0.036 + vec2(3.1, 7.4));

	vec3 rk_tex = texture(rock_albedo, v_world_pos.xz * 0.016 + vec2(elev * 0.008, 0.0)).rgb;
	vec3 cool_slate = vec3(0.24, 0.29, 0.38);
	vec3 warm_granite = vec3(0.46, 0.42, 0.39);
	vec3 slate = mix(cool_slate, warm_granite, smoothstep(0.32, 0.78, n_rib * 0.7 + n_det * 0.3));
	vec3 rock = mix(slate, rk_tex * vec3(0.58, 0.62, 0.70), 0.46) * mix(0.68, 1.24, n_crag);

	// Lush sunlit emerald timberline wrapping mountain bases & foothill slopes
	float tree_top = mix(118.0, 152.0, is_foothill) + (n_crag - 0.5) * 44.0;
	float tree_m = (1.0 - smoothstep(tree_top - 42.0, tree_top + 24.0, elev)) * smoothstep(0.34, 0.72, slope + (n_det - 0.5) * 0.2);
	vec3 forest = mix(vec3(0.08, 0.19, 0.10), vec3(0.16, 0.28, 0.12), n_crag * 0.65 + n_det * 0.35);
	vec3 base = mix(rock, forest, tree_m * 0.88);

	// Iconic sunlit golden-white alpine snowfields & couloirs with glacial blue shadow faces!
	float snow_m = 0.0;
	if (is_foothill < 0.5) {
		float snow_elev = smoothstep(108.0 - n_crag * 48.0, 198.0, elev);
		float snow_sl = smoothstep(0.38, 0.74, slope + (n_rib - 0.45) * 0.36);
		float rock_break = smoothstep(0.72, 0.94, n_rib) * smoothstep(0.78, 0.42, slope);
		snow_m = clamp(snow_elev * snow_sl * (1.0 - rock_break * 0.68), 0.0, 1.0);
	} else {
		snow_m = smoothstep(138.0, 185.0, elev) * smoothstep(0.64, 0.88, slope) * 0.35;
	}
	float sun_dot = max(dot(n, normalize(sun_dir)), 0.0);
	vec3 snow_shadow = vec3(0.46, 0.60, 0.82);
	vec3 snow_lit = vec3(1.0, 0.92, 0.78);
	vec3 snow_col = mix(snow_shadow, snow_lit, smoothstep(0.05, 0.58, sun_dot));

	vec3 col = mix(base, snow_col, snow_m);

	// Rich golden-blue aerial perspective matching sky horizon so peaks integrate seamlessly!
	vec3 vdir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	float sun_sc = pow(max(dot(vdir, normalize(sun_dir)), 0.0), 3.0);
	float haze = smoothstep(420.0, 2100.0, cam_d) * smoothstep(480.0, 20.0, elev);
	vec3 haze_col = mix(vec3(0.46, 0.58, 0.74), vec3(0.95, 0.74, 0.50), sun_sc * 0.72);
	col = mix(col, haze_col, haze * 0.52);

	ALBEDO = col;
	NORMAL_MAP = mix(texture(rock_normal, v_world_pos.xz * 0.022 + vec2(elev * 0.01, 0.0)).rgb, vec3(0.5, 0.5, 1.0), snow_m * 0.55);
	NORMAL_MAP_DEPTH = mix(1.6, 0.35, snow_m);
	ROUGHNESS = mix(0.86, 0.52, snow_m);
	SPECULAR = mix(0.14, 0.36, snow_m);
}
