shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Apex Pass — Sharp Jagged Dolomites / Alps Snow-Capped Mountain Peaks
// Crisp rock strata + faceted glacial blue-slate shadow walls + gleaming sunlit snow ridges!

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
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

	// Crisp multi-frequency rocky cliff veins & couloir ribs (zero blurry clay tents!)
	float n_crag = vnoise(v_world_pos.xz * 0.011 + vec2(elev * 0.008, 0.0));
	float n_rib = abs(vnoise(vec2(v_world_pos.x * 0.026 + v_world_pos.z * 0.014, elev * 0.020)) * 2.0 - 1.0);
	float n_strata = abs(vnoise(vec2(v_world_pos.x * 0.008 - v_world_pos.z * 0.008, elev * 0.065)) * 2.0 - 1.0);

	vec3 rk_tex = texture(rock_albedo, v_world_pos.xz * 0.022 + vec2(elev * 0.012, 0.0)).rgb;
	vec3 dark_slate = vec3(0.14, 0.19, 0.28);
	vec3 warm_granite = vec3(0.42, 0.39, 0.37);
	vec3 rock = mix(dark_slate, warm_granite, smoothstep(0.22, 0.78, n_rib * 0.65 + n_strata * 0.35));
	rock = mix(rock, rk_tex * vec3(0.48, 0.52, 0.60), 0.45) * mix(0.62, 1.32, n_crag);

	// Deep emerald conifer timberline at mountain bases
	float tree_top = mix(128.0, 155.0, is_foothill) + (n_crag - 0.5) * 42.0;
	float tree_m = (1.0 - smoothstep(tree_top - 42.0, tree_top + 22.0, elev)) * smoothstep(0.30, 0.70, slope);
	vec3 forest = mix(vec3(0.05, 0.15, 0.08), vec3(0.13, 0.26, 0.10), n_crag);
	vec3 base = mix(rock, forest, tree_m * 0.88);

	// Razor-crisp alpine snow couloirs & ridges (broken by dark exposed rock ribs!)
	float snow_m = 0.0;
	if (is_foothill < 0.5) {
		float snow_elev = smoothstep(118.0 - n_crag * 48.0, 225.0, elev);
		float snow_sl = smoothstep(0.26, 0.66, slope + (n_rib - 0.44) * 0.42);
		float rock_break = smoothstep(0.54, 0.86, n_rib) * smoothstep(0.84, 0.32, slope);
		snow_m = clamp(snow_elev * snow_sl * (1.0 - rock_break * 0.82), 0.0, 1.0);
	} else {
		snow_m = smoothstep(140.0, 195.0, elev) * smoothstep(0.55, 0.86, slope) * 0.38;
	}
	float sun_dot = max(dot(n, normalize(sun_dir)), 0.0);
	// Realistic muted glacial blue-slate shadow snow (NOT cartoonish periwinkle!)
	vec3 snow_shadow = vec3(0.36, 0.46, 0.64);
	vec3 snow_lit = vec3(0.96, 0.90, 0.80);
	vec3 snow_col = mix(snow_shadow, snow_lit, smoothstep(0.04, 0.48, sun_dot));

	vec3 col = mix(base, snow_col, snow_m);

	vec3 vdir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	float sun_sc = pow(max(dot(vdir, normalize(sun_dir)), 0.0), 3.0);
	float haze = smoothstep(620.0, 2400.0, cam_d) * smoothstep(480.0, 20.0, elev);
	vec3 haze_col = mix(vec3(0.42, 0.56, 0.78), vec3(0.96, 0.76, 0.50), sun_sc * 0.68);
	col = mix(col, haze_col, haze * 0.36);

	ALBEDO = col;
	// Keep 1 cheap rock_normal tap even in fast_mode so peaks look razor-craggy, never smooth tents!
	NORMAL_MAP = mix(texture(rock_normal, v_world_pos.xz * 0.028 + vec2(elev * 0.015, 0.0)).rgb, vec3(0.5, 0.5, 1.0), snow_m * 0.52);
	NORMAL_MAP_DEPTH = mix(1.85, 0.32, snow_m);
	ROUGHNESS = mix(0.88, 0.54, snow_m);
	SPECULAR = mix(0.14, 0.36, snow_m);
}
