shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D arm_tex : filter_linear_mipmap;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 translucency_col : source_color = vec3(0.24, 0.46, 0.08);
uniform vec3 tint_mod : source_color = vec3(0.95, 1.02, 0.88);
uniform float normal_depth = 0.42;
uniform float wind_strength = 0.042;
uniform float alpha_cutoff = 0.36;
uniform float is_ground_plant = 0.0;
uniform float has_normal = 1.0;
uniform float has_arm = 0.0;
uniform float roughness_base = 0.72;
uniform float spec_base = 0.06;
uniform float alpha_from_luma = 0.0;
uniform float desaturate_flowers = 0.0;
uniform float fast_mode = 0.0;

varying float v_ao;
varying float v_var;
varying float v_var2;
varying vec3 v_world_pos;
varying vec3 v_world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_ao = clamp(COLOR.r, 0.28, 1.0);
	v_var = hash21(MODEL_MATRIX[3].xz * 0.73);
	v_var2 = hash21(MODEL_MATRIX[3].xz * 1.91 + vec2(4.7, 9.2));
	float h_fac = is_ground_plant > 0.5 ? clamp(VERTEX.y * 1.5, 0.0, 1.0) : clamp(VERTEX.y * 0.065, 0.0, 1.0);
	float sway = sin(TIME * 1.25 + MODEL_MATRIX[3].x * 0.39 + MODEL_MATRIX[3].z * 0.31 + VERTEX.y * 0.45);
	VERTEX.x += sway * wind_strength * h_fac;
	VERTEX.z += cos(TIME * 0.94 + MODEL_MATRIX[3].z * 0.43) * wind_strength * 0.45 * h_fac;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	float a = tex.a;
	if (alpha_from_luma > 0.5) {
		float mxc = max(tex.r, max(tex.g, tex.b));
		a = smoothstep(0.03, 0.14, mxc);
	}
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;

	if (fast_mode > 0.5) {
		// Natural muted PNW blue-spruce & olive shading + subtle cool sky bounce so shadow-side pines never crush black!
		vec3 tint_f = mix(vec3(0.76, 0.84, 0.82), vec3(0.96, 0.96, 0.82), v_var * 0.65);
		vec3 alb_f = tex.rgb * tint_mod * tint_f * mix(0.64, 1.12, v_ao);
		ALBEDO = alb_f;
		EMISSION = alb_f * mix(vec3(0.08, 0.13, 0.14), vec3(0.16, 0.22, 0.20), v_ao);
		ROUGHNESS = 0.90;
		SPECULAR = 0.03;
	} else {

	vec3 col = tex.rgb;
	if (desaturate_flowers > 0.5) {
		// Shift bright pink petals toward subtle cool alpine lavender-blue-white!
		float pink = smoothstep(0.18, 0.48, col.r - col.g);
		col = mix(col, vec3(0.58, 0.62, 0.82), pink * 0.78);
	}

	vec3 world_cam = normalize(INV_VIEW_MATRIX[2].xyz);
	float back_sun = pow(max(dot(-world_cam, normalize(sun_dir)), 0.0), 3.6);
	float ndl = max(dot(normalize(v_world_norm), normalize(sun_dir)), 0.0);

	// Rich living Pacific Northwest palette (deep blue-spruce emerald <-> sunlit golden-moss)
	vec3 cool_tint = vec3(0.66, 0.90, 0.72);
	vec3 warm_tint = vec3(1.02, 0.98, 0.62);
	vec3 var_tint = mix(cool_tint, warm_tint, v_var * 0.78);
	float bright_var = mix(0.82, 1.16, v_var2);

	float arm_ao = 1.0;
	float arm_r = roughness_base;
	if (has_arm > 0.5) {
		vec3 arm = texture(arm_tex, UV).rgb;
		arm_ao = clamp(arm.r, 0.40, 1.0);
		arm_r = clamp(max(arm.g * 0.75 + 0.25, roughness_base * 0.88), 0.52, 0.92);
	}

	// Rich volumetric crown AO (living deep emerald shadows, ZERO crushed black mud!)
	float ao_fac = (is_ground_plant > 0.5)
		? mix(0.54, 1.02, clamp(UV.y * 0.50 + arm_ao * 0.50, 0.0, 1.0)) * bright_var
		: mix(0.38, 1.02, v_ao) * mix(0.86, 1.12, v_var2);

	ALBEDO = col * tint_mod * var_tint * ao_fac;
	if (has_normal > 0.5) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}

	// Velvety emerald forest bounce GI (lush readable shadows, zero harsh silver glare!)
	float up_f = clamp(v_world_norm.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 hemi_bounce = mix(vec3(0.068, 0.108, 0.056), vec3(0.125, 0.185, 0.132), up_f) * col * (is_ground_plant > 0.5 ? 0.62 : (v_ao * 0.65 + 0.35));

	// Golden backlit chlorophyll translucency (NO frosted white highlight!)
	vec3 sss = translucency_col * col * (back_sun * 0.40 + ndl * 0.05) * (is_ground_plant > 0.5 ? 0.62 : (0.35 + 0.65 * v_ao));

	// Subtle distant alpine haze (NEVER frosts close/mid trees silvery!)
	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 vdir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	float sun_sc = pow(max(dot(vdir, normalize(sun_dir)), 0.0), 4.0);
	float haze = smoothstep(140.0, 620.0, cam_d) * 0.12 * (0.4 + 0.6 * sun_sc);
	vec3 haze_col = mix(vec3(0.10, 0.16, 0.22), vec3(0.50, 0.38, 0.24), sun_sc);

	EMISSION = hemi_bounce + sss + haze_col * haze * 0.36;
	ROUGHNESS = arm_r;
	// Very low dielectric specular kills bright sky-card silver glare completely!
	SPECULAR = spec_base;
	AO = (is_ground_plant > 0.5) ? mix(0.52, 1.0, arm_ao) : mix(0.36, 1.0, v_ao);
	}
}
