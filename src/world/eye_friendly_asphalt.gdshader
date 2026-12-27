shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Calm, eye-friendly anti-moire urban asphalt shader (inspired by Godot Road Generator & AAA mobile roads).
// Smooths high-frequency grain at distance and applies organic macro variation to eliminate visual flicker.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 base_tint : source_color = vec3(0.32, 0.35, 0.40);
uniform float detail_tile_m = 9.0;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.28;
uniform float macro_strength : hint_range(0.0, 0.25) = 0.06;
uniform float fade_start_m = 16.0;
uniform float fade_end_m = 54.0;
uniform float roughness_base : hint_range(0.5, 1.0) = 0.89;

varying vec3 v_world_pos;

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
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float near_factor = 1.0 - smoothstep(fade_start_m, fade_end_m, cam_dist);

	// Sample real asphalt texture cleanly in world XZ space with anisotropic mipmaps.
	vec2 w_uv = v_world_pos.xz / max(detail_tile_m, 1.0);
	vec3 tex_col = texture(albedo_tex, w_uv).rgb;
	float tex_luma = dot(tex_col, vec3(0.299, 0.587, 0.114));
	// Softly center detail around 1.0 and fade out at distance -> ZERO moire shimmer!
	float micro_mod = mix(1.0, clamp(0.76 + tex_luma * 0.48, 0.82, 1.16), detail_strength * near_factor);

	// Gentle 26m macro variation breaks repetitive tiling across long avenues.
	float macro_n = smooth_noise(v_world_pos.xz * 0.038);
	float macro_mod = 1.0 + (macro_n - 0.5) * 2.0 * macro_strength;

	ALBEDO = base_tint * micro_mod * macro_mod;
	ROUGHNESS = clamp(roughness_base - (macro_n - 0.5) * 0.07, 0.78, 0.96);
	METALLIC = 0.0;
	SPECULAR = 0.24;
}
