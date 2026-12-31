shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rain_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rain_mask : filter_linear_mipmap, repeat_enable;

// Q by Aston Martin "Iridescent Emerald" (Deep British Racing Green Metallic Tri-Coat Flop)
uniform vec3 shadow_emerald : source_color = vec3(0.004, 0.032, 0.024);
uniform vec3 base_british_green : source_color = vec3(0.012, 0.145, 0.098);
uniform vec3 highlight_jade : source_color = vec3(0.055, 0.360, 0.215);
uniform vec3 gold_green_flake : source_color = vec3(0.42, 0.86, 0.48);
uniform float flake_scale = 580.0;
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
	float crown = pow(ndv, 1.12);

	// Tri-planar micro raindrop beads on upward surfaces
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
	float up_mask = smoothstep(0.18, 0.72, v_local_norm.y);
	float bead = rm * up_mask;

	// High-density emerald metallic pearl micro-flake
	vec3 fp = floor(v_local_pos * flake_scale);
	float fl = hash31(fp);
	float spark = pow(smoothstep(0.62, 1.0, fl), 1.6) * (0.28 + 0.72 * fresnel);

	// Iconic British Racing Green tri-coat travel: deep emerald shadow -> rich racing green -> jade-gold crest
	vec3 col = mix(shadow_emerald, base_british_green, smoothstep(0.0, 0.58, crown));
	col = mix(col, highlight_jade, smoothstep(0.32, 0.96, fresnel * 0.75 + crown * 0.35));
	col += gold_green_flake * spark * 0.22;

	ALBEDO = col;
	METALLIC = 0.72 + spark * 0.14;
	ROUGHNESS = mix(0.135, 0.04, bead);
	SPECULAR = 0.96;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = mix(0.012, 0.005, bead);
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), rn, bead * 0.72);
	NORMAL_MAP_DEPTH = 0.95;
}
