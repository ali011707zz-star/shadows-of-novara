shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Mobile Urban Road PBR Shader (Shadows of Novara v0.17.1):
// - Poly Haven 1K Asphalt Albedo + Normal + Roughness (CC0), gated by near_factor for Mali-G57 FPS
// - Optional gutter_strength (0.0 on intersection aprons & hub cap -> ZERO dark square seams!)
// - Road-width-aware anti-aliased lane markings, double-yellow medians & shoulder edge lines
// - Zero discard/late-Z overhead; clean distance fade to eliminate shimmer & moire

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 base_tint : source_color = vec3(0.21, 0.22, 0.25);
uniform float detail_tile_m = 6.5;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.45;
uniform float normal_strength : hint_range(0.0, 1.5) = 0.55;
uniform float macro_strength : hint_range(0.0, 0.25) = 0.08;
uniform float fade_start_m = 28.0;
uniform float fade_end_m = 110.0;
uniform float roughness_base : hint_range(0.4, 1.0) = 0.80;
uniform float markings_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float gutter_strength : hint_range(0.0, 1.0) = 1.0;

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
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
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
	float micro_mod = 1.0;
	float rough = roughness_base;
	vec3 norm_map = vec3(0.5, 0.5, 1.0);
	if (near_factor > 0.04) {
		vec3 tex_col = texture(albedo_tex, w_uv).rgb;
		float tex_rough = texture(rough_tex, w_uv).r;
		float tex_luma = dot(tex_col, vec3(0.299, 0.587, 0.114));
		micro_mod = mix(1.0, clamp(0.76 + tex_luma * 0.52, 0.80, 1.20), detail_strength * near_factor);
		rough = mix(roughness_base, tex_rough, 0.45 * near_factor);
		norm_map = texture(normal_tex, w_uv).rgb;
	}

	float macro_n = smooth_noise(v_world_pos.xz * 0.045);
	float macro_mod = 1.0 + (macro_n - 0.5) * 2.0 * macro_strength;
	vec3 col = base_tint * micro_mod * macro_mod;

	bool is_ribbon = v_vert_col.a > 0.5;
	float rw = is_ribbon ? (v_vert_col.r * 32.0) : v_custom.x;
	float rl = is_ribbon ? 256.0 : v_custom.y;
	float rtype = is_ribbon ? (v_vert_col.g * 4.0) : v_custom.z;
	float cap_keep = is_ribbon ? v_vert_col.b : 1.0;
	bool valid_top = is_ribbon ? (rw > 4.0) : (rw > 4.0 && abs(v_local_pos.y) > 0.40);

	if (valid_top) {
		float x_m = is_ribbon ? ((v_ribbon_uv.x - 0.5) * rw) : (v_local_pos.x * rw);
		float z_m = is_ribbon ? (v_ribbon_uv.y * 8.0) : ((v_local_pos.z + 0.5) * rl);
		float half_w = rw * 0.5;
		float abs_x = abs(x_m);
		float edge_dist = half_w - abs_x;

		// Subtle curb gutter darkening ONLY on straight/curved street bodies (never on junction aprons!)
		if (gutter_strength > 0.01 && cap_keep > 0.1) {
			float gutter = (1.0 - smoothstep(0.0, 0.65, edge_dist)) * gutter_strength;
			col *= mix(1.0, 0.72, gutter);
			float lt = (abs_x - half_w * 0.48) / 1.15;
			float lane_track = exp(-lt * lt) * gutter_strength;
			col *= mix(1.0, 0.88, lane_track * 0.75);
			rough -= lane_track * 0.22;
		}

		if (markings_enabled > 0.5 && cap_keep > 0.05) {
			float aa = max(fwidth(abs_x) * 1.35, 0.04);
			float dash_phase = fract(z_m / 9.0);
			float dash_mask = smoothstep(0.02, 0.05, dash_phase) * (1.0 - smoothstep(0.36, 0.39, dash_phase));
			float cap_mask = is_ribbon ? cap_keep : (smoothstep(1.5, 4.2, z_m) * smoothstep(1.5, 4.2, rl - z_m));
			float mark_dist_fade = 1.0 - smoothstep(260.0, 420.0, cam_dist);

			vec3 white_paint = vec3(0.87, 0.86, 0.82);
			vec3 yellow_paint = vec3(0.90, 0.68, 0.18);
			float paint_mask = 0.0;
			vec3 paint_col = white_paint;

			// Solid white shoulder edge lines (strictly inside curb edge)
			if (rw >= 7.5) {
				float edge_line = 1.0 - smoothstep(0.085, 0.085 + aa, abs(edge_dist - 0.52));
				paint_mask = max(paint_mask, edge_line * 0.82 * cap_mask);
			}
			// Primary / Highway: Double yellow median + dashed white lanes
			if (rtype >= 1.5 || rw >= 14.0) {
				float dbl_y = (1.0 - smoothstep(0.075, 0.075 + aa, abs(abs_x - 0.21))) * cap_mask;
				if (dbl_y > 0.04) {
					paint_col = yellow_paint;
					paint_mask = max(paint_mask, dbl_y * 0.90);
				}
				if (rw >= 14.5) {
					float lane_line = (1.0 - smoothstep(0.07, 0.07 + aa, abs(abs_x - half_w * 0.50))) * dash_mask * cap_mask;
					if (lane_line > paint_mask) {
						paint_col = white_paint;
						paint_mask = lane_line * 0.86;
					}
				}
			} else if (rw >= 7.0) {
				// Secondary / Local: crisp dashed white centerline
				float center_dash = (1.0 - smoothstep(0.075, 0.075 + aa, abs_x)) * dash_mask * cap_mask;
				paint_mask = max(paint_mask, center_dash * 0.84);
			}
			paint_mask *= mark_dist_fade;
			col = mix(col, paint_col, paint_mask);
			rough = mix(rough, 0.72, paint_mask);
		}
	}

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.52, 0.92);
	METALLIC = 0.0;
	SPECULAR = 0.28;
	NORMAL_MAP = norm_map;
	NORMAL_MAP_DEPTH = normal_strength * near_factor;
}
