class_name DayNightCycle
extends Node
## Real-time 24-hour Mediterranean Day/Night lighting controller for Shadows of Novara.
## Animates SunLight, Sky/Fog atmosphere, glowing building windows & vehicle headlights.

## 1 full 24h game day every 360 real seconds (6 minutes -> smooth golden sunset & starry night).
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

## One-tap cycle for players: Afternoon (15:30) -> Sunset (18:15) -> Night (22:30) -> Morning (08:30).
func advance_time_phase() -> void:
	if _hour < 11.0:
		set_time_hour(15.5)
	elif _hour < 17.0:
		set_time_hour(18.25)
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
	var night_now: bool = _hour >= 19.0 or _hour < 5.75
	var night_changed: bool = night_now != _is_night
	_is_night = night_now

	# Sun elevation curve: peaks at 12:30 (62 deg), sets at 18:45, moon rises at night.
	var sun_phase: float = ((_hour - 6.0) / 12.0) * PI
	var sun_elev: float = sin(sun_phase) # >0 during day, <0 at night
	var day_factor: float = clampf((sun_elev + 0.14) / 0.55, 0.0, 1.0)
	var sunset_factor: float = clampf(1.0 - absf(sun_elev - 0.12) / 0.28, 0.0, 1.0)

	if _sun != null:
		var pitch_deg: float = lerpf(-16.0, -64.0, clampf(absf(sun_elev), 0.0, 1.0))
		var yaw_deg: float = -35.0 + (_hour / 24.0) * 360.0
		_sun.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
		var noon_col: Color = Color(1.0, 0.96, 0.89)
		var sunset_col: Color = Color(1.0, 0.62, 0.34)
		var moon_col: Color = Color(0.56, 0.68, 0.92)
		var day_col: Color = noon_col.lerp(sunset_col, sunset_factor * 0.82)
		_sun.light_color = moon_col.lerp(day_col, day_factor)
		_sun.light_energy = lerpf(0.28, 1.32, day_factor)

	if _world_env != null and _world_env.environment != null:
		var env: Environment = _world_env.environment
		env.background_energy_multiplier = lerpf(0.20, 1.08, day_factor)
		env.ambient_light_energy = lerpf(0.32, 1.05, day_factor)
		var fog_day: Color = Color(0.76, 0.81, 0.86)
		var fog_sunset: Color = Color(0.88, 0.58, 0.42)
		var fog_night: Color = Color(0.06, 0.09, 0.17)
		env.fog_light_color = fog_night.lerp(fog_day.lerp(fog_sunset, sunset_factor * 0.78), day_factor)
		env.fog_density = lerpf(0.00095, 0.00042 + sunset_factor * 0.00024, day_factor)

	if _window_lit_mat != null:
		_window_lit_mat.emission_energy_multiplier = lerpf(2.8, 0.55, day_factor)
	if _streamer != null and _streamer.has_method("set_night_emission"):
		_streamer.call("set_night_emission", lerpf(1.45, 0.08, day_factor))
	if _streamer != null and _streamer.has_method("set_night_factor"):
		_streamer.call("set_night_factor", 1.0 - day_factor)

	if force_emit or night_changed:
		EventBus.time_of_day_changed.emit(_hour, _is_night)
