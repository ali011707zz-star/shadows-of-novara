shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Upgraded AAA Mobile PBR Architectural Building Shader (Shadows of Novara v0.14.0):
// - Real 1K Poly Haven PBR Wall Albedo + Normal Map + Roughness Map
// - Recessed architectural windows with dark frame reveals, mullions & Fresnel sky glass reflections
// - Dressed stone ground-floor storefront plinth, floor slab cornices, baked ground/eave AO
// - Warm varied interior night lighting + smooth Bayer 4x4 streaming dither transition

uniform sampler2D wall_albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_rough_tex : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float use_pbr_textures : hint_range(0.0, 1.0) = 1.0;
uniform float tex_tile_m = 5.5;

uniform vec4 base_color : source_color = vec4(0.76, 0.72, 0.65, 1.0);
uniform vec4 window_color : source_color = vec4(0.10, 0.18, 0.26, 1.0);
uniform vec4 window_emit_color : source_color = vec4(1.0, 0.84, 0.54, 1.0);
uniform float night_emission : hint_range(0.0, 2.0) = 0.10;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.78;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.06;
uniform float glass_ratio : hint_range(0.0, 1.0) = 0.42;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float dist_fade_start : hint_range(80.0, 900.0) = 320.0;
uniform float dist_fade_end : hint_range(120.0, 1100.0) = 420.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_local_pos;

float bayer4(vec2 p) {
	vec2 fp = floor(mod(p, 4.0));
	float x = fp.x;
	float y = fp.y;
	// Branchless 4x4 ordered dither (100% Mali/Adreno Vulkan & GLES3 safe, zero array indexing)
	float b0 = mod(x, 2.0) * 8.0 + mod(y, 2.0) * 4.0;
	float b1 = mod(floor(x * 0.5), 2.0) * 2.0 + mod(floor(y * 0.5), 2.0) * 1.0;
	return (b0 + b1) / 16.0;
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_local_pos = VERTEX;
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float dist_factor = 1.0 - smoothstep(dist_fade_start, dist_fade_end, cam_dist);
	float vis = clamp(fade_alpha * dist_factor, 0.0, 1.0);
	if (vis < 0.995 && vis <= bayer4(FRAGCOORD.xy) + 0.01) {
		discard;
	}

	float near_detail = 1.0 - smoothstep(45.0, 150.0, cam_dist);
	bool is_roof = abs(v_world_normal.y) > 0.65;
	vec2 tri_uv = is_roof ? (v_world_pos.xz / tex_tile_m)
		: ((abs(v_world_normal.x) > 0.5 ? v_world_pos.zy : v_world_pos.xy) / tex_tile_m);

	vec3 wall_tex = mix(vec3(1.0), texture(wall_albedo_tex, tri_uv).rgb, use_pbr_textures * 0.72);
	float rough_tex = texture(wall_rough_tex, tri_uv).r;
	vec3 norm_tex = texture(wall_normal_tex, tri_uv).rgb;

	vec3 col = base_color.rgb * mix(vec3(1.0), wall_tex * 1.22, use_pbr_textures);
	float rough = mix(roughness_val, rough_tex, use_pbr_textures * 0.55);
	float metal = metallic_val;
	vec3 emit = vec3(0.0);
	float norm_depth = 0.52 * near_detail * use_pbr_textures;
	float ao_val = 1.0;

	if (is_roof) {
		// Concrete gravel rooftop with subtle edge parapet shadow & HVAC weathering
		float edge_ao = smoothstep(0.50, 0.36, max(abs(v_local_pos.x), abs(v_local_pos.z)));
		col = mix(base_color.rgb * 0.42, base_color.rgb * 0.56 * wall_tex, edge_ao);
		rough = 0.92;
		metal = 0.02;
		ao_val = mix(0.68, 1.0, edge_ao);
	} else {
		// Ground contact AO & rooftop eave AO for real architectural grounding!
		float ground_ao = mix(0.66, 1.0, smoothstep(0.0, 2.8, v_world_pos.y));
		float top_ao = mix(0.76, 1.0, smoothstep(0.50, 0.42, v_local_pos.y));
		ao_val = ground_ao * top_ao;

		float h_coord = abs(v_world_normal.x) > 0.5 ? v_world_pos.z : v_world_pos.x;
		float bay_scale = mix(0.32, 0.40, glass_ratio);
		float u = fract(h_coord * bay_scale);
		float floor_h = 3.55;
		float v = fract(v_world_pos.y / floor_h);
		vec2 cell_id = floor(vec2(h_coord * bay_scale, v_world_pos.y / floor_h));
		float cell_hash = hash21(cell_id);

		// Ground floor retail storefront vs upper residential/office stories
		bool is_ground_floor = v_world_pos.y < 3.65;
		float win_half_w = is_ground_floor ? 0.38 : mix(0.24, 0.41, glass_ratio);
		float win_bot = is_ground_floor ? 0.14 : 0.24;
		float win_top = is_ground_floor ? 0.82 : 0.79;

		bool in_outer_frame = (u > (0.5 - win_half_w - 0.045) && u < (0.5 + win_half_w + 0.045))
			&& (v > (win_bot - 0.045) && v < (win_top + 0.045));
		bool in_glass = (u > (0.5 - win_half_w) && u < (0.5 + win_half_w))
			&& (v > win_bot && v < win_top);
		bool is_mullion = in_glass && (abs(u - 0.5) < 0.022 || abs(v - 0.54) < 0.025);

		if (in_glass && !is_mullion) {
			// Fresnel reflective glass + interior room depth shading
			vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
			float fresnel = pow(clamp(1.0 - max(dot(v_world_normal, view_dir), 0.0), 0.0001, 1.0), 3.2);
			vec3 sky_refl = vec3(0.56, 0.68, 0.80);
			vec3 interior = mix(window_color.rgb * 0.72, window_color.rgb * 1.38, cell_hash * 0.55);
			// Dark window top recess AO (simulates 3D inset!)
			float inset_ao = mix(0.55, 1.0, smoothstep(win_top, win_top - 0.14, v));
			col = mix(interior * inset_ao, sky_refl, clamp(fresnel * 0.68 + 0.12, 0.0, 0.78));
			rough = 0.09;
			metal = 0.42;
			norm_depth = 0.0;
			if (is_ground_floor || cell_hash > 0.54) {
				float warmth = is_ground_floor ? 0.95 : (0.45 + 0.55 * cell_hash);
				emit = window_emit_color.rgb * night_emission * warmth;
			}
		} else if (in_outer_frame || is_mullion) {
			// Recessed dark metallic/stone window frame & sill
			bool is_sill = v < win_bot;
			col = is_sill ? (base_color.rgb * 0.68) : vec3(0.16, 0.18, 0.21);
			rough = 0.48;
			metal = is_sill ? 0.05 : 0.35;
			norm_depth *= 0.2;
		} else {
			// Masonry wall + dressed stone ground-floor plinth + horizontal floor cornice ledge
			float plinth = is_ground_floor ? 0.78 : 1.0;
			float cornice = (v < 0.07 || v > 0.94) ? 0.86 : 1.0;
			col = col * plinth * cornice;
		}
	}

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.08, 0.96);
	METALLIC = metal;
	AO = ao_val;
	EMISSION = emit;
	NORMAL_MAP = norm_tex;
	NORMAL_MAP_DEPTH = norm_depth;
}
