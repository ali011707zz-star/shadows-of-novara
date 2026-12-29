class_name DayNightCycle
extends Node
## Real-time 24-hour Gulf Day/Night lighting controller (Shadows of Novara v0.17.1).
## Balances cinematic playable night illumination across moonlight, sky ambient, exposure,
## StreetLightPool, NovaraSpire accent bands, GLB glass landmarks, and procedural windows.

@export var hours_per_second: float = 24.0 / 360.0

var _hour: float = 15.5
var _is_night: bool = false
var _sun: DirectionalLight3D = null
var _world_env: WorldEnvironment = null
var _window_lit_mat: StandardMaterial3D = null
var _streamer: Node3D = null
var _emit_accum: float = 0.0

func setup(sun: DirectionalLight3D, world_env: WorldEnvironment, window_lit_mat: StandardMaterial3D, start_hour: float = 15.5, streamer: Node3D = null) -> void:
	_streamer = streamer
	_sun = sun
	_world_env = world_env
	_window_lit_mat = window_lit_mat
	_hour = fposmod(start_hour, 24.0)
	if not EventBus.time_skip_requested.is_connected(advance_time_phase):
		EventBus.time_skip_requested.connect(advance_time_phase)
	_apply_lighting(true)

func get_hour() -> float:
	return _hour

func is_night() -> bool:
	return _is_night

func set_time_hour(new_hour: float) -> void:
	_hour = fposmod(new_hour, 24.0)
	_apply_lighting(true)

func advance_time_phase() -> void:
	if _hour < 11.0:
		set_time_hour(15.5)
	elif _hour < 17.0:
		set_time_hour(18.5)
	elif _hour < 20.5:
		set_time_hour(22.5)
	else:
		set_time_hour(8.5)

func _process(delta: float) -> void:
	_hour = fposmod(_hour + hours_per_second * delta, 24.0)
	_apply_lighting(false)
	_emit_accum += delta
	if _emit_accum >= 0.45:
		_emit_accum = 0.0
		EventBus.time_of_day_changed.emit(_hour, _is_night)

func _apply_lighting(force_emit: bool) -> void:
	var sun_phase: float = ((_hour - 5.2) / 13.8) * PI
	var sun_elev: float = sin(sun_phase)
	var day_factor: float = clampf((sun_elev + 0.20) / 0.34, 0.0, 1.0)
	var sunset_factor: float = clampf(1.0 - absf(sun_elev - 0.18) / 0.36, 0.0, 1.0)
	var night_factor: float = 1.0 - day_factor
	var night_now: bool = _hour >= 19.6 or _hour < 5.2
	var night_changed: bool = night_now != _is_night
	_is_night = night_now

	if _sun != null:
		var pitch_deg: float = lerpf(-22.0, -56.0, clampf(absf(sun_elev), 0.0, 1.0))
		var yaw_deg: float = -42.0 + (_hour / 24.0) * 360.0
		_sun.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
		var noon_col: Color = Color(1.0, 0.95, 0.88)
		var sunset_col: Color = Color(1.0, 0.62, 0.34)
		var moon_col: Color = Color(0.62, 0.76, 1.0)
		var day_col: Color = noon_col.lerp(sunset_col, sunset_factor * 0.84)
		_sun.light_color = moon_col.lerp(day_col, day_factor)
		# Crisp moody moonlight at 22:30 — readable cars/player/facades without washing out night contrast.
		_sun.light_energy = lerpf(0.58, 1.92, day_factor) * lerpf(1.0, 0.92, sunset_factor * 0.40)

	if _world_env != null and _world_env.environment != null:
		var env: Environment = _world_env.environment
		env.background_energy_multiplier = lerpf(0.72, 1.08, day_factor)
		env.ambient_light_energy = lerpf(0.64, 0.56, day_factor)
		env.tonemap_exposure = lerpf(1.08, 1.04, day_factor)
		var fog_day: Color = Color(0.76, 0.84, 0.94)
		var fog_sunset: Color = Color(0.94, 0.60, 0.38)
		var fog_night: Color = Color(0.08, 0.12, 0.22)
		env.fog_light_color = fog_night.lerp(fog_day.lerp(fog_sunset, sunset_factor * 0.80), day_factor)
		env.fog_density = lerpf(0.00058, 0.00034 + sunset_factor * 0.00024, day_factor)
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sky_mat: ProceduralSkyMaterial = env.sky.sky_material as ProceduralSkyMaterial
			var top_day: Color = Color(0.16, 0.40, 0.74)
			var top_sunset: Color = Color(0.30, 0.28, 0.54)
			var top_night: Color = Color(0.09, 0.14, 0.28)
			var hor_day: Color = Color(0.72, 0.84, 0.96)
			var hor_sunset: Color = Color(1.0, 0.62, 0.34)
			var hor_night: Color = Color(0.20, 0.28, 0.45)
			sky_mat.sky_top_color = top_night.lerp(top_day.lerp(top_sunset, sunset_factor * 0.80), day_factor)
			sky_mat.sky_horizon_color = hor_night.lerp(hor_day.lerp(hor_sunset, sunset_factor * 0.90), day_factor)
			sky_mat.ground_horizon_color = sky_mat.sky_horizon_color.darkened(0.14)
			sky_mat.ground_bottom_color = Color(0.15, 0.17, 0.24).lerp(Color(0.28, 0.25, 0.20), day_factor)

	if _window_lit_mat != null:
		_window_lit_mat.emission_energy_multiplier = lerpf(1.65, 0.25, day_factor)
	if _streamer != null and _streamer.has_method("set_night_emission"):
		_streamer.call("set_night_emission", lerpf(1.75, 0.05, day_factor))
	if _streamer != null and _streamer.has_method("set_night_factor"):
		_streamer.call("set_night_factor", night_factor)

	DubaiArchitecture.set_night_factor(night_factor)
	ChunkLandmarkSpawner.set_night_factor(night_factor)
	var lp: StreetLightPool = StreetLightPool.get_instance()
	if lp != null:
		lp.set_night_factor(night_factor)

	if force_emit or night_changed:
		EventBus.time_of_day_changed.emit(_hour, _is_night)
