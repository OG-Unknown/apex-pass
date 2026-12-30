shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_ao : filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_disp : filter_linear_mipmap, repeat_enable;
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

// Delicate sparse concentric raindrop ripple rings across puddle cells!
vec2 rain_ripples(vec2 wp, float t) {
	vec2 g = vec2(0.0);
	for (int layer = 0; layer < 3; layer++) {
		float scale = (layer == 0) ? 2.4 : ((layer == 1) ? 3.9 : 6.1);
		vec2 p = wp * scale + vec2(float(layer) * 11.3, float(layer) * 5.7);
		vec2 cell = floor(p);
		vec2 local = fract(p) - 0.5;
		float rnd = hash21(cell + float(layer) * 19.1);
		// Keep only a natural fraction of cells actively rippling at once
		float active_mask = smoothstep(0.32, 0.72, rnd);
		vec2 center = (vec2(hash21(cell + 1.7), hash21(cell + 9.2)) - 0.5) * 0.44;
		float life = fract(t * (0.42 + rnd * 0.38) + rnd);
		vec2 dvec = local - center;
		float dist = length(dvec) + 1e-4;
		float ring_r = life * 0.44;
		float fade = (1.0 - life) * (1.0 - life) * smoothstep(0.0, 0.12, life);
		float wave = sin((dist - ring_r) * 64.0) * exp(-abs(dist - ring_r) * 22.0) * fade * active_mask;
		g += (dvec / dist) * wave * 0.13;
	}
	return g;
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
	vec2 road_uv = vec2(UV.x * 4.0, UV.y * 2.55);
	vec2 micro_uv = vec2(UV.x * 16.5, UV.y * 10.5);

	// Lightweight parallax micro-relief offset from real scanned asphalt_04 heightmap!
	float h0 = texture(asphalt_disp, road_uv).r;
	vec3 v_tan = normalize(vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.25)));
	vec2 pom_uv = road_uv - v_tan.xy * ((h0 - 0.5) * 0.014);

	vec3 alb = texture(asphalt_albedo, pom_uv).rgb;
	vec3 n_tex = texture(asphalt_normal, pom_uv).rgb;
	vec3 n_micro = texture(asphalt_normal, micro_uv).rgb;
	float r_tex = texture(asphalt_rough, pom_uv).r;
	float ao_tex = texture(asphalt_ao, pom_uv).r;
	float disp = texture(asphalt_disp, pom_uv).r;

	float macro = fbm(v_world_pos.xz * 0.16);
	float p_detail = fbm(v_world_pos.xz * 0.46);
	float wear = fbm(v_world_pos.xz * 2.4);

	// Fine weathered tar-sealed branching cracks
	float cn = fbm(v_world_pos.xz * 0.78 + vec2(3.1, 7.4));
	float crack_mask = smoothstep(0.958, 0.992, 1.0 - abs(cn * 2.0 - 1.0)) * smoothstep(0.42, 0.70, macro);

	// Deep post-rain obsidian asphalt preserving sharp stone-chip micro-contrast
	alb *= ao_tex * mix(0.12, 0.24, macro) * mix(0.82, 1.18, disp);
	alb = mix(alb, vec3(0.010, 0.011, 0.012), crack_mask * 0.88);

	float r1 = exp(-pow((UV.x - 0.24) / 0.072, 2.0));
	float r2 = exp(-pow((UV.x - 0.37) / 0.068, 2.0));
	float r3 = exp(-pow((UV.x - 0.63) / 0.072, 2.0));
	float r4 = exp(-pow((UV.x - 0.77) / 0.082, 2.0));
	float ruts = clamp(r1 + r2 + r3 + r4, 0.0, 1.0);
	alb *= mix(1.0, 0.55, ruts * 0.68);

	// Crisp worn double amber-yellow centerline & chipped off-white edge lines
	float yl = smoothstep(0.0105, 0.0070, abs(UV.x - 0.482));
	float yr = smoothstep(0.0105, 0.0070, abs(UV.x - 0.518));
	float ymask = max(yl, yr) * smoothstep(0.28, 0.64, wear + 0.16);
	float wl = smoothstep(0.0115, 0.0078, abs(UV.x - 0.052));
	float wr = smoothstep(0.0115, 0.0078, abs(UV.x - 0.948));
	float wmask = max(wl, wr) * smoothstep(0.30, 0.66, wear + 0.18);
	alb = mix(alb, vec3(0.56, 0.34, 0.042), ymask * 0.88);
	alb = mix(alb, vec3(0.46, 0.47, 0.44), wmask * 0.84);

	// Organic pine-needle / dark gravel edge transition
	float edge_n = fbm(v_world_pos.xz * 4.2) * 0.048;
	float edge_d = clamp(smoothstep(0.068 + edge_n, 0.0, UV.x) + smoothstep(0.932 - edge_n, 1.0, UV.x), 0.0, 1.0);
	alb = mix(alb, vec3(0.022, 0.020, 0.016), edge_d * 0.92);

	// Height-aware puddles fill LOW asphalt aggregate crevices first!
	float gut_bias = exp(-pow((UV.x - 0.84) / 0.11, 2.0)) * 0.27 + exp(-pow((UV.x - 0.16) / 0.10, 2.0)) * 0.15;
	float puddle_raw = macro * 0.54 + p_detail * 0.46 + gut_bias + ruts * 0.20 + (0.5 - disp) * 0.14;
	float puddle = smoothstep(0.67, 0.73, puddle_raw);
	float wet_rim = smoothstep(0.54, 0.68, puddle_raw) * (1.0 - puddle);

	alb *= mix(1.0, 0.30, wet_rim);
	alb *= mix(1.0, 0.20, puddle);

	// Concentric physical raindrop ripple rings + micro-wind waves inside puddles!
	vec3 n_map = normalize(mix(n_tex * 2.0 - 1.0, n_micro * 2.0 - 1.0, 0.38));
	vec2 drop_n = rain_ripples(v_world_pos.xz, TIME + 1.7);
	vec2 wind_n = vec2(
		vnoise(v_world_pos.xz * 8.0 + vec2(TIME * 0.3, 0.0)) - 0.5,
		vnoise(v_world_pos.xz * 8.0 + vec2(0.0, TIME * 0.25)) - 0.5
	) * 0.05;
	n_map.xy = mix(n_map.xy * 1.48, drop_n + wind_n, puddle);
	NORMAL_MAP = n_map * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(1.65, 0.10, puddle);

	vec3 V_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 N_ref = normalize(v_world_norm + (v_world_tan * n_map.x + v_world_bin * n_map.y) * mix(0.28, 0.04, puddle));
	vec3 R_world = reflect(-V_world, N_ref);
	R_world.y = max(R_world.y, 0.014);
	vec2 eq_uv = dir_to_equirect(R_world);
	eq_uv.x = fract(eq_uv.x + 0.16);
	vec3 sky_refl = texture(sky_panorama, eq_uv).rgb * mix(1.0, 0.24, smoothstep(0.56, 0.04, UV.x));
	float sky_l = dot(sky_refl, vec3(0.2126, 0.7152, 0.0722));
	sky_refl += sky_refl * pow(smoothstep(0.45, 0.95, sky_l), 2.0) * 2.2;

	float ndv = clamp(dot(N_ref, V_world), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - ndv, 3.9);
	float sky_mix = clamp(fresnel * mix(0.04, 0.68, puddle) + wet_rim * fresnel * 0.20, 0.0, 0.72);
	vec3 final_col = mix(alb, sky_refl * 0.58, sky_mix);

	// Tight Grounded Car Contact AO + Fresh Dark Wet Tire Tracks
	vec3 rel = v_world_pos - car_pos;
	float along = dot(rel, car_forward);
	float across = dot(rel, car_right);
	final_col *= (1.0 - smoothstep(1.16, 0.76, abs(across)) * smoothstep(2.40, 1.82, abs(along)) * 0.95);
	final_col *= (1.0 - exp(-(pow((abs(across) - 0.86) / 0.22, 2.0) + pow((abs(along) - 1.34) / 0.34, 2.0))) * 0.84);

	float trk = 0.0;
	if (along < -1.1) {
		float trk_len = exp(-max(0.0, -along - 1.2) * 0.065);
		trk = (exp(-pow((across + 0.84) / 0.13, 2.0)) + exp(-pow((across - 0.84) / 0.13, 2.0))) * trk_len;
		final_col *= (1.0 - trk * 0.44 * (1.0 - puddle * 0.7));
	}

	// Deep ruby-crimson taillight reflection streaks rippling through puddles
	if (along < -1.85) {
		float bd = max(0.0, -along - 2.15);
		float s_len = exp(-bd * 0.54);
		float l_b = exp(-pow((across + 0.68) / (0.14 + bd * 0.072), 2.0));
		float r_b = exp(-pow((across - 0.68) / (0.14 + bd * 0.072), 2.0));
		float tail_r = (l_b + r_b) * s_len * (0.18 + puddle * 1.12 + trk * 0.35) * (0.35 + 0.65 * fresnel);
		final_col += vec3(0.88, 0.008, 0.015) * tail_r * 1.15;
	}

	ALBEDO = final_col;
	ROUGHNESS = clamp(mix(r_tex * 0.74, 0.018, puddle) - wet_rim * 0.24 - trk * 0.24 - crack_mask * 0.46, 0.016, 0.82);
	METALLIC = mix(0.02, 0.12, puddle);
	SPECULAR = mix(0.58, 0.98, max(puddle, wet_rim * 0.5));
}
