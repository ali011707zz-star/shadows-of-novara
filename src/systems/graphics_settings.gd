class_name GraphicsSettings
extends Node
## Manages Mobile Graphics Quality Presets (Low / Medium / High) for Android Vulkan & GLES3.
## Dynamically adjusts 3D resolution scale, shadows & blur, ACES Glow/Bloom, Coastal Water
## shader quality, street furniture detail density, WorldStreamer radius/visibility,
## active streamed vehicle cap, and active citizen cap.

const PRESETS: Dictionary = {
	"low": {
		"label_ar": "منخفض",
		"scale_3d": 0.72,
		"shadows": false,
		"shadow_dist": 45.0,
		"shadow_blur": 1.0,
		"glow": false,
		"glow_intensity": 0.0,
		"water_quality": 0.0,
		"detail_scale": 0.45,
		"stream_radius": 1,
		"vis_end": 270.0,
		"max_parked": 6,
		"max_peds": 18,
		"mip_bias": 0.45,
		"mesh_lod": 1.6,
	},
	"medium": {
		"label_ar": "متوسط",
		"scale_3d": 0.94,
		"shadows": true,
		"shadow_dist": 105.0,
		"shadow_blur": 1.2,
		"glow": true,
		"glow_intensity": 0.28,
		"water_quality": 1.0,
		"detail_scale": 0.85,
		"stream_radius": 2,
		"vis_end": 410.0,
		"max_parked": 12,
		"max_peds": 28,
		"mip_bias": 0.0,
		"mesh_lod": 1.0,
	},
	"high": {
		"label_ar": "عالي",
		"scale_3d": 1.0,
		"shadows": true,
		"shadow_dist": 130.0,
		"shadow_blur": 1.8,
		"glow": true,
		"glow_intensity": 0.42,
		"water_quality": 2.0,
		"detail_scale": 1.0,
		"stream_radius": 3,
		"vis_end": 540.0,
		"max_parked": 18,
		"max_peds": 36,
		"mip_bias": -0.25,
		"mesh_lod": 0.75,
	},
}

var _current_preset: String = "medium"
var _sun: DirectionalLight3D = null
var _streamer: WorldStreamer = null
var _traffic: TrafficManager = null
var _peds: PedestrianManager = null
var _world_env: WorldEnvironment = null

func setup(
	sun: DirectionalLight3D,
	streamer: WorldStreamer,
	traffic: TrafficManager,
	peds: PedestrianManager,
	initial_preset: String = "medium",
	world_env: WorldEnvironment = null) -> void:
	_sun = sun
	_streamer = streamer
	_traffic = traffic
	_peds = peds
	_world_env = world_env
	apply_preset(initial_preset)

func get_current_preset() -> String:
	return _current_preset

func apply_preset(preset_name: String) -> void:
	var key: String = preset_name.to_lower()
	if not PRESETS.has(key):
		key = "medium"
	_current_preset = key
	var cfg: Dictionary = PRESETS[key] as Dictionary
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.scaling_3d_scale = float(cfg["scale_3d"])
		vp.texture_mipmap_bias = float(cfg["mip_bias"])
		vp.mesh_lod_threshold = float(cfg["mesh_lod"])
	if _sun != null:
		_sun.shadow_enabled = bool(cfg["shadows"])
		_sun.directional_shadow_max_distance = float(cfg["shadow_dist"])
		_sun.shadow_blur = float(cfg["shadow_blur"])
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.glow_enabled = bool(cfg["glow"])
		_world_env.environment.glow_intensity = float(cfg["glow_intensity"])
	if _streamer != null:
		_streamer.apply_quality_preset(
			int(cfg["stream_radius"]),
			float(cfg["vis_end"]),
			float(cfg["detail_scale"]),
			float(cfg["water_quality"])
		)
	if _traffic != null:
		_traffic.set_quality_budget(int(cfg["max_parked"]))
	if _peds != null:
		_peds.set_quality_limit(int(cfg["max_peds"]))
	EventBus.graphics_quality_changed.emit(_current_preset)
