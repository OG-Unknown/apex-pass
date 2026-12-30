shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_ao : filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 sun_color : source_color = vec3(1.0, 0.78, 0.50);
uniform vec3 car_pos = vec3(0.0, 0.0, 0.0);
uniform vec3 car_forward = vec3(0.0, 0.0, -1.0);
uniform vec3 car_right = vec3(1.0, 0.0, 0.0);

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec3 v_world_tan;
varying vec3 v_world_bin;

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
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.13; a *= 0.5; }
	return v;
}

vec2 dir_to_equirect(vec3 d) {
	vec3 n = normalize(d);
	return vec2(atan(n.z, n.x) / (2.0 * PI) + 0.5, acos(clamp(n.y, -1.0, 1.0)) / PI);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world_tan = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	v_world_bin = normalize(cross(v_world_norm, v_world_tan));
}

void fragment() {
	// Dual-scale real scanned asphalt_04 for razor-sharp close-up AND zero macro tiling!
	vec2 road_uv = vec2(UV.x * 4.2, UV.y * 2.65);
	vec2 micro_uv = vec2(UV.x * 16.0, UV.y * 10.0);
	vec3 alb = texture(asphalt_albedo, road_uv).rgb;
	vec3 n_tex = texture(asphalt_normal, road_uv).rgb;
	vec3 n_micro = texture(asphalt_normal, micro_uv).rgb;
	float r_tex = texture(asphalt_rough, road_uv).r;
	float ao_tex = texture(asphalt_ao, road_uv).r;

	float macro = fbm(v_world_pos.xz * 0.16);
	float p_detail = fbm(v_world_pos.xz * 0.46);
	float wear = fbm(v_world_pos.xz * 2.4);

	// Branching weathered asphalt tar cracks (subtle photographic imperfection!)
	float cn = fbm(v_world_pos.xz * 0.75 + vec2(3.1, 7.4));
	float crack_line = 1.0 - abs(cn * 2.0 - 1.0);
	float crack_mask = smoothstep(0.955, 0.992, crack_line) * smoothstep(0.45, 0.72, macro);

	// Rich post-rain obsidian-charcoal asphalt (calibrated for asphalt_04 mean=0.51)
	alb *= ao_tex * mix(0.13, 0.25, macro);
	// Dark wet tar seal inside crack veins
	alb = mix(alb, vec3(0.012, 0.013, 0.014), crack_mask * 0.85);

	// Subtle worn tire track darkening
	float r1 = exp(-pow((UV.x - 0.24) / 0.072, 2.0));
	float r2 = exp(-pow((UV.x - 0.37) / 0.068, 2.0));
	float r3 = exp(-pow((UV.x - 0.63) / 0.072, 2.0));
	float r4 = exp(-pow((UV.x - 0.77) / 0.082, 2.0));
	float ruts = clamp(r1 + r2 + r3 + r4, 0.0, 1.0);
	alb *= mix(1.0, 0.56, ruts * 0.66);

	// Weathered double amber-yellow centerline & chipped off-white shoulder lines
	float yl = smoothstep(0.011, 0.0072, abs(UV.x - 0.482));
	float yr = smoothstep(0.011, 0.0072, abs(UV.x - 0.518));
	float ymask = max(yl, yr) * smoothstep(0.26, 0.62, wear + 0.16);
	vec3 ycol = vec3(0.56, 0.34, 0.042);

	float wl = smoothstep(0.012, 0.0080, abs(UV.x - 0.052));
	float wr = smoothstep(0.012, 0.0080, abs(UV.x - 0.948));
	float wmask = max(wl, wr) * smoothstep(0.28, 0.66, wear + 0.18);
	vec3 wcol = vec3(0.46, 0.47, 0.44);

	alb = mix(alb, ycol, ymask * 0.86);
	alb = mix(alb, wcol, wmask * 0.82);

	// Dark wet gravel/pine-needle dirt bleed softening BOTH asphalt edges naturally!
	float edge_noise = fbm(v_world_pos.xz * 3.8) * 0.045;
	float edge_d = clamp(smoothstep(0.065 + edge_noise, 0.0, UV.x) + smoothstep(0.935 - edge_noise, 1.0, UV.x), 0.0, 1.0);
	alb = mix(alb, vec3(0.025, 0.022, 0.018), edge_d * 0.90);

	// Organic puddles + CRISP DARK WET-RIM HALO around puddle edges!
	float gut_bias = exp(-pow((UV.x - 0.84) / 0.11, 2.0)) * 0.27 + exp(-pow((UV.x - 0.16) / 0.10, 2.0)) * 0.15;
	float puddle_raw = macro * 0.54 + p_detail * 0.46 + gut_bias + ruts * 0.20;
	float puddle = smoothstep(0.67, 0.74, puddle_raw);
	float wet_rim = smoothstep(0.55, 0.68, puddle_raw) * (1.0 - puddle);

	// Darken wet rim strongly — that single cue screams "real rain-soaked road"!
	alb *= mix(1.0, 0.34, wet_rim);
	alb *= mix(1.0, 0.22, puddle);

	// Combine primary + micro stone normals; flatten inside puddles with delicate wind ripples!
	vec3 n_map = normalize(mix(n_tex * 2.0 - 1.0, n_micro * 2.0 - 1.0, 0.34));
	vec2 rip_p = v_world_pos.xz * 7.5;
	vec2 ripple = vec2(
		vnoise(rip_p + vec2(TIME * 0.35, 0.0)) - vnoise(rip_p + vec2(TIME * 0.35 + 0.12, 0.0)),
		vnoise(rip_p + vec2(0.0, TIME * 0.28)) - vnoise(rip_p + vec2(0.0, TIME * 0.28 + 0.12))
	) * 0.16;
	n_map.xy = mix(n_map.xy * 1.38, ripple, puddle);
	NORMAL_MAP = n_map * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(1.55, 0.08, puddle);

	vec3 V_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 N_ref = normalize(v_world_norm + (v_world_tan * n_map.x + v_world_bin * n_map.y) * mix(0.28, 0.015, puddle));
	vec3 R_world = reflect(-V_world, N_ref);
	R_world.y = max(R_world.y, 0.016);
	vec2 eq_uv = dir_to_equirect(R_world);
	eq_uv.x = fract(eq_uv.x + 0.16);
	vec3 sky_refl = texture(sky_panorama, eq_uv).rgb * mix(1.0, 0.28, smoothstep(0.56, 0.04, UV.x));

	float ndv = clamp(dot(N_ref, V_world), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - ndv, 4.0);
	float sky_mix = clamp(fresnel * mix(0.04, 0.65, puddle) + wet_rim * fresnel * 0.18, 0.0, 0.68);
	vec3 final_col = mix(alb, sky_refl * 0.60, sky_mix);

	// Tight Grounded Car Contact AO + Fresh Dark Wet Tire Tracks Behind Rear Wheels!
	vec3 rel = v_world_pos - car_pos;
	float along = dot(rel, car_forward);
	float across = dot(rel, car_right);
	float sh_x = smoothstep(1.16, 0.76, abs(across));
	float sh_z = smoothstep(2.40, 1.82, abs(along));
	final_col *= (1.0 - sh_x * sh_z * 0.94);
	float wl_ao = exp(-(pow((abs(across) - 0.86) / 0.22, 2.0) + pow((abs(along) - 1.34) / 0.34, 2.0)));
	final_col *= (1.0 - wl_ao * 0.82);

	float trk = 0.0;
	if (along < -1.1) {
		float trk_len = exp(-max(0.0, -along - 1.2) * 0.065);
		float tl = exp(-pow((across + 0.84) / 0.135, 2.0));
		float tr = exp(-pow((across - 0.84) / 0.135, 2.0));
		trk = (tl + tr) * trk_len;
		final_col *= (1.0 - trk * 0.42 * (1.0 - puddle * 0.7));
	}

	// Crisp deep ruby taillight reflection streaks on wet puddles & tire tracks!
	if (along < -1.85) {
		float bd = max(0.0, -along - 2.15);
		float s_len = exp(-bd * 0.54);
		float l_b = exp(-pow((across + 0.68) / (0.14 + bd * 0.072), 2.0));
		float r_b = exp(-pow((across - 0.68) / (0.14 + bd * 0.072), 2.0));
		float tail_r = (l_b + r_b) * s_len * (0.18 + puddle * 1.05 + trk * 0.32) * (0.35 + 0.65 * fresnel);
		final_col += vec3(0.96, 0.025, 0.01) * tail_r * 1.25;
	}

	ALBEDO = final_col;
	// Forward+ SSR picks up puddles + wet tar cracks + fresh tire tracks as real mirror reflections!
	ROUGHNESS = clamp(mix(r_tex * 0.76, 0.020, puddle) - wet_rim * 0.24 - trk * 0.22 - crack_mask * 0.45, 0.018, 0.84);
	METALLIC = mix(0.02, 0.10, puddle);
	SPECULAR = mix(0.55, 0.98, max(puddle, wet_rim * 0.5));
}
