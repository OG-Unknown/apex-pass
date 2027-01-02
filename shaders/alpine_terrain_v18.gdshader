shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Apex Pass — Vibrant Sunlit European Alps Meadow & Layered Granite Cliff Terrain Shader
// Fast mobile filter_linear_mipmap (zero anisotropic cost!) + rich aerial meadow patchwork (NO flat olive sheet!)

uniform sampler2D needle_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D needle_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D scree_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D scree_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform float is_valley = 0.0;
uniform float fast_mode = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec4 v_color;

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
	v_color = COLOR;
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 n = normalize(v_world_norm);
	float slope = clamp(abs(n.y), 0.0, 1.0);
	float macro = vnoise(v_world_pos.xz * (is_valley > 0.5 ? 0.014 : 0.065));
	float mid = vnoise(v_world_pos.xz * (is_valley > 0.5 ? 0.052 : 0.22) + vec2(3.7, 8.2));
	float n_fade = 1.0 - smoothstep(28.0, 130.0, cam_dist);

	vec2 cliff_uv = vec2((v_world_pos.x + v_world_pos.z) * 0.065, v_world_pos.y * 0.11);
	float strata = vnoise(vec2(v_world_pos.y * 0.28 + macro * 2.2, (v_world_pos.x - v_world_pos.z) * 0.035));
	vec3 rk_raw = texture(rock_albedo, cliff_uv).rgb;
	vec3 granite = mix(vec3(0.26, 0.31, 0.39), vec3(0.54, 0.50, 0.46), strata * 0.72 + mid * 0.28);
	vec3 cliff_col = mix(granite, rk_raw * vec3(0.64, 0.65, 0.70), 0.38) * mix(0.72, 1.24, macro);

	vec3 col;
	vec3 nrm = vec3(0.5, 0.5, 1.0);
	if (is_valley > 0.5) {
		// Rich layered Alpine patchwork: deep pine carpets, golden meadows, scree basins & glacial rock ridges!
		vec2 uv_v1 = v_world_pos.xz * 0.024;
		vec3 gr_v = texture(moss_albedo, uv_v1).rgb;
		float patch_m = vnoise(v_world_pos.xz * 0.0085 + vec2(4.2, 1.7));
		vec3 deep_pine = vec3(0.05, 0.16, 0.07);
		vec3 lush_meadow = vec3(0.16, 0.34, 0.10);
		vec3 sunlit_gold = vec3(0.30, 0.38, 0.12);
		vec3 meadow = mix(deep_pine, lush_meadow, smoothstep(0.20, 0.68, macro));
		meadow = mix(meadow, sunlit_gold, smoothstep(0.60, 0.92, patch_m) * 0.65);
		col = mix(gr_v * vec3(0.56, 0.78, 0.44), meadow, 0.54) * mix(0.76, 1.22, mid);
		float rock_v = 1.0 - smoothstep(0.60, 0.84, slope + (macro - 0.5) * 0.14);
		col = mix(col, cliff_col, rock_v);
		if (fast_mode < 0.5) {
			nrm = mix(texture(moss_normal, uv_v1).rgb, texture(rock_normal, cliff_uv).rgb, rock_v);
			NORMAL_MAP_DEPTH = 0.72 * n_fade;
		} else {
			NORMAL_MAP_DEPTH = 0.0;
		}
		ROUGHNESS = 0.92;
		SPECULAR = 0.06;
	} else {
		// Crisp roadside sunlit emerald meadow, rich forest litter, sharp Alpine cliffs & pale gravel shoulder!
		vec2 uv1 = v_world_pos.xz * 0.16;
		vec3 grass_base = texture(moss_albedo, uv1).rgb;
		vec3 grass = grass_base * mix(vec3(0.54, 0.88, 0.40), vec3(0.95, 0.94, 0.48), macro * 0.55);
		vec3 pine_floor = texture(needle_albedo, uv1 * 0.82).rgb * vec3(0.46, 0.42, 0.28);

		float needle_w = smoothstep(0.58, 0.88, macro * 0.6 + mid * 0.4) * 0.30;
		float rock_w = 1.0 - smoothstep(0.58, 0.84, slope + (macro - 0.5) * 0.16);
		col = mix(grass, pine_floor, needle_w);
		col = mix(col, cliff_col, rock_w);
		col *= mix(0.82, 1.18, mid);

		float grav_w = clamp(v_color.r, 0.0, 1.0);
		vec3 grav = texture(scree_albedo, uv1 * 1.45).rgb * vec3(0.62, 0.64, 0.68);
		col = mix(col, grav, grav_w * 0.85);
		if (fast_mode < 0.5) {
			nrm = mix(texture(moss_normal, uv1).rgb, texture(rock_normal, cliff_uv).rgb, rock_w);
			nrm = mix(nrm, texture(scree_normal, uv1 * 1.45).rgb, grav_w * 0.60);
			NORMAL_MAP_DEPTH = 1.25 * n_fade;
		} else {
			nrm = texture(moss_normal, uv1).rgb;
			NORMAL_MAP_DEPTH = 0.85 * n_fade;
		}
		ROUGHNESS = mix(0.88, 0.78, grav_w);
		SPECULAR = 0.10;
	}

	// Crisp cool-blue + warm-sun horizon haze melting smoothly into the Alps!
	vec3 vdir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	float sun_sc = pow(max(dot(vdir, normalize(sun_dir)), 0.0), 2.8);
	float haze = smoothstep(280.0, 1550.0, cam_dist) * (is_valley > 0.5 ? 0.40 : 0.14);
	vec3 haze_col = mix(vec3(0.42, 0.60, 0.84), vec3(0.98, 0.78, 0.50), sun_sc * 0.68);

	ALBEDO = mix(col, haze_col, haze);
	NORMAL_MAP = nrm;
}
