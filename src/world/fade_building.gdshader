shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Gulf-Futuristic Architectural Building Shader (Shadows of Novara v0.17.1):
// - ZERO discard -> keeps Early-Z / HSR active on Mali-G57 & Adreno GPUs!
// - Supports BOTH MultiMesh BoxMesh (origin seed) and batched concave polygons (COLOR.r seed)
// - Rich architectural bands: stone retail arcade, recessed windows, mullions, spandrels,
//   Fresnel glass tint, and balanced natural warm/cool night lighting (zero bloom blowout)

uniform vec4 base_color : source_color = vec4(0.84, 0.79, 0.70, 1.0);
uniform vec4 window_color : source_color = vec4(0.08, 0.19, 0.30, 1.0);
uniform vec4 window_emit_color : source_color = vec4(1.0, 0.85, 0.62, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.78;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.08;
uniform float glass_ratio : hint_range(0.0, 1.0) = 0.45;
uniform float night_emission : hint_range(0.0, 3.0) = 0.12;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float dist_fade_start = 260.0;
uniform float dist_fade_end = 420.0;
uniform float tex_tile_m = 6.0;
uniform float use_pbr_textures : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D wall_albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_rough_tex : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_bldg_seed;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 origin_w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// Batched polygon meshes pass per-building seed in COLOR.r (> 0.001); MultiMesh uses origin.
	float vseed = (COLOR.a > 0.5 && COLOR.r > 0.001) ? COLOR.r : hash21(floor(origin_w.xz * 0.25));
	v_bldg_seed = vseed;
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float near_detail = 1.0 - smoothstep(55.0, 155.0, cam_dist);
	bool is_roof = abs(v_world_normal.y) > 0.65;
	vec2 tri_uv = is_roof ? (v_world_pos.xz / tex_tile_m)
		: ((abs(v_world_normal.x) > 0.5 ? v_world_pos.zy : v_world_pos.xy) / tex_tile_m);

	// Skip PBR texture taps on distant facades for major Mali-G57 bandwidth savings.
	vec3 wall_tex = vec3(1.0);
	float rough_tex = roughness_val;
	vec3 norm_tex = vec3(0.5, 0.5, 1.0);
	if (use_pbr_textures > 0.5 && near_detail > 0.05) {
		wall_tex = mix(vec3(1.0), texture(wall_albedo_tex, tri_uv).rgb, 0.62 * near_detail);
		rough_tex = texture(wall_rough_tex, tri_uv).r;
		norm_tex = texture(wall_normal_tex, tri_uv).rgb;
	}

	float tone_var = mix(0.84, 1.12, v_bldg_seed);
	vec3 warm_shift = mix(vec3(0.95, 0.98, 1.04), vec3(1.05, 0.99, 0.91), fract(v_bldg_seed * 3.7));
	vec3 col = base_color.rgb * tone_var * warm_shift * mix(vec3(1.0), wall_tex * 1.14, near_detail * use_pbr_textures);
	float rough = mix(roughness_val, rough_tex, use_pbr_textures * 0.45 * near_detail);
	float metal = metallic_val;
	vec3 emit = vec3(0.0);
	float norm_depth = 0.48 * near_detail * use_pbr_textures;
	float ao_val = 1.0;

	if (is_roof) {
		col = base_color.rgb * 0.48 * wall_tex;
		rough = 0.90;
		metal = 0.05;
		ao_val = 0.85;
	} else {
		float ground_ao = mix(0.68, 1.0, smoothstep(0.0, 3.8, v_world_pos.y));
		ao_val = ground_ao;

		float h_coord = abs(v_world_normal.x) > 0.5 ? v_world_pos.z : v_world_pos.x;
		float bay_scale = mix(0.28, 0.44, glass_ratio) * mix(0.90, 1.15, fract(v_bldg_seed * 5.3));
		float floor_h = mix(3.35, 4.15, fract(v_bldg_seed * 2.9));
		float u = fract(h_coord * bay_scale);
		float v = fract(v_world_pos.y / floor_h);
		vec2 cell_id = floor(vec2(h_coord * bay_scale, v_world_pos.y / floor_h));
		float cell_hash = hash21(cell_id + vec2(v_bldg_seed * 19.0));

		bool is_ground_floor = v_world_pos.y < 4.5;
		float win_half_w = is_ground_floor ? 0.39 : mix(0.25, 0.43, glass_ratio);
		float win_bot = is_ground_floor ? 0.12 : 0.22;
		float win_top = is_ground_floor ? 0.84 : 0.80;

		bool in_outer_frame = (u > (0.5 - win_half_w - 0.042) && u < (0.5 + win_half_w + 0.042))
			&& (v > (win_bot - 0.042) && v < (win_top + 0.042));
		bool in_glass = (u > (0.5 - win_half_w) && u < (0.5 + win_half_w))
			&& (v > win_bot && v < win_top);
		bool is_mullion = in_glass && (abs(u - 0.5) < 0.022 || abs(v - 0.52) < 0.024);

		if (in_glass && !is_mullion) {
			vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
			float fresnel = pow(clamp(1.0 - max(dot(v_world_normal, view_dir), 0.0), 0.0001, 1.0), 3.0);
			vec3 sky_refl = mix(vec3(0.42, 0.58, 0.76), vec3(0.76, 0.82, 0.90), v_world_normal.y * 0.5 + 0.5);
			vec3 interior = mix(window_color.rgb * 0.68, window_color.rgb * 1.48, cell_hash * 0.58);
			float inset_ao = mix(0.52, 1.0, smoothstep(win_top, win_top - 0.16, v));
			col = mix(interior * inset_ao, sky_refl, clamp(fresnel * 0.68 + 0.16, 0.0, 0.80));
			rough = 0.08;
			metal = 0.48;
			norm_depth = 0.0;
			// Natural mixed night lighting: ~40% warm apartments / soft cool offices, calm ground lobbies
			if (is_ground_floor || cell_hash > 0.60) {
				float warmth = is_ground_floor ? 0.68 : (0.34 + 0.46 * fract(cell_hash * 7.3));
				vec3 cool_office = vec3(0.84, 0.91, 1.0);
				vec3 lit_hue = mix(cool_office, window_emit_color.rgb, step(0.42, fract(v_bldg_seed * 4.1 + cell_hash * 0.35)));
				emit = lit_hue * night_emission * warmth;
			}
		} else if (in_outer_frame || is_mullion) {
			bool is_sill = v < win_bot;
			col = is_sill ? (base_color.rgb * tone_var * 0.65) : vec3(0.18, 0.20, 0.24);
			rough = 0.44;
			metal = is_sill ? 0.08 : 0.44;
			norm_depth *= 0.2;
		} else {
			float plinth = is_ground_floor ? 0.78 : 1.0;
			float spandrel = (v < 0.08 || v > 0.93) ? 0.84 : 1.0;
			col = col * plinth * spandrel;
		}
	}

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.08, 0.95);
	METALLIC = metal;
	AO = ao_val;
	EMISSION = emit;
	NORMAL_MAP = norm_tex;
	NORMAL_MAP_DEPTH = norm_depth;
}
