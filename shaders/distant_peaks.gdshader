shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 rock_dark : source_color = vec3(0.11, 0.13, 0.16);
uniform vec3 forest_dark : source_color = vec3(0.06, 0.10, 0.08);
uniform vec3 snow_color : source_color = vec3(0.88, 0.90, 0.94);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.80, 0.58);
uniform vec3 haze_color : source_color = vec3(0.46, 0.52, 0.58);
uniform vec3 sun_dir = vec3(0.42, 0.19, -0.89);
uniform float snow_line = 92.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_norm);
	float h = v_world_pos.y;
	float slope = clamp(n.y, 0.0, 1.0);
	float dist = length(v_world_pos - CAMERA_POSITION_WORLD);

	float n_var = sin(v_world_pos.x * 0.045) * cos(v_world_pos.z * 0.038) * 14.0
	            + sin(v_world_pos.x * 0.11 + v_world_pos.z * 0.08) * 6.0;

	// Dense dark pine slopes below treeline -> bare granite -> snow-dusted peaks
	float rock_mask = smoothstep(55.0, 88.0, h + n_var) + smoothstep(0.72, 0.52, slope);
	vec3 col = mix(forest_dark, rock_dark, clamp(rock_mask, 0.0, 1.0));

	float snow_mask = smoothstep(snow_line - 14.0, snow_line + 18.0, h + n_var) * smoothstep(0.42, 0.72, slope);
	float ndl = max(dot(n, normalize(sun_dir)), 0.0);
	vec3 lit_snow = snow_color * mix(vec3(0.58, 0.66, 0.80), sun_tint * 1.15, pow(ndl, 0.85));
	col = mix(col, lit_snow, clamp(snow_mask, 0.0, 1.0));

	// Golden atmospheric haze + valley mist wrapping base of peaks
	float dist_haze = smoothstep(140.0, 720.0, dist);
	float valley_mist = smoothstep(78.0, -5.0, h) * 0.72;
	float sun_align = pow(max(dot(normalize(v_world_pos - CAMERA_POSITION_WORLD), normalize(sun_dir)), 0.0), 4.0);
	vec3 atm = mix(haze_color, vec3(0.95, 0.74, 0.48), sun_align * 0.65);

	ALBEDO = mix(col, atm, clamp(max(dist_haze * 0.72, valley_mist), 0.0, 0.90));
	ROUGHNESS = 0.92;
	EMISSION = atm * sun_align * 0.22 * dist_haze;
}
