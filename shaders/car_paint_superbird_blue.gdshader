shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rain_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rain_mask : filter_linear_mipmap, repeat_enable;

// Iconic 1970 Plymouth Superbird Petty Blue (Corporate Blue) high-gloss clearcoat enamel
uniform vec3 shadow_blue : source_color = vec3(0.022, 0.245, 0.545);
uniform vec3 base_blue : source_color = vec3(0.050, 0.515, 0.845);
uniform vec3 crown_sky : source_color = vec3(0.155, 0.680, 0.955);
uniform vec3 lacquer_sheen : source_color = vec3(0.72, 0.90, 1.00);
uniform float flake_scale = 620.0;
uniform float drop_scale = 2.2;

varying vec3 v_local_pos;
varying vec3 v_local_norm;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_local_pos = VERTEX;
	v_local_norm = normalize(NORMAL);
}

void fragment() {
	vec3 N = normalize(NORMAL);
	vec3 V = normalize(VIEW);
	float ndv = clamp(dot(N, V), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.3);
	float crown = pow(ndv, 1.15);

	// Tri-planar wet raindrop beads on upward-facing nose cone, hood, fenders, trunk & towering wing
	vec3 an = pow(abs(v_local_norm), vec3(4.0));
	an /= max(dot(an, vec3(1.0)), 0.0001);
	vec2 uv_x = v_local_pos.zy * drop_scale;
	vec2 uv_y = v_local_pos.xz * drop_scale;
	vec2 uv_z = v_local_pos.xy * drop_scale;
	vec3 rn = texture(rain_normal, uv_x).rgb * an.x
			+ texture(rain_normal, uv_y).rgb * an.y
			+ texture(rain_normal, uv_z).rgb * an.z;
	float rm = texture(rain_mask, uv_x).r * an.x
			 + texture(rain_mask, uv_y).r * an.y
			 + texture(rain_mask, uv_z).r * an.z;
	float wet_zone = smoothstep(0.28, 0.78, v_local_norm.y);
	rm *= wet_zone;

	// Deep concave/convex enamel flop: vibrant Petty Blue body, cerulean crown, cobalt shadow contours
	vec3 paint = mix(base_blue, crown_sky, crown * 0.42);
	paint = mix(paint, shadow_blue, fresnel * 0.52);

	// Subtle grounding AO near rocker sills & lower chin valance
	float lower_ao = mix(0.76, 1.0, smoothstep(0.18, 0.50, v_local_pos.y));
	paint *= lower_ao;

	// Ultra-subtle lacquer polish micro-sparkle (keeps classic 1970 enamel glossy, not coarse metallic)
	vec3 cell = floor(v_local_pos * flake_scale);
	float fl_hit = smoothstep(0.84, 0.995, hash31(cell));
	paint += lacquer_sheen * fl_hit * 0.045 * (0.25 + 0.75 * crown);

	ALBEDO = paint;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), rn, rm * 0.78);
	NORMAL_MAP_DEPTH = 0.25;
	METALLIC = mix(0.14, 0.06, rm * 0.35);
	ROUGHNESS = mix(mix(0.075, 0.048, fl_hit * 0.3), 0.010, rm);
	SPECULAR = 0.96;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = mix(0.010, 0.004, rm);
}
