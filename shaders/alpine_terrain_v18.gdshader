shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Apex Pass — Sunlit European Alps Meadow Grass & Triplanar Granite Cliff Terrain Shader

uniform sampler2D needle_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D needle_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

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
	float macro = vnoise(v_world_pos.xz * (is_valley > 0.5 ? 0.015 : 0.065));
	float mid = vnoise(v_world_pos.xz * (is_valley > 0.5 ? 0.048 : 0.22) + vec2(3.7, 8.2));
	float n_fade = 1.0 - smoothstep(32.0, 140.0, cam_dist);

	// Triplanar-friendly cliff coordinates so steep Alpine embankments NEVER stretch vertically!
	vec2 cliff_uv = vec2((v_world_pos.x + v_world_pos.z) * 0.065, v_world_pos.y * 0.11);
	float strata = vnoise(vec2(v_world_pos.y * 0.28 + macro * 2.2, (v_world_pos.x - v_world_pos.z) * 0.035));
	vec3 rk_raw = texture(rock_albedo, cliff_uv).rgb;
	vec3 granite = mix(vec3(0.32, 0.35, 0.40), vec3(0.56, 0.53, 0.49), strata * 0.72 + mid * 0.28);
	vec3 cliff_col = mix(granite, rk_raw * vec3(0.62, 0.62, 0.66), 0.34) * mix(0.76, 1.18, macro);

	vec3 col;
	vec3 nrm;
	if (is_valley > 0.5) {
		// Lush sunlit rolling European alpine meadow & deep evergreen forest floor
		vec2 uv_v1 = v_world_pos.xz * 0.018;
		vec3 gr_v = texture(moss_albedo, uv_v1).rgb;
		if (fast_mode < 0.5) {
			vec2 uv_v2 = v_world_pos.xz * 0.058 + vec2(2.1, 4.7);
			gr_v = mix(gr_v, texture(moss_albedo, uv_v2).rgb, 0.40);
		}
		vec3 meadow = mix(vec3(0.11, 0.22, 0.08), vec3(0.24, 0.33, 0.12), macro * 0.72 + mid * 0.28);
		col = mix(gr_v * vec3(0.74, 0.88, 0.58), meadow, 0.52);
		float rock_v = 1.0 - smoothstep(0.58, 0.82, slope + (macro - 0.5) * 0.12);
		col = mix(col, cliff_col, rock_v);
		nrm = mix(texture(moss_normal, uv_v1).rgb, texture(rock_normal, cliff_uv).rgb, rock_v);
		NORMAL_MAP_DEPTH = 0.78 * n_fade;
		ROUGHNESS = 0.90;
		SPECULAR = 0.08;
	} else {
		// Roadside sunlit alpine meadow grass, pine needle floor, crisp limestone cliff walls & gravel shoulder
		vec2 uv1 = v_world_pos.xz * 0.15;
		vec2 uv2 = v_world_pos.xz * 0.46 + vec2(1.9, 5.4);
		vec3 grass_base = texture(moss_albedo, uv1).rgb;
		if (fast_mode < 0.5) {
			grass_base = mix(grass_base, texture(moss_albedo, uv2).rgb, 0.42);
		}
		vec3 grass = grass_base * mix(vec3(0.68, 0.86, 0.52), vec3(0.96, 0.94, 0.58), macro * 0.65);
		if (fast_mode < 0.5) {
			vec3 pine_floor = texture(needle_albedo, uv1 * 0.85).rgb * vec3(0.50, 0.48, 0.34);
			float needle_w = smoothstep(0.56, 0.86, macro * 0.6 + mid * 0.4) * 0.34;
			col = mix(grass, pine_floor, needle_w);
		} else {
			col = grass * mix(0.86, 1.12, macro * 0.6 + mid * 0.4);
		}
		// Crisp Dolomites/Alps rock exposure on embankment walls (eliminates flat green vertical wall look!)
		float rock_w = 1.0 - smoothstep(0.58, 0.84, slope + (macro - 0.5) * 0.16);
		col = mix(col, cliff_col, rock_w);
		col *= mix(0.84, 1.12, mid);

		vec3 n_gr = texture(moss_normal, uv2).rgb;
		vec3 n_rk = texture(rock_normal, cliff_uv).rgb;
		nrm = mix(n_gr, n_rk, rock_w);

		// Clean motorsport gravel runoff shoulder immediately beside red/white FIA curb!
		float grav_w = clamp(v_color.r, 0.0, 1.0);
		vec3 grav = texture(scree_albedo, uv2 * 0.85).rgb * vec3(0.64, 0.64, 0.62);
		col = mix(col, grav, grav_w * 0.85);
		nrm = mix(nrm, texture(scree_normal, uv2 * 0.85).rgb, grav_w * 0.65);
		NORMAL_MAP_DEPTH = (fast_mode > 0.5 ? 1.15 : 1.55) * n_fade;
		ROUGHNESS = mix(0.88, 0.80, grav_w);
		SPECULAR = 0.12;
	}

	// Warm golden-hour atmospheric distance haze melting smoothly into the horizon
	vec3 vdir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	float sun_sc = pow(max(dot(vdir, normalize(sun_dir)), 0.0), 3.0);
	float haze = smoothstep(260.0, 1500.0, cam_dist) * (is_valley > 0.5 ? 0.38 : 0.16);
	vec3 haze_col = mix(vec3(0.46, 0.58, 0.72), vec3(0.92, 0.72, 0.50), sun_sc * 0.65);

	ALBEDO = mix(col, haze_col, haze);
	NORMAL_MAP = nrm;
}
