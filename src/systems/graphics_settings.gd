class_name GraphicsSettings
extends Node
## Manages Mobile Graphics Quality Presets for Android Vulkan & GLES3 (v0.17.1).
## Maps Performance/Balanced/Quality labels onto stable low/medium/high API keys:
## - low (Performance): safe 30 FPS target for Helio G99 / Mali-G57 MC2 mid-range phones
## - medium (Balanced): tuned shadows, gentle glow, pooled night lights & lean chunk radius
## - high (Quality): full skyline draw distance, crisp shadows & full street lighting pool

const PRESETS: Dictionary = {
	"low": {
		"label_ar": "أداء",
		"scale_3d": 0.72,
		"shadows": false,
		"shadow_dist": 45.0,
		"shadow_blur": 1.0,
		"glow": false,
		"glow_intensity": 0.0,
		"water_quality": 0.0,
		"detail_scale": 0.45,
		"stream_radius": 1,
		"vis_end": 260.0,
		"max_parked": 6,
		"max_peds": 18,
		"max_lights": 2,
		"mip_bias": 0.45,
		"mesh_lod": 1.6,
	},
	"medium": {
		"label_ar": "متوازن",
		"scale_3d": 0.84,
		"shadows": true,
		"shadow_dist": 72.0,
		"shadow_blur": 1.0,
		"glow": true,
		"glow_intensity": 0.20,
		"water_quality": 1.0,
		"detail_scale": 0.76,
		"stream_radius": 2,
		"vis_end": 340.0,
		"max_parked": 10,
		"max_peds": 28,
		"max_lights": 6,
		"mip_bias": 0.15,
		"mesh_lod": 1.15,
	},
	"high": {
		"label_ar": "جودة",
		"scale_3d": 1.0,
		"shadows": true,
		"shadow_dist": 115.0,
		"shadow_blur": 1.6,
		"glow": true,
		"glow_intensity": 0.30,
		"water_quality": 2.0,
		"detail_scale": 1.0,
		"stream_radius": 3,
		"vis_end": 480.0,
		"max_parked": 16,
		"max_peds": 36,
		"max_lights": 10,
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
	match key:
		"performance": key = "low"
		"balanced": key = "medium"
		"quality": key = "high"
	if not PRESETS.has(key):
		key = "low" if OS.get_name() == "Android" else "medium"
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
	var lp: StreetLightPool = StreetLightPool.get_instance()
	if lp != null:
		lp.set_max_lights(int(cfg["max_lights"]))
	EventBus.graphics_quality_changed.emit(_current_preset)
