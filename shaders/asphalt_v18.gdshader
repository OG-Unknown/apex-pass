shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Apex Pass — Asphalt 8 Alps Motorsport Racing Tarmac (Sunlit Weathered Charcoal-Slate)
// Lifted out of crushed black into rich high-detail European circuit asphalt with satin golden sheen,
// twin worn rubber racing grooves, crisp FIA borders, checkered Start/Finish & aligned 2x3 grid boxes.

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap_anisotropic, repeat_enable;

uniform float is_mobile = 0.0;
uniform float fast_mode = 0.0;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 car_pos = vec3(0.0, 0.0, 0.0);
uniform vec3 car_forward = vec3(0.0, 0.0, -1.0);
uniform vec3 car_right = vec3(1.0, 0.0, 0.0);
uniform float total_track_len = 2000.0;
uniform float nitro_active = 0.0;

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

float draw_grid_box(float u_x, float s_m, float box_u, float box_s) {
	float dx = abs(u_x - box_u);
	float ds = s_m - box_s;
	float front_bar = step(abs(ds), 0.14) * step(dx, 0.088);
	float side_bars = step(abs(dx - 0.082), 0.0056) * step(ds, 0.12) * step(-3.0, ds);
	return clamp(front_bar + side_bars, 0.0, 1.0);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	vec2 road_uv = vec2(UV.x * 2.8, UV.y * 1.55);
	vec2 macro_uv = vec2(UV.x * 0.72, UV.y * 0.30);
	float s_m = UV.y * 6.5;

	vec3 raw_a = texture(asphalt_albedo, road_uv).rgb;
	vec3 macro_a = texture(asphalt_albedo, macro_uv).rgb;
	float r_tex = texture(asphalt_rough, road_uv).r;
	float macro_n = vnoise(v_world_pos.xz * 0.065);
	float streak = vnoise(vec2(UV.x * 16.0, UV.y * 0.18));

	// Realistic sunlit European weathered charcoal-slate asphalt (NOT pitch black!)
	float groove = exp(-pow((UV.x - 0.50) / 0.32, 2.0)) * 0.32
	             + exp(-pow((abs(UV.x - 0.50) - 0.19) / 0.11, 2.0)) * 0.68;
	vec3 alb = mix(raw_a, macro_a, 0.28) * vec3(0.76, 0.79, 0.85);
	alb *= mix(0.86, 1.14, macro_n);
	alb *= mix(1.0, 0.72, groove * 0.58);
	alb *= mix(0.94, 1.07, streak);

	// Subtle dusty tire-marble edge darkening near red/white FIA curbs
	float edge_dirt = smoothstep(0.14, 0.0, UV.x) + smoothstep(0.86, 1.0, UV.x);
	alb *= mix(1.0, 0.76, edge_dirt * 0.65);

	// Anti-aliased FIA track markings (clean warm-white borders + crisp dashed centerline outside grid)
	float aa_x = max(fwidth(UV.x) * 1.35, 0.0018);
	float wl = smoothstep(0.0108 + aa_x, 0.0074 - aa_x * 0.3, abs(UV.x - 0.032));
	float wr = smoothstep(0.0108 + aa_x, 0.0074 - aa_x * 0.3, abs(UV.x - 0.968));
	// Thin sporty cyan-slate motorsport inner edge accent right beside the white line on paddock straight
	float paddock_a = step(s_m, 118.0) + step(total_track_len - 42.0, s_m);
	float red_edge = smoothstep(0.0052 + aa_x, 0.0026 - aa_x * 0.3, abs(UV.x - 0.016)) * clamp(paddock_a, 0.0, 1.0);
	float not_grid = step(46.0, s_m) * step(s_m, total_track_len - 10.0);
	float dash_c = step(0.42, fract(UV.y * 0.44));
	float cl = smoothstep(0.0042 + aa_x, 0.0024 - aa_x * 0.3, abs(UV.x - 0.500)) * dash_c * 0.55 * not_grid;
	float white_line = max(max(wl, wr), cl);
	alb = mix(alb, vec3(0.88, 0.89, 0.87), white_line * 0.90);
	alb = mix(alb, vec3(0.76, 0.14, 0.12), red_edge * 0.72);

	// Checkered Start/Finish line right beneath Start/Finish gantry (s = 0..2.8m)
	if (s_m >= 0.0 && s_m <= 2.8 && UV.x > 0.036 && UV.x < 0.964) {
		float is_w = mod(floor(UV.x * 16.0) + floor(s_m / 0.7), 2.0);
		alb = mix(alb, mix(vec3(0.08, 0.09, 0.10), vec3(0.90, 0.90, 0.88), is_w), 0.92);
	}
	// Exact 2x3 staggered FIA Starting Grid aligned with player (s=18.0, lat=+2.60) & AI spawns
	if (s_m > 12.0 && s_m < 46.0) {
		float grid_m = 0.0;
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.663, 20.6));
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.322, 28.4));
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.678, 31.0));
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.322, 36.2));
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.678, 38.8));
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.322, 44.0));
		alb = mix(alb, vec3(0.84, 0.85, 0.83), grid_m * 0.78);
	}

	// Grounded AO contact shadow underneath player car (tight soft penumbra!)
	vec3 rel = v_world_pos - car_pos;
	float along = dot(rel, car_forward);
	float across = dot(rel, car_right);
	float car_sh = 1.0 - smoothstep(1.24, 0.72, abs(across)) * smoothstep(2.48, 1.66, abs(along)) * 0.86;
	float wheel_ao = 1.0 - exp(-(pow((abs(across) - 0.84) / 0.24, 2.0) + pow((abs(along) - 1.32) / 0.34, 2.0))) * 0.54;
	alb *= car_sh * wheel_ao;

	// Subtle tire skid traces behind wheels
	if (along < -1.2) {
		float trk_l = exp(-max(0.0, -along - 1.2) * 0.08);
		float trk = (exp(-pow((across + 0.82) / 0.14, 2.0)) + exp(-pow((across - 0.82) / 0.14, 2.0))) * trk_l;
		alb *= (1.0 - trk * 0.18);
	}

	// Warm ruby reflection glow on tarmac right behind rear taillights + electric cyan Nitro bounce!
	vec3 em_out = vec3(0.0);
	if (along < -1.85) {
		float bd = max(0.0, -along - 2.10);
		float s_len = exp(-bd * 1.05);
		float tail_g = (exp(-pow((across + 0.72) / (0.18 + bd * 0.11), 2.0)) + exp(-pow((across - 0.72) / (0.18 + bd * 0.11), 2.0))) * s_len;
		em_out += vec3(0.95, 0.06, 0.05) * tail_g * 0.26;
		if (nitro_active > 0.01) {
			float n_len = exp(-bd * 0.55);
			float n_glow = (exp(-pow((across + 0.44) / (0.28 + bd * 0.18), 2.0)) + exp(-pow((across - 0.44) / (0.28 + bd * 0.18), 2.0))) * n_len;
			em_out += vec3(0.14, 0.72, 1.0) * n_glow * nitro_active * 0.58;
		}
	}

	float n_fade = 1.0 - smoothstep(22.0, 96.0, cam_dist);
	vec3 n_road = texture(asphalt_normal, road_uv).rgb;
	if (fast_mode < 0.5) {
		vec3 n_micro = texture(asphalt_normal, road_uv * 2.15).rgb;
		n_road = mix(n_road, n_micro, 0.26 * (1.0 - smoothstep(8.0, 32.0, cam_dist)));
	}

	// Sleek dry-satin motorsport asphalt (rich charcoal readability, crisp normal-perturbed golden grain!)
	float base_r = clamp(mix(0.74, 0.56, groove * 0.45) + (r_tex - 0.5) * 0.14, 0.52, 0.86);
	vec3 vdir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 half_v = normalize(vdir + normalize(sun_dir));
	vec3 road_n = normalize(v_world_norm + vec3((n_road.x - 0.5) * 0.45, 0.0, (n_road.y - 0.5) * 0.45));
	float road_glint = pow(max(dot(road_n, half_v), 0.0), 64.0);
	float road_fresnel = pow(1.0 - clamp(dot(normalize(v_world_norm), vdir), 0.0, 1.0), 3.4);
	em_out += vec3(1.0, 0.80, 0.50) * road_glint * (0.04 + 0.14 * groove) * (1.0 - white_line);
	base_r = clamp(base_r - road_fresnel * 0.08, 0.42, 0.86);
	ALBEDO = alb;
	EMISSION = em_out;
	NORMAL_MAP = n_road;
	NORMAL_MAP_DEPTH = (fast_mode > 0.5 ? 0.72 : 0.94) * n_fade;
	ROUGHNESS = mix(base_r, 0.80, white_line * 0.7);
	METALLIC = 0.0;
	SPECULAR = 0.24;
}
