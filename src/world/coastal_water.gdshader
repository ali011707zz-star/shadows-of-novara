shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Mobile-Optimized Coastal Ocean & Bay Water Shader (Shadows of Novara v0.14.0):
// - Dual animated wave normals (zero expensive Planar Reflections)
// - Schlick Fresnel sky & sun specular reflection
// - Shallow turquoise-emerald to deep Mediterranean sapphire depth gradient
// - Animated white shoreline wave foam along the Riviera Beach & Bay channels
// - Subtle sunlit shallow caustics + GraphicsSettings quality_level (0=Low, 1=Med, 2=High)

uniform vec3 shallow_color : source_color = vec3(0.10, 0.54, 0.60);
uniform vec3 deep_color : source_color = vec3(0.03, 0.19, 0.34);
uniform vec3 sky_reflect_color : source_color = vec3(0.62, 0.78, 0.92);
uniform vec3 foam_color : source_color = vec3(0.92, 0.95, 0.97);
uniform float wave_speed : hint_range(0.1, 2.0) = 0.65;
uniform float wave_scale : hint_range(0.01, 0.3) = 0.075;
uniform float quality_level : hint_range(0.0, 2.0) = 1.0;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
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
	if (quality_level >= 1.0) {
		float swell = sin(v_world_pos.x * 0.045 + TIME * wave_speed * 1.4) * 0.055
			+ cos(v_world_pos.z * 0.062 - TIME * wave_speed * 1.1) * 0.045;
		VERTEX.y += swell;
	}
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float t = TIME * wave_speed;

	// Compute coastal shoreline proximity for Riviera Beach (z~1350), Bay Channel (z~934..1114) & East Harbor (x~1670)
	float dist_beach = abs(wp.y - 1350.0);
	float dist_bay_n = abs(wp.y - 934.0);
	float dist_bay_s = abs(wp.y - 1114.0);
	float dist_harbor = (wp.y > 670.0 && wp.y < 1410.0) ? abs(wp.x - 1670.0) : 999.0;
	float shore_dist = min(min(dist_beach, dist_harbor), min(dist_bay_n, dist_bay_s));

	// Depth factor: 0 near beach/quays -> 1 deep offshore ocean
	float depth_t = smoothstep(4.0, 125.0, shore_dist);

	// Dual scrolling wave height & normal perturbation
	vec2 uv1 = wp * wave_scale + vec2(t * 0.42, t * 0.28);
	vec2 uv2 = wp * (wave_scale * 1.75) + vec2(-t * 0.34, t * 0.51);
	float n1 = vnoise(uv1);
	float n2 = quality_level >= 1.0 ? vnoise(uv2) : n1;
	float wave_h = (n1 + n2) * 0.5;

	float eps = 0.35;
	float nx = (vnoise(uv1 + vec2(eps, 0.0)) - n1) + (quality_level >= 1.0 ? (vnoise(uv2 + vec2(eps, 0.0)) - n2) * 0.7 : 0.0);
	float nz = (vnoise(uv1 + vec2(0.0, eps)) - n1) + (quality_level >= 1.0 ? (vnoise(uv2 + vec2(0.0, eps)) - n2) * 0.7 : 0.0);
	vec3 w_norm = normalize(vec3(-nx * 0.48, 1.0, -nz * 0.48));

	// Schlick Fresnel sky reflection
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndotv = clamp(dot(w_norm, view_dir), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(max(1.0 - ndotv, 0.0001), 4.2);

	vec3 water_col = mix(shallow_color, deep_color, depth_t);
	// Subtle sunlit caustics shimmering in shallow turquoise water (Medium/High)
	if (quality_level >= 1.0 && depth_t < 0.65) {
		float _cv = clamp(1.0 - abs(n1 - n2) * 2.6, 0.0, 1.0);
		float caust = _cv * _cv * _cv;
		water_col += vec3(0.08, 0.16, 0.15) * caust * (1.0 - depth_t) * (1.0 - night_factor * 0.8);
	}

	vec3 refl_col = mix(sky_reflect_color, vec3(0.08, 0.13, 0.22), night_factor);
	vec3 col = mix(water_col * mix(1.0, 0.36, night_factor), refl_col, clamp(fresnel * 0.78, 0.0, 0.84));

	// Animated coastal white foam lapping at shoreline
	float foam_mask = 0.0;
	if (quality_level >= 1.0 && shore_dist < 18.0) {
		float surf = sin(shore_dist * 0.75 - t * 2.4 + wave_h * 4.5) * 0.5 + 0.5;
		float edge_band = 1.0 - smoothstep(1.5, 14.0, shore_dist);
		foam_mask = smoothstep(0.46, 0.76, surf * edge_band + (1.0 - smoothstep(0.0, 3.2, shore_dist)) * 0.75);
		col = mix(col, foam_color * mix(1.0, 0.42, night_factor), foam_mask * 0.82);
	}

	ALBEDO = col;
	ROUGHNESS = mix(0.07 + wave_h * 0.06, 0.62, foam_mask);
	METALLIC = mix(0.18, 0.0, foam_mask);
	SPECULAR = 0.68;
	NORMAL_MAP = vec3(w_norm.x * 0.5 + 0.5, w_norm.z * 0.5 + 0.5, w_norm.y * 0.5 + 0.5);
	NORMAL_MAP_DEPTH = quality_level >= 2.0 ? 0.95 : (quality_level >= 1.0 ? 0.65 : 0.30);
}
