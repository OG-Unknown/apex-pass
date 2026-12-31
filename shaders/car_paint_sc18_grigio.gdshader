shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rain_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rain_mask : filter_linear_mipmap, repeat_enable;

// Grigio Daytona Satin-Metallic Titanium Clearcoat (preserves Squadra Corse #63 Rosso Alala livery!)
uniform float flake_scale = 720.0;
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
	float fresnel = pow(1.0 - ndv, 2.5);

	vec3 tex_col = texture(albedo_tex, UV).rgb;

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

	// Fine Grigio Daytona metallic micro-flake
	vec3 fp = floor(v_local_pos * flake_scale);
	float fl = hash31(fp);
	float spark = pow(smoothstep(0.68, 1.0, fl), 1.8) * (0.25 + 0.75 * fresnel);

	vec3 col = tex_col * (0.94 + 0.18 * fresnel) + vec3(0.42, 0.45, 0.50) * spark * 0.11;

	ALBEDO = col;
	METALLIC = 0.40 + spark * 0.12;
	ROUGHNESS = mix(0.22, 0.04, bead);
	SPECULAR = 0.90;
	CLEARCOAT = 0.80;
	CLEARCOAT_ROUGHNESS = mix(0.045, 0.006, bead);
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), rn, bead * 0.68);
	NORMAL_MAP_DEPTH = 0.95;
}
