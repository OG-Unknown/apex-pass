shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rain_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rain_mask : filter_linear_mipmap, repeat_enable;

// BADASS Porsche Racing Yellow (liquid-glass enamel pearl calibrated for AgX:
// warm marigold shadows + electric pure Racing Yellow body + blazing golden crown — ZERO brown/copper!)
uniform vec3 shadow_amber : source_color = vec3(0.56, 0.28, 0.000);
uniform vec3 base_yellow : source_color = vec3(0.86, 0.56, 0.000);
uniform vec3 crown_gold : source_color = vec3(0.95, 0.72, 0.015);
uniform vec3 pearl_flake : source_color = vec3(1.00, 0.90, 0.35);
uniform float flake_scale = 560.0;
uniform float drop_scale = 2.4;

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
	float fresnel = pow(1.0 - ndv, 2.35);
	float crown = pow(ndv, 1.15);

	// Tri-planar wet raindrop beads strictly on upward-facing hood/roof/fenders/rear decklid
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

	// Deep liquid enamel flop: warm marigold contour -> electric Racing Yellow -> sunlit pearl crown
	vec3 paint = mix(base_yellow, crown_gold, crown * 0.46);
	paint = mix(paint, shadow_amber, fresnel * 0.48);

	// Subtle grounding AO near rocker panels & lower bumper edges (gives heavy sculpted stance!)
	float lower_ao = mix(0.80, 1.0, smoothstep(0.14, 0.46, v_local_pos.y));
	paint *= lower_ao;

	// Ultra-fine luxury tri-coat pearl micro-flake (smooth wet enamel, zero coarse glitter!)
	vec3 cell = floor(v_local_pos * flake_scale);
	float fl_hit = smoothstep(0.78, 0.99, hash31(cell));
	paint += pearl_flake * fl_hit * 0.08 * (0.30 + 0.70 * crown);

	ALBEDO = paint;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), rn, rm * 0.82);
	NORMAL_MAP_DEPTH = 0.28;
	// Balanced metallic keeps shadows electric Racing Yellow while CLEARCOAT delivers razor mirror reflections!
	METALLIC = mix(0.18, 0.08, rm * 0.35);
	ROUGHNESS = mix(mix(0.072, 0.045, fl_hit * 0.35), 0.010, rm);
	SPECULAR = 0.98;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = mix(0.010, 0.004, rm);
}
