shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_puddle : filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 sun_dir = vec3(0.42, 0.19, -0.89);
uniform vec3 sun_color : source_color = vec3(1.0, 0.72, 0.40);
uniform vec3 car_pos = vec3(0.0, 0.0, 0.0);
uniform vec3 car_forward = vec3(0.0, 0.0, -1.0);
uniform vec3 car_right = vec3(1.0, 0.0, 0.0);
uniform float road_width = 9.4;
uniform float puddle_strength : hint_range(0.0, 1.5) = 1.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec3 v_world_tan;
varying vec3 v_world_bin;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec2 dir_to_equirect(vec3 d) {
	vec3 n = normalize(d);
	float u = atan(n.z, n.x) / (2.0 * PI) + 0.5;
	float v = acos(clamp(n.y, -1.0, 1.0)) / PI;
	return vec2(u, v);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world_tan = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	v_world_bin = normalize(cross(v_world_norm, v_world_tan));
}

void fragment() {
	// UV.x: 0..1 across road width; UV.y: distance meters / 6.5 along road
	vec2 road_uv = vec2(UV.x * 2.1, UV.y * 1.15);
	vec2 macro_uv = v_world_pos.xz * 0.055;

	vec3 alb = texture(asphalt_albedo, road_uv).rgb;
	vec3 n_tex = texture(asphalt_normal, road_uv).rgb;
	float r_tex = texture(asphalt_rough, road_uv).r;
	float p_tex = texture(asphalt_puddle, macro_uv).r;
	float p_detail = texture(asphalt_puddle, v_world_pos.xz * 0.14).r;

	// Weathering noise for worn paint lines
	float wear = vnoise(v_world_pos.xz * 1.8) * 0.6 + vnoise(v_world_pos.xz * 6.5) * 0.4;

	// Double solid yellow centerline (matching ref_scene_hero)
	float dist_c = abs(UV.x - 0.5);
	float yellow_l = smoothstep(0.0115, 0.0085, abs(UV.x - 0.483));
	float yellow_r = smoothstep(0.0115, 0.0085, abs(UV.x - 0.517));
	float yellow_mask = max(yellow_l, yellow_r) * smoothstep(0.18, 0.55, wear + 0.18);
	vec3 yellow_col = vec3(0.68, 0.46, 0.075);

	// White shoulder edge lines
	float white_l = smoothstep(0.013, 0.0095, abs(UV.x - 0.055));
	float white_r = smoothstep(0.013, 0.0095, abs(UV.x - 0.945));
	float white_mask = max(white_l, white_r) * smoothstep(0.22, 0.60, wear + 0.22);
	vec3 white_col = vec3(0.66, 0.67, 0.65);

	alb = mix(alb, yellow_col, yellow_mask * 0.88);
	alb = mix(alb, white_col, white_mask * 0.85);

	// Subtle dark damp tire wear tracks in both lanes
	float rut1 = exp(-pow((UV.x - 0.25) / 0.08, 2.0));
	float rut2 = exp(-pow((UV.x - 0.37) / 0.07, 2.0));
	float rut3 = exp(-pow((UV.x - 0.64) / 0.08, 2.0));
	float rut4 = exp(-pow((UV.x - 0.78) / 0.09, 2.0));
	float ruts = clamp(rut1 + rut2 + rut3 + rut4, 0.0, 1.0);
	alb *= mix(1.0, 0.68, ruts * 0.55);

	// Rich organic puddles concentrated along right lane/shoulder and ruts (ref_scene_hero!)
	float shoulder_bias = smoothstep(0.48, 0.92, UV.x) * 0.34 + smoothstep(0.14, 0.02, UV.x) * 0.18;
	float puddle_raw = p_tex * 0.62 + p_detail * 0.38 + shoulder_bias * 0.52 + ruts * 0.16;
	float puddle = smoothstep(0.56, 0.74, puddle_raw) * puddle_strength;
	puddle = clamp(puddle, 0.0, 1.0);

	// Wet shoulder gravel edge dust bleed
	float edge_dirt = smoothstep(0.055, 0.0, UV.x) + smoothstep(0.945, 1.0, UV.x);
	alb = mix(alb, vec3(0.06, 0.052, 0.044), clamp(edge_dirt, 0.0, 1.0) * 0.65);

	// Post-rain deep obsidian-charcoal asphalt with mirror reflections inside puddles
	alb *= mix(0.26, 0.12, puddle);

	// Finer, silkier damp asphalt normal (less gritty dry-gravel noise!)
	vec3 n_map = n_tex * 2.0 - 1.0;
	n_map.xy *= mix(0.55, 0.02, puddle);
	NORMAL_MAP = n_map * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(0.52, 0.04, puddle);

	// Compute world-space reflected ray for authentic sky/cloud/tree puddle reflection!
	vec3 V_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 N_ref = normalize(v_world_norm + (v_world_tan * n_map.x + v_world_bin * n_map.y) * mix(0.14, 0.006, puddle));
	vec3 R_world = reflect(-V_world, N_ref);
	R_world.y = max(R_world.y, 0.012);
	vec2 eq_uv = dir_to_equirect(R_world);
	eq_uv.x = fract(eq_uv.x + 0.24);
	vec3 sky_refl = texture(sky_panorama, eq_uv).rgb;

	// Darken reflection where overhanging fir trees loom closely on left side
	float tree_occ = smoothstep(0.58, 0.05, UV.x) * 0.48;
	sky_refl *= (1.0 - tree_occ);

	float ndv = clamp(dot(N_ref, V_world), 0.0, 1.0);
	float fresnel = 0.06 + 0.94 * pow(1.0 - ndv, 3.6);
	float wet_sheen = mix(0.42, 0.98, puddle);
	vec3 final_col = mix(alb, sky_refl * 0.88, clamp(fresnel * wet_sheen * 1.12, 0.0, 0.88));

	// Soft golden wet specular sheen along sun ray
	vec3 H = normalize(normalize(sun_dir) + V_world);
	float spec_pow = mix(42.0, 240.0, puddle);
	float sun_spec = pow(max(dot(N_ref, H), 0.0), spec_pow) * mix(0.16, 0.85, puddle);
	final_col += sun_color * sun_spec * (1.0 - tree_occ * 0.72);

	// Grounded Contact AO Shadow & Sleek Twin Crimson Taillight Reflection Streaks
	vec3 rel = v_world_pos - car_pos;
	float along = dot(rel, car_forward);
	float across = dot(rel, car_right);

	float sh_x = smoothstep(1.24, 0.72, abs(across));
	float sh_z = smoothstep(2.55, 1.80, abs(along));
	float car_ao = sh_x * sh_z * 0.90;
	final_col *= (1.0 - car_ao);

	float wl_ao = exp(-(pow((abs(across) - 0.86) / 0.24, 2.0) + pow((abs(along) - 1.36) / 0.42, 2.0)));
	final_col *= (1.0 - wl_ao * 0.60);

	if (along < -1.8) {
		float back_d = max(0.0, -along - 2.15);
		float streak_len = exp(-back_d * 0.56);
		float l_beam = exp(-pow((across + 0.60) / (0.19 + back_d * 0.09), 2.0));
		float r_beam = exp(-pow((across - 0.60) / (0.19 + back_d * 0.09), 2.0));
		float center_glow = exp(-pow(across / (0.68 + back_d * 0.12), 2.0)) * 0.20;
		float tail_refl = (l_beam + r_beam + center_glow) * streak_len * (0.20 + puddle * 0.82) * (0.35 + 0.65 * fresnel);
		final_col += vec3(0.95, 0.05, 0.02) * tail_refl * 0.92;
	}

	ALBEDO = final_col;
	ROUGHNESS = clamp(mix(r_tex * 0.44, 0.036, puddle), 0.03, 0.52);
	METALLIC = mix(0.08, 0.16, puddle);
	SPECULAR = mix(0.68, 0.96, puddle);
}
