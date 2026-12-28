class_name GraphicsSettings
extends Node
## Manages Mobile Graphics Quality Presets (Low / Medium / High) for Android Vulkan & GLES3.
## Dynamically adjusts 3D resolution scale, shadow distance/enable, WorldStreamer load radius,
## visibility range, active streamed vehicle cap, and active citizen cap.

const PRESETS: Dictionary = {
	"low": {
		"label_ar": "منخفض",
		"scale_3d": 0.72,
		"shadows": false,
		"shadow_dist": 45.0,
		"stream_radius": 1,
		"vis_end": 270.0,
		"max_parked": 6,
		"max_peds": 8,
	},
	"medium": {
		"label_ar": "متوسط",
		"scale_3d": 0.88,
		"shadows": true,
		"shadow_dist": 78.0,
		"stream_radius": 2,
		"vis_end": 390.0,
		"max_parked": 12,
		"max_peds": 14,
	},
	"high": {
		"label_ar": "عالي",
		"scale_3d": 1.0,
		"shadows": true,
		"shadow_dist": 120.0,
		"stream_radius": 3,
		"vis_end": 520.0,
		"max_parked": 18,
		"max_peds": 18,
	},
}

var _current_preset: String = "medium"
var _sun: DirectionalLight3D = null
var _streamer: WorldStreamer = null
var _traffic: TrafficManager = null
var _peds: PedestrianManager = null

func setup(
	sun: DirectionalLight3D,
	streamer: WorldStreamer,
	traffic: TrafficManager,
	peds: PedestrianManager,
	initial_preset: String = "medium"
) -> void:
	_sun = sun
	_streamer = streamer
	_traffic = traffic
	_peds = peds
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
	if _sun != null:
		_sun.shadow_enabled = bool(cfg["shadows"])
		_sun.directional_shadow_max_distance = float(cfg["shadow_dist"])
	if _streamer != null:
		_streamer.apply_quality_preset(int(cfg["stream_radius"]), float(cfg["vis_end"]))
	if _traffic != null:
		_traffic.set_quality_budget(int(cfg["max_parked"]))
	if _peds != null:
		_peds.set_quality_limit(int(cfg["max_peds"]))

	EventBus.graphics_quality_changed.emit(_current_preset)
