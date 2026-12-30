shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_ao : filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 sun_dir = vec3(0.45, 0.22, -0.86);
uniform vec3 sun_color : source_color = vec3(1.0, 0.78, 0.52);
uniform vec3 car_pos = vec3(0.0, 0.0, 0.0);
uniform vec3 car_forward = vec3(0.0, 0.0, -1.0);
uniform vec3 car_right = vec3(1.0, 0.0, 0.0);
uniform float puddle_strength : hint_range(0.0, 1.5) = 1.15;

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
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.07;
		a *= 0.5;
	}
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
	// Real scanned Poly Haven asphalt_track PBR maps
	vec2 road_uv = vec2(UV.x * 2.4, UV.y * 1.45);
	vec3 alb = texture(asphalt_albedo, road_uv).rgb;
	vec3 n_tex = texture(asphalt_normal, road_uv).rgb;
	float r_tex = texture(asphalt_rough, road_uv).r;
	float ao_tex = texture(asphalt_ao, road_uv).r;

	// Macro variation breaks any subtle tiling completely
	float macro = fbm(v_world_pos.xz * 0.075);
	float p_detail = fbm(v_world_pos.xz * 0.28);
	float wear = fbm(v_world_pos.xz * 1.65);

	// Deepen scanned asphalt to rich wet post-rain charcoal-black!
	alb *= ao_tex * mix(0.32, 0.52, macro);

	// Darker worn rubber tire tracks
	float r1 = exp(-pow((UV.x - 0.24) / 0.075, 2.0));
	float r2 = exp(-pow((UV.x - 0.37) / 0.068, 2.0));
	float r3 = exp(-pow((UV.x - 0.63) / 0.075, 2.0));
	float r4 = exp(-pow((UV.x - 0.77) / 0.085, 2.0));
	float ruts = clamp(r1 + r2 + r3 + r4, 0.0, 1.0);
	alb *= mix(1.0, 0.58, ruts * 0.65);

	// Worn weathered road paint markings (double amber-yellow center + chipped white shoulders)
	float yl = smoothstep(0.011, 0.0075, abs(UV.x - 0.483));
	float yr = smoothstep(0.011, 0.0075, abs(UV.x - 0.517));
	float ymask = max(yl, yr) * smoothstep(0.24, 0.62, wear + 0.16);
	vec3 ycol = vec3(0.56, 0.34, 0.045);

	float wl = smoothstep(0.0125, 0.0085, abs(UV.x - 0.052));
	float wr = smoothstep(0.0125, 0.0085, abs(UV.x - 0.948));
	float wmask = max(wl, wr) * smoothstep(0.28, 0.68, wear + 0.16);
	vec3 wcol = vec3(0.46, 0.46, 0.44);

	alb = mix(alb, ycol, ymask * 0.85);
	alb = mix(alb, wcol, wmask * 0.80);

	// Gravel dust bleed right on outer edge margins
	float edge_d = clamp(smoothstep(0.055, 0.0, UV.x) + smoothstep(0.945, 1.0, UV.x), 0.0, 1.0);
	alb = mix(alb, vec3(0.04, 0.036, 0.030), edge_d * 0.78);

	// Organic rainwater puddles concentrated in wheel ruts & right shoulder (just like ref_scene_hero!)
	float shoulder_bias = smoothstep(0.52, 0.92, UV.x) * 0.28 + smoothstep(0.14, 0.02, UV.x) * 0.14;
	float puddle_raw = macro * 0.58 + p_detail * 0.42 + shoulder_bias * 0.55 + ruts * 0.22;
	float puddle = clamp(smoothstep(0.54, 0.68, puddle_raw) * puddle_strength, 0.0, 1.0);
	float damp = clamp(smoothstep(0.30, 0.58, puddle_raw), 0.0, 1.0);

	// Post-rain deep obsidian-charcoal asphalt with crisp visible stone aggregate outside puddles!
	alb *= mix(0.68, 0.22, max(damp * 0.42, puddle));

	vec3 n_map = n_tex * 2.0 - 1.0;
	n_map.xy *= mix(1.08, 0.015, puddle);
	NORMAL_MAP = n_map * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(1.18, 0.03, puddle);

	// Authentic mirror sky/cloud/tree puddle reflection!
	vec3 V_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 N_ref = normalize(v_world_norm + (v_world_tan * n_map.x + v_world_bin * n_map.y) * mix(0.24, 0.004, puddle));
	vec3 R_world = reflect(-V_world, N_ref);
	R_world.y = max(R_world.y, 0.014);
	vec2 eq_uv = dir_to_equirect(R_world);
	eq_uv.x = fract(eq_uv.x + 0.22);
	vec3 sky_refl = texture(sky_panorama, eq_uv).rgb;

	// Darken reflection along left tree-overhang silhouette
	float tree_occ = smoothstep(0.58, 0.05, UV.x) * 0.62;
	sky_refl *= (1.0 - tree_occ);

	float ndv = clamp(dot(N_ref, V_world), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - ndv, 4.0);
	// Outside puddles keep milky reflection VERY low so sharp stone aggregate dominates!
	float wet_mix = mix(0.08, 0.92, puddle) + damp * (1.0 - puddle) * 0.12;
	vec3 final_col = mix(alb, sky_refl * 0.56, clamp(fresnel * wet_mix, 0.0, 0.84));

	// Wet golden sun glints ONLY inside puddles & subtle damp aggregate crest sparkle
	vec3 H = normalize(normalize(sun_dir) + V_world);
	float sun_spec = pow(max(dot(N_ref, H), 0.0), mix(58.0, 290.0, puddle)) * mix(0.10, 0.82, puddle);
	final_col += sun_color * sun_spec * (1.0 - tree_occ * 0.78);

	// Tight Grounded Contact AO Shadow & Sleek Twin Crimson Ferrari Taillight Reflection Streaks
	vec3 rel = v_world_pos - car_pos;
	float along = dot(rel, car_forward);
	float across = dot(rel, car_right);

	float sh_x = smoothstep(1.16, 0.76, abs(across));
	float sh_z = smoothstep(2.42, 1.82, abs(along));
	final_col *= (1.0 - sh_x * sh_z * 0.94);

	float wl_ao = exp(-(pow((abs(across) - 0.86) / 0.22, 2.0) + pow((abs(along) - 1.34) / 0.34, 2.0)));
	final_col *= (1.0 - wl_ao * 0.78);

	// Ferrari 458 iconic twin circular crimson taillight streaks bouncing across wet asphalt & puddles!
	if (along < -1.85) {
		float bd = max(0.0, -along - 2.15);
		float s_len = exp(-bd * 0.52);
		float l_b = exp(-pow((across + 0.68) / (0.15 + bd * 0.08), 2.0));
		float r_b = exp(-pow((across - 0.68) / (0.15 + bd * 0.08), 2.0));
		float tail_r = (l_b + r_b) * s_len * (0.28 + puddle * 0.96) * (0.35 + 0.65 * fresnel);
		final_col += vec3(1.0, 0.04, 0.015) * tail_r * 1.15;
	}

	ALBEDO = final_col;
	ROUGHNESS = clamp(mix(r_tex * 0.72, 0.028, puddle), 0.024, 0.78);
	METALLIC = mix(0.04, 0.14, puddle);
	SPECULAR = mix(0.55, 0.96, puddle);
}
