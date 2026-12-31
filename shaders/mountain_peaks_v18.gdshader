shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform float is_foothill = 0.0;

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
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p = rot * p * 2.07; a *= 0.5; }
	return v;
}
float ridged(vec2 p) {
	float v = 0.0; float a = 0.5; float wt = 1.0;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 5; i++) {
		float n = 1.0 - abs(vnoise(p) * 2.0 - 1.0);
		n = n * n * wt;
		wt = clamp(n * 1.85, 0.22, 1.0);
		v += a * n;
		p = rot * p * 2.13; a *= 0.5;
	}
	return v;
}
vec3 triplanar(sampler2D tex, vec3 p, vec3 n, float sc) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.0001);
	return texture(tex, p.yz * sc).rgb * w.x + texture(tex, p.xz * sc).rgb * w.y + texture(tex, p.xy * sc).rgb * w.z;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_norm);
	float elev = v_world_pos.y;
	float slope = clamp(n.y, 0.0, 1.0);

	vec2 warp = vec2(fbm(v_world_pos.xz * 0.0038), fbm(v_world_pos.xz * 0.0038 + vec2(5.2, 1.3)));
	vec2 wp = v_world_pos.xz + (warp - 0.5) * 140.0;
	float macro = fbm(wp * 0.0046);
	float r_crag = ridged(wp * 0.012 + vec2(2.7, 8.1));
	float r_ribs = ridged(vec2(wp.x * 0.032 + wp.y * 0.014, elev * 0.025));
	float fine = fbm(wp * 0.048 + vec2(9.2, 1.3));

	float strata = 0.84 + 0.16 * sin(elev * 0.08 + r_crag * 4.5 + macro * 3.2);
	float flute = smoothstep(0.18, 0.86, ridged(v_world_pos.xz * 0.026 + vec2(elev * 0.012, -elev * 0.008)));
	float scree_gully = smoothstep(0.24, 0.78, ridged(wp * 0.020 - vec2(4.0, 6.2)));

	vec3 r_alb = mix(triplanar(rock_albedo, v_world_pos, n, 0.014), triplanar(rock_albedo, v_world_pos, n, 0.044), 0.50);
	vec3 r_nrm = normalize(mix(triplanar(rock_normal, v_world_pos, n, 0.018), triplanar(rock_normal, v_world_pos, n, 0.056), 0.48));

	// High-contrast natural dark wet Cascades granite ribs (ZERO horizontal zebra striping!)
	vec3 slate = vec3(0.055, 0.068, 0.094);
	vec3 warm_rock = vec3(0.165, 0.145, 0.125);
	vec3 rock_tint = mix(slate, warm_rock, smoothstep(0.28, 0.82, r_ribs * 0.65 + fine * 0.35) * 0.58 * strata);
	vec3 granite = mix(rock_tint, r_alb * vec3(0.26, 0.28, 0.31), 0.56) * mix(0.54, 1.38, r_crag) * mix(0.68, 1.24, flute);

	vec3 scree = r_alb * vec3(0.22, 0.21, 0.19) * mix(0.68, 1.22, fine);
	float scree_mask = smoothstep(0.56, 0.84, slope) * smoothstep(22.0, 90.0, elev) * (1.0 - smoothstep(138.0, 220.0, elev));
	vec3 rock_base = mix(granite, scree, scree_mask * 0.40);

	// Lush deep evergreen timberline blanketing foothill bases & lower ridges organically!
	float canopy_n = fbm(v_world_pos.xz * 0.048);
	vec3 forest = mix(vec3(0.024, 0.052, 0.034), vec3(0.052, 0.094, 0.048), canopy_n) * mix(0.62, 1.28, r_crag);
	float tree_top = mix(132.0, 162.0, is_foothill) + macro * 58.0 + fine * 20.0;
	float tree_line = 1.0 - smoothstep(tree_top - 52.0, tree_top + 28.0, elev);
	float tree_slope = smoothstep(0.32, 0.72, slope + (canopy_n - 0.5) * 0.24);
	vec3 base = mix(rock_base, forest, tree_line * tree_slope * 0.92);

	float snow_mask = 0.0;
	if (is_foothill < 0.5) {
		float snow_line = smoothstep(148.0 - r_crag * 58.0 + macro * 32.0, 258.0 - r_crag * 34.0, elev);
		float snow_slope = smoothstep(0.54, 0.80, slope + (r_crag - 0.50) * 0.30 + (scree_gully - 0.45) * 0.26);
		float couloir = smoothstep(0.34, 0.72, scree_gully * 0.66 + flute * 0.34 + (elev - 220.0) * 0.004);
		float rock_break = smoothstep(0.58, 0.86, r_ribs) * smoothstep(0.86, 0.42, slope);
		snow_mask = clamp(snow_line * max(snow_slope, couloir * smoothstep(0.40, 0.68, slope) * 0.88) * (1.0 - rock_break * 0.88), 0.0, 1.0);
	} else {
		snow_mask = smoothstep(162.0, 222.0, elev) * smoothstep(0.68, 0.88, slope) * smoothstep(0.55, 0.85, scree_gully) * 0.16;
	}

	float sun_dot = max(dot(n, normalize(sun_dir)), 0.0);
	vec3 snow_shadow = vec3(0.28, 0.39, 0.60);
	vec3 snow_lit = vec3(1.0, 0.84, 0.60);
	vec3 snow_col = mix(snow_shadow, snow_lit, smoothstep(0.06, 0.56, sun_dot));

	float crevice_ao = mix(0.54, 1.0, clamp(r_crag * 0.62 + flute * 0.38, 0.0, 1.0));
	vec3 col = mix(base * crevice_ao, snow_col, snow_mask);

	// Crisp alpine atmospheric perspective (blends distant foothills & peaks smoothly into golden-cool mist!)
	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 vdir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	float sun_scatter = pow(max(dot(vdir, normalize(sun_dir)), 0.0), 3.6);
	float haze = smoothstep(580.0, 2150.0, cam_d) * smoothstep(420.0, 15.0, elev);
	vec3 haze_col = mix(vec3(0.16, 0.22, 0.32), vec3(0.66, 0.50, 0.34), sun_scatter * 0.78);
	col = mix(col, haze_col, haze * 0.38);

	ALBEDO = col;
	vec3 crag_tilt = vec3((r_ribs - 0.5) * 0.42 + (flute - 0.5) * 0.28, (r_crag - 0.5) * 0.24, 0.0);
	vec3 n_out = normalize((r_nrm * 2.0 - 1.0) + crag_tilt);
	NORMAL_MAP = mix(n_out * 0.5 + 0.5, vec3(0.5, 0.5, 1.0), snow_mask * 0.54);
	NORMAL_MAP_DEPTH = mix(2.6, 0.52, snow_mask);
	ROUGHNESS = mix(0.88, 0.50, snow_mask);
	SPECULAR = mix(0.18, 0.46, snow_mask);
}
