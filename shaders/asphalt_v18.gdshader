shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Apex Pass — Balanced Asphalt 8: Alps Racing Tarmac (Zero White Blowout!)
// Rich deep charcoal-slate asphalt, crisp FIA white/crimson borders, subtle satin sky Fresnel sheen,
// 5 dazzling localized alpine rain puddles, and glowing cyan speed chevrons.

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap, repeat_enable;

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
	float front_bar = step(abs(ds), 0.16) * step(dx, 0.092);
	float side_bars = step(abs(dx - 0.086), 0.0065) * step(ds, 0.14) * step(-3.1, ds);
	return clamp(front_bar + side_bars, 0.0, 1.0);
}

float puddle_patch(float s_m, float u_x, float cs, float cu, float rs, float ru, float n_jit) {
	float d = length(vec2((s_m - cs) / rs, (u_x - cu) / ru));
	return 1.0 - smoothstep(0.58, 1.0, d + n_jit * 0.24);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	vec2 road_uv = vec2(UV.x * 2.8, UV.y * 1.55);
	float s_m = UV.y * 6.5;

	vec3 raw_a = texture(asphalt_albedo, road_uv).rgb;
	float r_tex = texture(asphalt_rough, road_uv).r;
	float macro_n = vnoise(v_world_pos.xz * 0.065);

	// Rich deep satin charcoal-slate tarmac (high contrast, ZERO chalky blowout under ACES!)
	float groove = exp(-pow((UV.x - 0.50) / 0.30, 2.0)) * 0.24
	             + exp(-pow((abs(UV.x - 0.50) - 0.19) / 0.10, 2.0)) * 0.58;
	vec3 alb = raw_a * vec3(0.46, 0.50, 0.58);
	alb *= mix(0.86, 1.14, macro_n);
	alb *= mix(1.0, 0.68, groove * 0.62);

	float edge_dirt = smoothstep(0.13, 0.0, UV.x) + smoothstep(0.87, 1.0, UV.x);
	alb *= mix(1.0, 0.72, edge_dirt * 0.68);

	// 5 crisp localized alpine meltwater puddle patches!
	float pn = vnoise(vec2(s_m * 0.19, UV.x * 6.2)) - 0.5;
	float puddle = 0.0;
	puddle = max(puddle, puddle_patch(s_m, UV.x, 78.0, 0.38, 18.0, 0.22, pn));
	puddle = max(puddle, puddle_patch(s_m, UV.x, 380.0, 0.62, 22.0, 0.24, pn));
	puddle = max(puddle, puddle_patch(s_m, UV.x, 825.0, 0.35, 24.0, 0.25, pn));
	puddle = max(puddle, puddle_patch(s_m, UV.x, 1265.0, 0.64, 21.0, 0.22, pn));
	puddle = max(puddle, puddle_patch(s_m, UV.x, 1790.0, 0.42, 22.0, 0.24, pn));
	alb = mix(alb, alb * 0.48, puddle * 0.82);

	// Crisp anti-aliased FIA white edge lines + sporty crimson paddock edge strips
	float aa_x = max(fwidth(UV.x) * 1.25, 0.0018);
	float wl = smoothstep(0.013 + aa_x, 0.008 - aa_x * 0.3, abs(UV.x - 0.032));
	float wr = smoothstep(0.013 + aa_x, 0.008 - aa_x * 0.3, abs(UV.x - 0.968));
	float paddock_a = step(s_m, 118.0) + step(total_track_len - 42.0, s_m);
	float red_edge = smoothstep(0.006 + aa_x, 0.003 - aa_x * 0.3, abs(UV.x - 0.016)) * clamp(paddock_a, 0.0, 1.0);
	float red_edge_r = smoothstep(0.006 + aa_x, 0.003 - aa_x * 0.3, abs(UV.x - 0.984)) * clamp(paddock_a, 0.0, 1.0);
	float not_grid = step(46.0, s_m) * step(s_m, total_track_len - 10.0);
	float dash_c = step(0.46, fract(UV.y * 0.48));
	float cl = smoothstep(0.0052 + aa_x, 0.0026 - aa_x * 0.3, abs(UV.x - 0.500)) * dash_c * 0.72 * not_grid;
	float white_line = max(max(wl, wr), cl);
	alb = mix(alb, vec3(0.86, 0.87, 0.85), white_line * 0.92);
	alb = mix(alb, vec3(0.84, 0.12, 0.14), max(red_edge, red_edge_r) * 0.88);

	// Glowing Asphalt 8 painted cyan launch chevrons (subtle tasteful pulse!)
	vec3 em_out = vec3(0.0);
	if (s_m > 58.0 && s_m < 135.0 && abs(UV.x - 0.50) < 0.12) {
		float seg_s = fract((s_m - 58.0) / 14.0);
		float v_tip = abs(UV.x - 0.50) * 3.8;
		float band = smoothstep(0.11, 0.03, abs(seg_s - (0.36 + v_tip))) * smoothstep(0.12, 0.09, abs(UV.x - 0.50));
		float pulse = 0.62 + 0.38 * sin(TIME * 5.0 - s_m * 0.25);
		vec3 chev_c = vec3(0.12, 0.82, 1.0);
		alb = mix(alb, chev_c, band * 0.48);
		em_out += chev_c * band * pulse * 0.55;
	}

	if (s_m >= 0.0 && s_m <= 3.0 && UV.x > 0.036 && UV.x < 0.964) {
		float is_w = mod(floor(UV.x * 16.0) + floor(s_m / 0.75), 2.0);
		alb = mix(alb, mix(vec3(0.05, 0.06, 0.08), vec3(0.88, 0.88, 0.86), is_w), 0.94);
	}
	if (s_m > 12.0 && s_m < 46.0) {
		float grid_m = 0.0;
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.663, 20.6));
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.322, 28.4));
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.678, 31.0));
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.322, 36.2));
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.678, 38.8));
		grid_m = max(grid_m, draw_grid_box(UV.x, s_m, 0.322, 44.0));
		alb = mix(alb, vec3(0.85, 0.86, 0.84), grid_m * 0.86);
	}

	// Grounded AO contact shadow underneath player car
	vec3 rel = v_world_pos - car_pos;
	float along = dot(rel, car_forward);
	float across = dot(rel, car_right);
	float car_sh = 1.0 - smoothstep(1.26, 0.70, abs(across)) * smoothstep(2.50, 1.66, abs(along)) * 0.88;
	float wheel_ao = 1.0 - exp(-(pow((abs(across) - 0.84) / 0.24, 2.0) + pow((abs(along) - 1.32) / 0.34, 2.0))) * 0.56;
	alb *= car_sh * wheel_ao;

	// Crisp ruby taillight bounce + electric cyan Nitro reflection ribbon on tarmac!
	if (along < -1.80) {
		float bd = max(0.0, -along - 2.05);
		float s_len = exp(-bd * 0.95);
		float tail_g = (exp(-pow((across + 0.72) / (0.18 + bd * 0.12), 2.0)) + exp(-pow((across - 0.72) / (0.18 + bd * 0.12), 2.0))) * s_len;
		em_out += vec3(0.95, 0.08, 0.06) * tail_g * 0.34;
		if (nitro_active > 0.01) {
			float n_len = exp(-bd * 0.42);
			float n_glow = (exp(-pow((across + 0.44) / (0.30 + bd * 0.20), 2.0)) + exp(-pow((across - 0.44) / (0.30 + bd * 0.20), 2.0))) * n_len;
			em_out += vec3(0.10, 0.76, 1.0) * n_glow * nitro_active * 0.78;
		}
	}

	// Subtle controlled Fresnel sheen (crisp puddles shimmer WITHOUT blowing out dry asphalt!)
	vec3 vdir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 rdir = reflect(-vdir, normalize(v_world_norm));
	float fres = pow(1.0 - clamp(dot(normalize(v_world_norm), vdir), 0.0, 1.0), 4.0);
	float sun_dot_r = max(dot(rdir, normalize(sun_dir)), 0.0);
	float sun_spec = pow(sun_dot_r, mix(26.0, 140.0, puddle));
	vec3 sky_refl = mix(vec3(0.24, 0.44, 0.74), vec3(0.95, 0.78, 0.50), pow(sun_dot_r, 3.0) * 0.65);
	float wet_fres = mix(fres * 0.07, fres * 0.32 + 0.05, puddle);
	em_out += sky_refl * wet_fres * (1.0 - white_line * 0.80);
	em_out += vec3(1.0, 0.84, 0.58) * sun_spec * mix(0.06, 0.36, puddle);

	float n_fade = 1.0 - smoothstep(20.0, 88.0, cam_dist);
	vec3 n_road = texture(asphalt_normal, road_uv).rgb;
	if (fast_mode < 0.5) {
		vec3 n_micro = texture(asphalt_normal, road_uv * 2.15).rgb;
		n_road = mix(n_road, n_micro, 0.24 * (1.0 - smoothstep(8.0, 30.0, cam_dist)));
	}

	float base_r = clamp(mix(0.74, 0.56, groove * 0.48) + (r_tex - 0.5) * 0.14, 0.52, 0.84);
	float final_r = mix(base_r, 0.08, puddle);
	ALBEDO = alb;
	EMISSION = em_out;
	NORMAL_MAP = mix(n_road, vec3(0.5, 0.5, 1.0), puddle * 0.90);
	NORMAL_MAP_DEPTH = (fast_mode > 0.5 ? 0.78 : 0.98) * n_fade * (1.0 - puddle * 0.86);
	ROUGHNESS = mix(final_r, 0.82, white_line * 0.7);
	METALLIC = mix(0.0, 0.05, puddle);
	SPECULAR = mix(0.16, 0.66, puddle);
}
