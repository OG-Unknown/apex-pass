shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Pass 08B — Sunlit Asphalt 8 Desert Canyon Terrain & Red-Rock Canyon Rim
// Zero green alpine grass! Warm sunlit sandy gravel floor + stratified canyon sandstone cuts
// + golden-blue atmospheric perspective blending seamlessly into puresky_sunlit.hdr.
uniform sampler2D grass_diff_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_nor_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_diff_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nor_tex : hint_normal, filter_linear_mipmap, repeat_enable;

uniform bool is_mountain_ring = false;
uniform vec3 haze_color : source_color = vec3(0.76, 0.78, 0.86);
uniform float haze_start = 210.0;
uniform float haze_end = 980.0;
uniform float haze_strength : hint_range(0.0, 1.0) = 0.62;

varying vec3 v_world_pos;
varying vec3 v_world_n;
varying float v_dist;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_dist = length(wp.xyz - CAMERA_POSITION_WORLD);
}

void fragment() {
	float slope = clamp(v_world_n.y, 0.0, 1.0);
	vec3 alb;
	vec3 n_out = vec3(0.5, 0.5, 1.0);
	float nor_w = 0.0;

	if (is_mountain_ring) {
		// Distant sunlit red-tan sandstone canyon rim with horizontal strata bands!
		vec2 uv_m = vec2((v_world_pos.x + v_world_pos.z) * 0.010, v_world_pos.y * 0.028);
		vec3 r_col = texture(rock_diff_tex, uv_m).rgb;
		float strata = 0.78 + 0.34 * sin(v_world_pos.y * 0.16 + sin(v_world_pos.x * 0.018) * 1.6);
		vec3 base_mesa = r_col * vec3(1.52, 1.18, 0.92) * strata;
		vec3 sandy_talus = vec3(0.68, 0.51, 0.34) * (0.85 + 0.30 * r_col.r);
		float rock_elev = smoothstep(4.0, 32.0, v_world_pos.y) + (1.0 - smoothstep(0.55, 0.85, slope));
		alb = mix(sandy_talus, base_mesa, clamp(rock_elev, 0.0, 1.0));
		n_out = texture(rock_nor_tex, uv_m).rgb;
		nor_w = 0.55;
	} else {
		// Pass 09 Fast — Dual-scale desert sand + gravel tint + scree breakup (1 noise + 1 sand fetch = ultra-fast!)
		vec2 uv_sand = v_world_pos.xz * 0.14;
		vec2 uv_rock_x = vec2(v_world_pos.z * 0.065, v_world_pos.y * 0.085);
		vec2 uv_rock_z = vec2(v_world_pos.x * 0.065, v_world_pos.y * 0.085);
		vec2 uv_rock = mix(uv_rock_z, uv_rock_x, step(abs(v_world_n.z), abs(v_world_n.x)));

		float rock_w = 1.0 - smoothstep(0.56, 0.78, slope);

		vec2 ddx_s = dFdx(uv_sand); vec2 ddy_s = dFdy(uv_sand);
		vec3 s_col = textureGrad(grass_diff_tex, uv_sand, ddx_s, ddy_s).rgb;
		float n_macro = vnoise2(v_world_pos.xz * 0.048);
		float scree_patch = smoothstep(0.35, 0.78, sin(v_world_pos.x * 0.09 + n_macro * 4.2) * cos(v_world_pos.z * 0.08 - n_macro * 3.1) * 0.5 + 0.5);

		// Warm Nevada golden-tan sand broken up by darker sun-baked scree earth & pebble grit
		float near_grit = (1.0 - smoothstep(14.0, 52.0, v_dist)) * (vnoise2(v_world_pos.xz * 0.62) - 0.5);
		vec3 sand_tint = mix(vec3(1.12, 0.90, 0.66), vec3(1.48, 1.18, 0.86), n_macro);
		vec3 earth_tint = vec3(0.68, 0.52, 0.36);
		alb = s_col * mix(sand_tint, earth_tint, scree_patch * 0.54) * (0.84 + 0.32 * n_macro + near_grit * 0.42);

		// Subtle talus / gorge depth darkening below road level
		float gorge_ao = mix(0.64, 1.0, smoothstep(-32.0, -3.5, v_world_pos.y));
		alb *= gorge_ao;

		nor_w = 1.0 - smoothstep(24.0, 68.0, v_dist);
		if (nor_w > 0.01) {
			n_out = textureGrad(grass_nor_tex, uv_sand, ddx_s, ddy_s).rgb;
		}
		if (rock_w > 0.02) {
			vec2 ddx_r = dFdx(uv_rock); vec2 ddy_r = dFdy(uv_rock);
			vec3 r_col = textureGrad(rock_diff_tex, uv_rock, ddx_r, ddy_r).rgb;
			r_col *= vec3(1.40, 1.04, 0.76) * (0.86 + 0.24 * n_macro) * gorge_ao;
			alb = mix(alb, r_col, rock_w);
			if (nor_w > 0.01) {
				vec3 nr = textureGrad(rock_nor_tex, uv_rock, ddx_r, ddy_r).rgb;
				n_out = mix(n_out, nr, rock_w);
			}
		}
	}

	float h_t = clamp((v_dist - haze_start) / max(1.0, haze_end - haze_start), 0.0, 1.0);
	float haze = pow(h_t, 1.28) * haze_strength;

	ALBEDO = mix(alb, haze_color, haze);
	EMISSION = haze_color * haze * (is_mountain_ring ? 0.36 : 0.14);
	NORMAL_MAP = n_out;
	NORMAL_MAP_DEPTH = (is_mountain_ring ? 0.80 : 1.15) * nor_w;
	METALLIC = 0.0;
	ROUGHNESS = is_mountain_ring ? 0.92 : 0.88;
	SPECULAR = 0.14;
}
