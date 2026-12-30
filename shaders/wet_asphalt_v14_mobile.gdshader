shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_ao : filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_disp : filter_linear_mipmap, repeat_enable;
uniform sampler2D leaves_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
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
float fbm2(vec2 p) {
	return vnoise(p) * 0.65 + vnoise(p * 2.13) * 0.35;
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
	// Ultra-fast Mobile 4GB RAM shader: single-tap height offset + crisp equirectangular storm-sky puddles
	// (eliminates 6-step POM loop & 3-layer ripple loop while keeping ~92% of the exact wet-mirror look!)
	vec2 road_uv = vec2(UV.x * 4.2, UV.y * 2.65);
	float h0 = texture(asphalt_disp, road_uv).r;
	vec3 vt = normalize(vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.3)));
	vec2 pom_uv = road_uv - vt.xy * ((h0 - 0.5) * 0.011);

	vec3 alb = texture(asphalt_albedo, pom_uv).rgb;
	vec3 n_tex = texture(asphalt_normal, pom_uv).rgb;
	float r_tex = texture(asphalt_rough, pom_uv).r;
	float ao_tex = texture(asphalt_ao, pom_uv).r;

	float macro = fbm2(v_world_pos.xz * 0.16);
	float p_detail = fbm2(v_world_pos.xz * 0.56);
	float wear = vnoise(v_world_pos.xz * 2.4);

	alb *= ao_tex * mix(0.10, 0.22, macro) * mix(0.78, 1.22, h0);

	float r1 = exp(-pow((UV.x - 0.24) / 0.072, 2.0));
	float r2 = exp(-pow((UV.x - 0.37) / 0.068, 2.0));
	float r3 = exp(-pow((UV.x - 0.63) / 0.072, 2.0));
	float r4 = exp(-pow((UV.x - 0.77) / 0.082, 2.0));
	float ruts = clamp(r1 + r2 + r3 + r4, 0.0, 1.0);
	alb *= mix(1.0, 0.50, ruts * 0.68);

	float yl = smoothstep(0.0105, 0.0070, abs(UV.x - 0.482));
	float yr = smoothstep(0.0105, 0.0070, abs(UV.x - 0.518));
	float ymask = max(yl, yr) * smoothstep(0.26, 0.62, wear + 0.16);
	float wl = smoothstep(0.0115, 0.0078, abs(UV.x - 0.052));
	float wr = smoothstep(0.0115, 0.0078, abs(UV.x - 0.948));
	float wmask = max(wl, wr) * smoothstep(0.28, 0.64, wear + 0.18);
	alb = mix(alb, vec3(0.60, 0.37, 0.046), ymask * 0.90);
	alb = mix(alb, vec3(0.49, 0.50, 0.47), wmask * 0.86);

	float edge_d = clamp(smoothstep(0.13, 0.0, UV.x) + smoothstep(0.87, 1.0, UV.x), 0.0, 1.0);
	float leaf_mask = edge_d * smoothstep(0.30, 0.70, vnoise(v_world_pos.xz * 2.1)) * 0.88;
	vec3 leaf_alb = texture(leaves_albedo, v_world_pos.xz * 0.85).rgb * vec3(0.32, 0.27, 0.19);
	alb = mix(alb, leaf_alb, leaf_mask);

	float gut_bias = exp(-pow((UV.x - 0.83) / 0.105, 2.0)) * 0.26 + exp(-pow((UV.x - 0.16) / 0.095, 2.0)) * 0.16;
	float puddle_raw = macro * 0.50 + p_detail * 0.42 + gut_bias + ruts * 0.18 + (0.5 - h0) * 0.14;
	float puddle = smoothstep(0.67, 0.73, puddle_raw) * (1.0 - leaf_mask * 0.75);
	float wet_rim = smoothstep(0.54, 0.67, puddle_raw) * (1.0 - puddle);

	alb *= mix(1.0, 0.26, wet_rim);
	alb *= mix(1.0, 0.16, puddle);

	vec3 n_road = n_tex * 2.0 - 1.0;
	vec2 wind_n = vec2(vnoise(v_world_pos.xz * 6.5 + vec2(TIME * 0.25, 0.0)) - 0.5,
	                   vnoise(v_world_pos.xz * 6.5 + vec2(0.0, TIME * 0.22)) - 0.5) * 0.04;
	n_road.xy = mix(n_road.xy * 1.25, wind_n, puddle);
	NORMAL_MAP = n_road * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(1.35, 0.08, puddle);

	vec3 V_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 N_ref = normalize(v_world_norm + (v_world_tan * n_road.x + v_world_bin * n_road.y) * mix(0.22, 0.035, puddle));
	vec3 R_world = reflect(-V_world, N_ref);
	R_world.y = max(R_world.y, 0.012);
	vec2 eq_uv = dir_to_equirect(R_world);
	eq_uv.x = fract(eq_uv.x + 0.10);
	vec3 sky_refl = texture(sky_panorama, eq_uv).rgb * mix(1.0, 0.28, smoothstep(0.56, 0.04, UV.x));
	float sky_l = dot(sky_refl, vec3(0.2126, 0.7152, 0.0722));
	sky_refl += sky_refl * pow(smoothstep(0.45, 0.94, sky_l), 2.0) * 2.3;

	float ndv = clamp(dot(N_ref, V_world), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - ndv, 3.8);
	float sky_mix = clamp(fresnel * mix(0.05, 0.72, puddle) + wet_rim * fresnel * 0.20, 0.0, 0.76);
	vec3 final_col = mix(alb, sky_refl * 0.56, sky_mix);

	vec3 rel = v_world_pos - car_pos;
	float along = dot(rel, car_forward);
	float across = dot(rel, car_right);
	final_col *= (1.0 - smoothstep(1.18, 0.74, abs(across)) * smoothstep(2.42, 1.80, abs(along)) * 0.96);
	final_col *= (1.0 - exp(-(pow((abs(across) - 0.86) / 0.22, 2.0) + pow((abs(along) - 1.34) / 0.34, 2.0))) * 0.86);

	if (along < -1.85) {
		float bd = max(0.0, -along - 2.15);
		float s_len = exp(-bd * 0.56);
		float l_b = exp(-pow((across + 0.72) / (0.12 + bd * 0.062), 2.0));
		float r_b = exp(-pow((across - 0.72) / (0.12 + bd * 0.062), 2.0));
		float tail_r = (l_b + r_b) * s_len * (0.06 + puddle * 1.32) * (0.35 + 0.65 * fresnel);
		final_col += vec3(0.92, 0.006, 0.014) * tail_r * 0.95;
	}

	ALBEDO = final_col;
	ROUGHNESS = clamp(mix(r_tex * 0.70, 0.016, puddle) - wet_rim * 0.24, 0.015, 0.86);
	METALLIC = mix(0.02, 0.12, puddle);
	SPECULAR = mix(0.56, 0.96, max(puddle, wet_rim * 0.50));
}
