shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// AAA Mobile Urban Road PBR Shader (Shadows of Novara v0.14.0):
// - Real Poly Haven 1K Asphalt Albedo + Normal Map + Roughness Map (CC0)
// - Road-width-aware anti-aliased lane markings, double-yellow medians, dashed lanes,
//   shoulder edge lines, realistic tire-wear wheel ruts & curb gutter darkening
// - Anti-moire distance filtering for calm, flicker-free mobile visuals

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 base_tint : source_color = vec3(0.32, 0.34, 0.37);
uniform float detail_tile_m = 7.5;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.42;
uniform float normal_strength : hint_range(0.0, 1.5) = 0.52;
uniform float macro_strength : hint_range(0.0, 0.25) = 0.08;
uniform float fade_start_m = 22.0;
uniform float fade_end_m = 82.0;
uniform float roughness_base : hint_range(0.4, 1.0) = 0.86;
uniform float markings_enabled : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_world_pos;
varying vec3 v_local_pos;
varying vec4 v_custom;
varying vec2 v_ribbon_uv;
varying vec4 v_vert_col;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float smooth_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_local_pos = VERTEX;
	v_custom = INSTANCE_CUSTOM;
	v_ribbon_uv = UV;
	v_vert_col = COLOR;
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float near_factor = 1.0 - smoothstep(fade_start_m, fade_end_m, cam_dist);

	vec2 w_uv = v_world_pos.xz / max(detail_tile_m, 1.0);
	vec3 tex_col = texture(albedo_tex, w_uv).rgb;
	float tex_rough = texture(rough_tex, w_uv).r;
	float tex_luma = dot(tex_col, vec3(0.299, 0.587, 0.114));

	float micro_mod = mix(1.0, clamp(0.72 + tex_luma * 0.58, 0.78, 1.22), detail_strength * near_factor);
	float macro_n = smooth_noise(v_world_pos.xz * 0.042);
	float patch_n = smooth_noise(v_world_pos.xz * 0.16);
	float macro_mod = 1.0 + (macro_n - 0.5) * 2.0 * macro_strength + (patch_n - 0.5) * 0.04;

	vec3 col = base_tint * micro_mod * macro_mod;
	float rough = clamp(mix(roughness_base, tex_rough, 0.52 * near_factor) - (macro_n - 0.5) * 0.08, 0.62, 0.96);

	// Road markings & tire wear tracks: supports BOTH RoadRibbonBuilder ArrayMesh (COLOR.a > 0.5)
	// and legacy MultiMesh INSTANCE_CUSTOM (x=width_m, y=len_m, z=road_type 0..3).
	bool is_ribbon = v_vert_col.a > 0.5;
	float rw = is_ribbon ? (v_vert_col.r * 32.0) : v_custom.x;
	float rl = is_ribbon ? 256.0 : v_custom.y;
	float rtype = is_ribbon ? (v_vert_col.g * 4.0) : v_custom.z;
	float cap_keep = is_ribbon ? v_vert_col.b : 1.0;
	bool valid_top = is_ribbon ? (rw > 4.0) : (rw > 4.0 && abs(v_local_pos.y) > 0.40);
	if (markings_enabled > 0.5 && valid_top) {
		float x_m = is_ribbon ? ((v_ribbon_uv.x - 0.5) * rw) : (v_local_pos.x * rw);
		float z_m = is_ribbon ? (v_ribbon_uv.y * 8.0) : ((v_local_pos.z + 0.5) * rl);
		float half_w = rw * 0.5;
		float abs_x = abs(x_m);
		float edge_dist = half_w - abs_x;
		float aa = max(fwidth(abs_x) * 1.4, 0.045);

		// Subtle dark gutter strip along curb + realistic wheel-track polish in lanes
		float gutter = 1.0 - smoothstep(0.0, 0.55, edge_dist);
		col *= mix(1.0, 0.80, gutter);
		float _lt = (abs_x - half_w * 0.48) / 1.15;
		float lane_track = exp(-_lt * _lt);
		col *= mix(1.0, 0.90, lane_track * 0.75);
		rough -= lane_track * 0.12;

		// Dashed pattern along road length (3.2m painted, 5.8m gap)
		float dash_phase = fract(z_m / 9.0);
		float dash_mask = smoothstep(0.02, 0.05, dash_phase) * (1.0 - smoothstep(0.36, 0.39, dash_phase));
		// Avoid painting stripes right at segment intersection caps (first/last 4m)
		float cap_mask = is_ribbon ? cap_keep : (smoothstep(1.5, 4.2, z_m) * smoothstep(1.5, 4.2, rl - z_m));
		float paint_wear = mix(0.86, 1.0, smooth_noise(v_world_pos.xz * 0.9));

		vec3 white_paint = vec3(0.84, 0.84, 0.81) * paint_wear;
		vec3 yellow_paint = vec3(0.88, 0.68, 0.20) * paint_wear;
		float paint_mask = 0.0;
		vec3 paint_col = white_paint;

		// Solid outer white shoulder edge lines on all roads >= 8m
		if (rw >= 8.0) {
			float edge_line = 1.0 - smoothstep(0.09, 0.09 + aa, abs(edge_dist - 0.52));
			paint_mask = max(paint_mask, edge_line * 0.85 * cap_mask);
		}
		// Highway / Primary (rtype >= 2 or rw >= 14m): Double yellow center divider + white dashed lanes!
		if (rtype >= 1.5 || rw >= 14.0) {
			float dbl_y = max(
				1.0 - smoothstep(0.08, 0.08 + aa, abs(abs_x - 0.22)),
				0.0
			) * cap_mask;
			if (dbl_y > 0.05) {
				paint_col = yellow_paint;
				paint_mask = max(paint_mask, dbl_y * 0.92);
			}
			// Additional white dashed lane dividers on wide 4-lane roads (>= 15m)
			if (rw >= 15.0) {
				float lane_line = (1.0 - smoothstep(0.075, 0.075 + aa, abs(abs_x - half_w * 0.50))) * dash_mask * cap_mask;
				if (lane_line > paint_mask) {
					paint_col = white_paint;
					paint_mask = lane_line * 0.88;
				}
			}
		} else if (rw >= 7.5) {
			// Secondary / Residential: Dashed white centerline
			float center_dash = (1.0 - smoothstep(0.08, 0.08 + aa, abs_x)) * dash_mask * cap_mask;
			paint_mask = max(paint_mask, center_dash * 0.86);
		}

		// Fade road paint smoothly at extreme distance to prevent aliasing
		float mark_dist_fade = 1.0 - smoothstep(380.0, 540.0, cam_dist);
		paint_mask *= mark_dist_fade;
		col = mix(col, paint_col, paint_mask);
		rough = mix(rough, 0.78, paint_mask);
	}

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.55, 0.96);
	METALLIC = 0.0;
	SPECULAR = 0.28;
	NORMAL_MAP = texture(normal_tex, w_uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength * near_factor;
}
