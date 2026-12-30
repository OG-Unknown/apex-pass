shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rain_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rain_mask : filter_linear_mipmap, repeat_enable;

uniform vec3 base_emerald : source_color = vec3(0.016, 0.225, 0.168);
uniform vec3 deep_obsidian : source_color = vec3(0.006, 0.056, 0.060);
uniform vec3 highlight_jade : source_color = vec3(0.062, 0.48, 0.35);
uniform vec3 warm_flake_tint : source_color = vec3(0.42, 0.64, 0.40);
uniform float flake_scale = 420.0;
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
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.7);
	float mid_band = pow(ndv, 1.18);

	// Tri-planar wet raindrop beads strictly on upward-facing hood/fenders/decklid (keeps vertical doors liquid-smooth!)
	vec3 an = pow(abs(v_local_norm), vec3(4.0));
	an /= max(dot(an, vec3(1.0)), 0.0001);
	vec2 uv_x = v_local_pos.zy * drop_scale;
	vec2 uv_y = v_local_pos.xz * drop_scale;
	vec2 uv_z = v_local_pos.xy * drop_scale;
	vec3 rn = texture(rain_normal, uv_x).rgb * an.x + texture(rain_normal, uv_y).rgb * an.y + texture(rain_normal, uv_z).rgb * an.z;
	float rm = (texture(rain_mask, uv_x).r * an.x + texture(rain_mask, uv_y).r * an.y + texture(rain_mask, uv_z).r * an.z);
	float wet_zone = smoothstep(0.32, 0.80, v_local_norm.y);
	rm *= wet_zone;

	// Deep luxury Verde Ermes tri-coat flip (jade sunlit crown -> rich emerald -> obsidian contour)
	vec3 paint = mix(base_emerald, highlight_jade, mid_band * 0.88);
	paint = mix(paint, deep_obsidian, fresnel * 0.48);

	// Subtle micro metallic flake shimmer (no noisy sparkle!)
	vec3 cell = floor(v_local_pos * flake_scale);
	float fl_hit = smoothstep(0.74, 0.99, hash31(cell));
	paint += warm_flake_tint * fl_hit * 0.12 * (0.35 + 0.65 * mid_band);

	ALBEDO = paint;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), rn, rm * 0.72);
	NORMAL_MAP_DEPTH = 0.24;
	METALLIC = mix(0.84, 0.42, rm * 0.30);
	ROUGHNESS = mix(mix(0.105, 0.06, fl_hit * 0.4), 0.014, rm);
	SPECULAR = 0.98;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = mix(0.016, 0.008, rm);
}
