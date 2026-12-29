shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Gulf-Futuristic Architectural Building Shader (Shadows of Novara v0.17.0):
// - Per-building seeded variation (facade tone, floor height, glass tint) so adjacent towers differ
// - Deep recessed window frames, horizontal spandrel bands, stone ground arcade & roof parapet AO
// - Cohesive warm limestone / champagne concrete / sapphire curtain-glass identity (zero neon spam)
// - Branchless 4x4 Bayer dither fade-in for Mali/Adreno Vulkan & GLES3 safety

uniform vec4 base_color : source_color = vec4(0.84, 0.79, 0.70, 1.0);
uniform vec4 window_color : source_color = vec4(0.08, 0.19, 0.30, 1.0);
uniform vec4 window_emit_color : source_color = vec4(1.0, 0.84, 0.58, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.78;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.08;
uniform float glass_ratio : hint_range(0.0, 1.0) = 0.45;
uniform float night_emission : hint_range(0.0, 3.0) = 0.15;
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
varying vec3 v_local_pos;
varying float v_bldg_seed;

float bayer4(vec2 p) {
	vec2 fp = floor(mod(p, 4.0));
	float b0 = mod(fp.x, 2.0) * 8.0 + mod(fp.y, 2.0) * 4.0;
	float b1 = mod(floor(fp.x * 0.5), 2.0) * 2.0 + mod(floor(fp.y * 0.5), 2.0);
	return (b0 + b1) / 16.0;
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_local_pos = VERTEX;
	vec3 origin_w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_bldg_seed = hash21(floor(origin_w.xz * 0.25));
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float dist_factor = 1.0 - smoothstep(dist_fade_start, dist_fade_end, cam_dist);
	float vis = clamp(fade_alpha * dist_factor, 0.0, 1.0);
	if (vis < 0.995 && vis <= bayer4(FRAGCOORD.xy) + 0.01) {
		discard;
	}

	float near_detail = 1.0 - smoothstep(55.0, 170.0, cam_dist);
	bool is_roof = abs(v_world_normal.y) > 0.65;
	vec2 tri_uv = is_roof ? (v_world_pos.xz / tex_tile_m)
		: ((abs(v_world_normal.x) > 0.5 ? v_world_pos.zy : v_world_pos.xy) / tex_tile_m);

	vec3 wall_tex = mix(vec3(1.0), texture(wall_albedo_tex, tri_uv).rgb, use_pbr_textures * 0.68);
	float rough_tex = texture(wall_rough_tex, tri_uv).r;
	vec3 norm_tex = texture(wall_normal_tex, tri_uv).rgb;

	// Subtle per-building Gulf facade hue/value variation so neighboring towers never look cloned.
	float tone_var = mix(0.84, 1.12, v_bldg_seed);
	vec3 warm_shift = mix(vec3(0.95, 0.98, 1.03), vec3(1.05, 0.99, 0.91), fract(v_bldg_seed * 3.7));
	vec3 col = base_color.rgb * tone_var * warm_shift * mix(vec3(1.0), wall_tex * 1.18, use_pbr_textures);
	float rough = mix(roughness_val, rough_tex, use_pbr_textures * 0.52);
	float metal = metallic_val;
	vec3 emit = vec3(0.0);
	float norm_depth = 0.55 * near_detail * use_pbr_textures;
	float ao_val = 1.0;

	if (is_roof) {
		float edge_ao = smoothstep(0.50, 0.34, max(abs(v_local_pos.x), abs(v_local_pos.z)));
		col = mix(base_color.rgb * 0.38, base_color.rgb * 0.54 * wall_tex, edge_ao);
		rough = 0.90;
		metal = 0.04;
		ao_val = mix(0.64, 1.0, edge_ao);
	} else {
		float ground_ao = mix(0.60, 1.0, smoothstep(0.0, 3.6, v_world_pos.y));
		float top_ao = mix(0.72, 1.0, smoothstep(0.50, 0.42, v_local_pos.y));
		ao_val = ground_ao * top_ao;

		float h_coord = abs(v_world_normal.x) > 0.5 ? v_world_pos.z : v_world_pos.x;
		float bay_scale = mix(0.28, 0.42, glass_ratio) * mix(0.92, 1.12, fract(v_bldg_seed * 5.3));
		float floor_h = mix(3.35, 4.15, fract(v_bldg_seed * 2.9));
		float u = fract(h_coord * bay_scale);
		float v = fract(v_world_pos.y / floor_h);
		vec2 cell_id = floor(vec2(h_coord * bay_scale, v_world_pos.y / floor_h));
		float cell_hash = hash21(cell_id + vec2(v_bldg_seed * 19.0));

		bool is_ground_floor = v_world_pos.y < 4.2;
		float win_half_w = is_ground_floor ? 0.40 : mix(0.25, 0.43, glass_ratio);
		float win_bot = is_ground_floor ? 0.10 : 0.22;
		float win_top = is_ground_floor ? 0.84 : 0.81;

		bool in_outer_frame = (u > (0.5 - win_half_w - 0.045) && u < (0.5 + win_half_w + 0.045))
			&& (v > (win_bot - 0.045) && v < (win_top + 0.045));
		bool in_glass = (u > (0.5 - win_half_w) && u < (0.5 + win_half_w))
			&& (v > win_bot && v < win_top);
		bool is_mullion = in_glass && (abs(u - 0.5) < 0.024 || abs(v - 0.53) < 0.026);

		if (in_glass && !is_mullion) {
			vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
			float fresnel = pow(clamp(1.0 - max(dot(v_world_normal, view_dir), 0.0), 0.0001, 1.0), 3.0);
			vec3 sky_refl = mix(vec3(0.46, 0.62, 0.78), vec3(0.76, 0.82, 0.88), v_world_normal.y * 0.5 + 0.5);
			vec3 interior = mix(window_color.rgb * 0.68, window_color.rgb * 1.44, cell_hash * 0.60);
			float inset_ao = mix(0.46, 1.0, smoothstep(win_top, win_top - 0.16, v));
			col = mix(interior * inset_ao, sky_refl, clamp(fresnel * 0.74 + 0.16, 0.0, 0.84));
			rough = 0.07;
			metal = 0.52;
			norm_depth = 0.0;
			// Tasteful warm interior lighting (curtain offices + cozy apartments, zero random neon).
			if (is_ground_floor || cell_hash > 0.56) {
				float warmth = is_ground_floor ? 0.90 : (0.38 + 0.62 * cell_hash);
				vec3 lit_hue = mix(vec3(0.86, 0.92, 1.0), window_emit_color.rgb, clamp(0.45 + cell_hash * 0.55, 0.0, 1.0));
				emit = lit_hue * night_emission * warmth;
			}
		} else if (in_outer_frame || is_mullion) {
			bool is_sill = v < win_bot;
			col = is_sill ? (base_color.rgb * tone_var * 0.62) : vec3(0.15, 0.17, 0.21);
			rough = 0.42;
			metal = is_sill ? 0.08 : 0.48;
			norm_depth *= 0.2;
		} else {
			float plinth = is_ground_floor ? 0.74 : 1.0;
			float spandrel = (v < 0.08 || v > 0.93) ? 0.82 : 1.0;
			col = col * plinth * spandrel;
		}
	}

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.07, 0.95);
	METALLIC = metal;
	AO = ao_val;
	EMISSION = emit;
	NORMAL_MAP = norm_tex;
	NORMAL_MAP_DEPTH = norm_depth;
}
