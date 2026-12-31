shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rain_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rain_mask : filter_linear_mipmap, repeat_enable;

// Iconic 2024/2025 BMW M4 Competition (G82) Toronto Red Metallic tri-coat flop
uniform vec3 shadow_crimson : source_color = vec3(0.185, 0.010, 0.018);
uniform vec3 base_red : source_color = vec3(0.680, 0.032, 0.028);
uniform vec3 highlight_vermilion : source_color = vec3(0.960, 0.165, 0.048);
uniform vec3 warm_gold_flake : source_color = vec3(1.00, 0.56, 0.24);
uniform float flake_scale = 540.0;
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
	float fresnel = pow(1.0 - ndv, 2.4);
	float crown = pow(ndv, 1.15);

	// Tri-planar wet raindrop beads on upward-facing hood, fenders & trunk lid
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
	float wet_zone = smoothstep(0.30, 0.78, v_local_norm.y);
	rm *= wet_zone;

	// Liquid Toronto Red Metallic tri-coat flop (vermilion crown -> vivid crimson -> deep burgundy shadow)
	vec3 paint = mix(base_red, highlight_vermilion, crown * 0.56);
	paint = mix(paint, shadow_crimson, fresnel * 0.54);

	// Grounding lower AO
	paint *= mix(0.78, 1.0, smoothstep(0.16, 0.48, v_local_pos.y));

	// Fine metallic gold-orange glass-flake shimmer
	vec3 cell = floor(v_local_pos * flake_scale);
	float fl_hit = smoothstep(0.76, 0.992, hash31(cell));
	paint += warm_gold_flake * fl_hit * 0.14 * (0.28 + 0.72 * crown);

	ALBEDO = paint;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), rn, rm * 0.76);
	NORMAL_MAP_DEPTH = 0.24;
	METALLIC = mix(0.82, 0.42, rm * 0.28);
	ROUGHNESS = mix(mix(0.092, 0.052, fl_hit * 0.35), 0.012, rm);
	SPECULAR = 0.98;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = mix(0.010, 0.005, rm);
}
