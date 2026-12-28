shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Mobile-friendly procedural facade + smooth screen-space Bayer dither fade-in/out.
// Prevents abrupt building pop-in during WorldStreamer chunk transitions without alpha-sort artifacts.
uniform vec4 base_color : source_color = vec4(0.76, 0.72, 0.65, 1.0);
uniform vec4 window_color : source_color = vec4(0.14, 0.22, 0.30, 1.0);
uniform vec4 window_emit_color : source_color = vec4(1.0, 0.86, 0.56, 1.0);
uniform float night_emission : hint_range(0.0, 2.0) = 0.12;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.72;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.08;
uniform float glass_ratio : hint_range(0.0, 1.0) = 0.42;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float dist_fade_start : hint_range(80.0, 900.0) = 320.0;
uniform float dist_fade_end : hint_range(120.0, 1100.0) = 420.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float bayer4(vec2 p) {
	ivec2 ip = ivec2(mod(p, 4.0));
	int idx = ip.y * 4 + ip.x;
	const float m[16] = float[16](
		0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
		12.0/16.0, 4.0/16.0, 14.0/16.0,  6.0/16.0,
		3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
		15.0/16.0, 7.0/16.0, 13.0/16.0,  5.0/16.0
	);
	return m[idx];
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float dist_factor = 1.0 - smoothstep(dist_fade_start, dist_fade_end, cam_dist);
	float vis = clamp(fade_alpha * dist_factor, 0.0, 1.0);
	if (vis < 0.995) {
		if (vis <= bayer4(FRAGCOORD.xy) + 0.01) {
			discard;
		}
	}

	// Roof vs Wall procedural facade windows (zero extra geometry or draw calls!)
	bool is_roof = abs(v_world_normal.y) > 0.65;
	vec3 col = base_color.rgb;
	float rough = roughness_val;
	float metal = metallic_val;
	vec3 emit = vec3(0.0);

	if (is_roof) {
		col = base_color.rgb * 0.62;
		rough = 0.88;
		metal = 0.02;
	} else {
		float h_coord = abs(v_world_normal.x) > 0.5 ? v_world_pos.z : v_world_pos.x;
		float u = fract(h_coord * 0.34);
		float v = fract(v_world_pos.y * 0.28);
		float win_w = mix(0.24, 0.40, glass_ratio);
		bool in_win = (v_world_pos.y > 3.2) && (u > (0.5 - win_w) && u < (0.5 + win_w)) && (v > 0.22 && v < 0.78);
		if (in_win) {
			float cell_hash = fract(sin(dot(floor(vec2(h_coord * 0.34, v_world_pos.y * 0.28)), vec2(12.9898, 78.233))) * 43758.5453);
			col = mix(window_color.rgb, window_color.rgb * 1.35, cell_hash * 0.4);
			rough = 0.14;
			metal = 0.45;
			if (cell_hash > 0.55) {
				emit = window_emit_color.rgb * night_emission * (0.45 + 0.55 * cell_hash);
			}
		} else {
			// Ground-floor stone plinth & subtle floor cornice bands
			float plinth = v_world_pos.y < 3.4 ? 0.82 : 1.0;
			float band = (v < 0.08) ? 0.91 : 1.0;
			col = base_color.rgb * plinth * band;
		}
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emit;
}
