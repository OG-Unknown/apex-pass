shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_ao : filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 sun_color : source_color = vec3(1.0, 0.76, 0.48);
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
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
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
	// Crisp high-frequency real scanned asphalt_04 aggregate!
	vec2 road_uv = vec2(UV.x * 3.8, UV.y * 2.4);
	vec3 alb = texture(asphalt_albedo, road_uv).rgb;
	vec3 n_tex = texture(asphalt_normal, road_uv).rgb;
	float r_tex = texture(asphalt_rough, road_uv).r;
	float ao_tex = texture(asphalt_ao, road_uv).r;

	float macro = fbm(v_world_pos.xz * 0.14);
	float p_detail = fbm(v_world_pos.xz * 0.42);
	float wear = fbm(v_world_pos.xz * 2.2);

	// Rich post-rain obsidian-charcoal asphalt (calibrated for asphalt_04 mean=0.51!)
	alb *= ao_tex * mix(0.14, 0.24, macro);

	// Subtle worn tire track darkening
	float r1 = exp(-pow((UV.x - 0.24) / 0.072, 2.0));
	float r2 = exp(-pow((UV.x - 0.37) / 0.068, 2.0));
	float r3 = exp(-pow((UV.x - 0.63) / 0.072, 2.0));
	float r4 = exp(-pow((UV.x - 0.77) / 0.082, 2.0));
	float ruts = clamp(r1 + r2 + r3 + r4, 0.0, 1.0);
	alb *= mix(1.0, 0.62, ruts * 0.62);

	// Weathered double amber-yellow centerline & chipped off-white edge lines
	float yl = smoothstep(0.011, 0.0075, abs(UV.x - 0.482));
	float yr = smoothstep(0.011, 0.0075, abs(UV.x - 0.518));
	float ymask = max(yl, yr) * smoothstep(0.24, 0.60, wear + 0.16);
	vec3 ycol = vec3(0.58, 0.35, 0.045);

	float wl = smoothstep(0.012, 0.0082, abs(UV.x - 0.052));
	float wr = smoothstep(0.012, 0.0082, abs(UV.x - 0.948));
	float wmask = max(wl, wr) * smoothstep(0.26, 0.64, wear + 0.18);
	vec3 wcol = vec3(0.48, 0.49, 0.46);

	alb = mix(alb, ycol, ymask * 0.86);
	alb = mix(alb, wcol, wmask * 0.82);

	// Damp gravel & pine needle shoulder bleed
	float edge_d = clamp(smoothstep(0.055, 0.0, UV.x) + smoothstep(0.945, 1.0, UV.x), 0.0, 1.0);
	alb = mix(alb, vec3(0.038, 0.034, 0.028), edge_d * 0.85);

	// SCATTERED NARROW ORGANIC PUDDLES (~22% coverage!) — leaves 78% crisp wet stone aggregate!
	float gut_bias = exp(-pow((UV.x - 0.86) / 0.11, 2.0)) * 0.28 + exp(-pow((UV.x - 0.16) / 0.10, 2.0)) * 0.16;
	float puddle_raw = macro * 0.55 + p_detail * 0.45 + gut_bias + ruts * 0.18;
	float puddle = smoothstep(0.68, 0.76, puddle_raw);
	float damp = smoothstep(0.40, 0.68, puddle_raw);

	alb *= mix(0.88, 0.26, max(damp * 0.35, puddle));

	vec3 n_map = n_tex * 2.0 - 1.0;
	n_map.xy *= mix(1.35, 0.012, puddle);
	NORMAL_MAP = n_map * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(1.45, 0.02, puddle);

	// Authentic Forward+ SSR handles real trees/cliff/car in puddles automatically;
	// this sky reflection enriches grazing angles cleanly where SSR falls off!
	vec3 V_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 N_ref = normalize(v_world_norm + (v_world_tan * n_map.x + v_world_bin * n_map.y) * mix(0.28, 0.004, puddle));
	vec3 R_world = reflect(-V_world, N_ref);
	R_world.y = max(R_world.y, 0.016);
	vec2 eq_uv = dir_to_equirect(R_world);
	eq_uv.x = fract(eq_uv.x + 0.22);
	vec3 sky_refl = texture(sky_panorama, eq_uv).rgb * mix(1.0, 0.36, smoothstep(0.58, 0.06, UV.x));

	float ndv = clamp(dot(N_ref, V_world), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - ndv, 4.2);
	float sky_mix = clamp(fresnel * mix(0.05, 0.62, puddle), 0.0, 0.62);
	vec3 final_col = mix(alb, sky_refl * 0.52, sky_mix);

	// Tight Grounded Car Contact AO Shadow + Sleek Ferrari Twin Crimson Taillight Reflection!
	vec3 rel = v_world_pos - car_pos;
	float along = dot(rel, car_forward);
	float across = dot(rel, car_right);
	float sh_x = smoothstep(1.16, 0.76, abs(across));
	float sh_z = smoothstep(2.40, 1.82, abs(along));
	final_col *= (1.0 - sh_x * sh_z * 0.92);
	float wl_ao = exp(-(pow((abs(across) - 0.86) / 0.22, 2.0) + pow((abs(along) - 1.34) / 0.34, 2.0)));
	final_col *= (1.0 - wl_ao * 0.78);

	if (along < -1.85) {
		float bd = max(0.0, -along - 2.15);
		float s_len = exp(-bd * 0.56);
		float l_b = exp(-pow((across + 0.68) / (0.14 + bd * 0.075), 2.0));
		float r_b = exp(-pow((across - 0.68) / (0.14 + bd * 0.075), 2.0));
		float tail_r = (l_b + r_b) * s_len * (0.20 + puddle * 0.98) * (0.35 + 0.65 * fresnel);
		final_col += vec3(1.0, 0.035, 0.012) * tail_r * 1.15;
	}

	ALBEDO = final_col;
	// Forward+ SSR picks up ROUGHNESS < 0.12 puddles as REAL mirror reflections of trees, cliffs & car!
	ROUGHNESS = clamp(mix(r_tex * 0.78, 0.022, puddle), 0.02, 0.82);
	METALLIC = mix(0.02, 0.10, puddle);
	SPECULAR = mix(0.52, 0.95, puddle);
}
