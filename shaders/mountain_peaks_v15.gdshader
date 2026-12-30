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
	for (int i = 0; i < 5; i++) { v += a * vnoise(p); p = rot * p * 2.07; a *= 0.5; }
	return v;
}
float ridged(vec2 p) {
	float v = 0.0; float a = 0.5; float wt = 1.0;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 6; i++) {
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

	// Domain-warped jagged geological ridge strata & vertical couloir fluting
	vec2 warp = vec2(fbm(v_world_pos.xz * 0.0035), fbm(v_world_pos.xz * 0.0035 + vec2(5.2, 1.3)));
	vec2 wp = v_world_pos.xz + (warp - 0.5) * 140.0;

	float macro = fbm(wp * 0.0042);
	float r_crag = ridged(wp * 0.0095 + vec2(2.7, 8.1));
	float r_ribs = ridged(vec2(wp.x * 0.024 + wp.y * 0.011, elev * 0.018));
	float fine = fbm(wp * 0.036 + vec2(9.2, 1.3));

	// Crisp Dolomites / North Cascades horizontal fracture bands & dark vertical dihedral cracks
	float strata = 0.58 + 0.42 * sin(elev * 0.16 + r_crag * 7.8 + macro * 4.5);
	float flute = smoothstep(0.22, 0.85, ridged(v_world_pos.xz * 0.019 + vec2(elev * 0.008, -elev * 0.006)));
	float scree_gully = smoothstep(0.30, 0.78, ridged(wp * 0.016 - vec2(4.0, 6.2)));

	// Tri-planar real rock albedo + multi-scale normal relief so cliffs NEVER look like smooth clay!
	vec3 r_alb = mix(triplanar(rock_albedo, v_world_pos, n, 0.0085), triplanar(rock_albedo, v_world_pos, n, 0.028), 0.48);
	vec3 r_nrm1 = triplanar(rock_normal, v_world_pos, n, 0.014);
	vec3 r_nrm2 = triplanar(rock_normal, v_world_pos, n, 0.044);
	vec3 r_nrm = normalize(mix(r_nrm1, r_nrm2, 0.42));

	// Rich wet Pacific Northwest granite & slate rock ribs with warm iron-quartzite sun ledges
	vec3 slate = vec3(0.085, 0.102, 0.128);
	vec3 warm_rock = vec3(0.24, 0.21, 0.18);
	vec3 rock_tint = mix(slate, warm_rock, smoothstep(0.42, 0.82, strata * 0.65 + r_ribs * 0.35) * 0.58);
	vec3 granite = mix(rock_tint, r_alb * vec3(0.36, 0.37, 0.40), 0.56) * mix(0.56, 1.38, r_crag) * mix(0.68, 1.20, flute);

	// Scree talus aprons in mid-elevation gullies
	vec3 scree = r_alb * vec3(0.30, 0.27, 0.22) * mix(0.72, 1.18, fine);
	float scree_mask = smoothstep(0.60, 0.86, slope) * smoothstep(25.0, 95.0, elev) * (1.0 - smoothstep(145.0, 225.0, elev));
	vec3 rock_base = mix(granite, scree, scree_mask * 0.44);

	// Dense dark emerald sub-alpine spruce timberline with organic clumpy treeline noise
	float canopy_n = fbm(v_world_pos.xz * 0.048);
	vec3 forest = mix(vec3(0.028, 0.056, 0.044), vec3(0.062, 0.102, 0.058), canopy_n) * mix(0.60, 1.30, r_crag);
	float tree_top = mix(118.0, 132.0, is_foothill) + macro * 52.0 + fine * 22.0;
	float tree_line = 1.0 - smoothstep(tree_top - 48.0, tree_top + 16.0, elev);
	float tree_slope = smoothstep(0.40, 0.72, slope + (canopy_n - 0.5) * 0.14);
	vec3 base = mix(rock_base, forest, tree_line * tree_slope * 0.90);

	// High massifs ONLY get dramatic wind-scoured snow couloirs & glacier caps exposing dark rock ribs!
	float snow_mask = 0.0;
	if (is_foothill < 0.5) {
		float snow_line = smoothstep(138.0 - r_crag * 58.0 + macro * 34.0, 232.0 - r_crag * 34.0, elev);
		// Steep cliff faces shed snow so razor-sharp dark granite teeth slice dramatically through snowfields!
		float snow_slope = smoothstep(0.56, 0.82, slope + (r_crag - 0.50) * 0.28 + (scree_gully - 0.45) * 0.24);
		float couloir = smoothstep(0.32, 0.72, scree_gully * 0.65 + flute * 0.35 + (elev - 220.0) * 0.004);
		// Keep sheer dark rocky ridges visible even high up
		float rock_break = smoothstep(0.72, 0.90, r_ribs) * smoothstep(0.78, 0.45, slope);
		snow_mask = clamp(snow_line * max(snow_slope, couloir * smoothstep(0.42, 0.68, slope) * 0.85) * (1.0 - rock_break * 0.78), 0.0, 1.0);
	} else {
		// Tiny subtle frost dustings only in highest shadowy foothill gullies
		snow_mask = smoothstep(145.0, 210.0, elev) * smoothstep(0.68, 0.88, slope) * smoothstep(0.55, 0.85, scree_gully) * 0.28;
	}

	// Physically grounded warm sunset snow vs cool blue-violet shadowed snow
	float sun_dot = max(dot(n, normalize(sun_dir)), 0.0);
	vec3 snow_shadow = vec3(0.36, 0.44, 0.60);
	vec3 snow_lit = vec3(0.96, 0.85, 0.70);
	vec3 snow_col = mix(snow_shadow, snow_lit, smoothstep(0.06, 0.62, sun_dot));

	// Ambient occlusion darkening inside deep rock crevices & fluted gullies
	float crevice_ao = mix(0.62, 1.0, clamp(r_crag * 0.65 + flute * 0.35, 0.0, 1.0));
	vec3 col = mix(base * crevice_ao, snow_col, snow_mask);

	// Crisp cool-indigo alpine depth haze + subtle warm sun-scatter (keeps silhouette sharp!)
	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 vdir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	float sun_scatter = pow(max(dot(vdir, normalize(sun_dir)), 0.0), 4.0);
	float haze = smoothstep(420.0, 1850.0, cam_d) * smoothstep(380.0, 20.0, elev);
	vec3 haze_col = mix(vec3(0.18, 0.23, 0.32), vec3(0.62, 0.50, 0.38), sun_scatter * 0.76);
	col = mix(col, haze_col, haze * 0.44);

	ALBEDO = col;
	// Strong procedural crag normal blend into rock normal map
	vec3 crag_tilt = vec3((r_ribs - 0.5) * 0.42 + (flute - 0.5) * 0.26, (strata - 0.78) * 0.34, 0.0);
	vec3 n_out = normalize((r_nrm * 2.0 - 1.0) + crag_tilt);
	NORMAL_MAP = mix(n_out * 0.5 + 0.5, vec3(0.5, 0.5, 1.0), snow_mask * 0.62);
	NORMAL_MAP_DEPTH = mix(2.55, 0.48, snow_mask);
	ROUGHNESS = mix(0.88, 0.52, snow_mask);
	SPECULAR = mix(0.18, 0.46, snow_mask);
}
