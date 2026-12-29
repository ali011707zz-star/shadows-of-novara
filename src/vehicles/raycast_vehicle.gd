class_name RaycastVehicle
extends RigidBody3D
## Universal 4x RayCast3D vehicle supporting all 5 Novara archetypes (hatch, sedan, police, muscle, taxi)
## plus seamless Player or Traffic AI driving control with GEVP-inspired suspension & stability.

@export var config: VehicleConfig
@export var archetype: String = "hatch"
@export var paint_color: Color = Color(0.11, 0.17, 0.25)

const MAX_DOOR_ANGLE_RAD: float = deg_to_rad(64.0)
const ROLL_CENTER_HEIGHT: float = 0.14
const VISUAL_MAX_ROLL_DEG: float = 3.8
const VISUAL_MAX_PITCH_DEG: float = 1.8

@onready var ray_fl: RayCast3D = $WheelRays/RayFL
@onready var ray_fr: RayCast3D = $WheelRays/RayFR
@onready var ray_rl: RayCast3D = $WheelRays/RayRL
@onready var ray_rr: RayCast3D = $WheelRays/RayRR
@onready var car_model: Node3D = $CarModel
@onready var wheel_visuals_root: Node3D = $WheelVisuals
@onready var interactable: InteractableComponent = $InteractableComponent
@onready var vehicle_camera: VehicleCamera = $VehicleCamera

var _rays: Array[RayCast3D] = []
var _model_wheels: Array[Node3D] = []
var _extra_wheels: Array[Node3D] = []
var _wheel_spin_axis: String = "x"
var _door_swing_sign: float = 1.0
var _door_fl: Node3D = null
var _door_fr: Node3D = null
var _steer_wheel: Node3D = null
var _lowpoly_lod: Node3D = null
var _using_lowpoly_lod: bool = false
var _lod_check_timer: float = 0.0
var _pending_health_ratio: float = -1.0
var _taillight_mats: Array[StandardMaterial3D] = []
var _headlight_mats: Array[StandardMaterial3D] = []
var _police_red_mat: StandardMaterial3D = null
var _police_blue_mat: StandardMaterial3D = null
var _siren_phase: float = 0.0
var _damage: VehicleDamage = null
var _is_night_lights: bool = false
var _pursuit_mode: bool = false
var _was_ai_before_boarding: bool = false
var _prev_compressions: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _drivetrain: VehicleDrivetrain = VehicleDrivetrain.new()
var _wheelbase: float = 2.68
var _half_track: float = 0.81
var _grounded_wheels: int = 4
var _car_model_base_basis: Basis = Basis.IDENTITY
var _visual_roll_rad: float = 0.0
var _visual_pitch_rad: float = 0.0
var _door_fl_target: float = 0.0
var _door_fr_target: float = 0.0
var _door_fl_cur: float = 0.0
var _door_fr_cur: float = 0.0
var _is_driven: bool = false
var _ai_active: bool = false
var _ai_throttle: float = 0.0
var _ai_steer: float = 0.0
var _ai_handbrake: bool = false
var _steer_input_sm: float = 0.0
var _steer_angle: float = 0.0
var _steer_left_rad: float = 0.0
var _steer_right_rad: float = 0.0
var _wheel_spin: float = 0.0
var _smoothed_throttle: float = 0.0
var _touch_throttle: float = 0.0
var _touch_steer: float = 0.0
var _touch_handbrake: bool = false
var _has_touch_override: bool = false
var _seat_profile: Dictionary = {}


func _ready() -> void:
	if config == null or archetype != "hatch":
		config = VehicleCatalog.create_config(archetype)
	mass = config.mass_kg
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = config.center_of_mass
	linear_damp = 0.02
	angular_damp = 0.85
	contact_monitor = true
	max_contacts_reported = 6
	_rays = [ray_fl, ray_fr, ray_rl, ray_rr]
	_wheelbase = maxf(absf(ray_fl.position.z - ray_rl.position.z), 1.8)
	_half_track = maxf(absf(ray_fr.position.x - ray_fl.position.x) * 0.5, 0.6)
	var max_ray_len: float = config.suspension_rest_dist + config.wheel_radius + 0.32
	for ray: RayCast3D in _rays:
		ray.target_position = Vector3(0.0, -max_ray_len, 0.0)
		ray.collision_mask = 1
		ray.exclude_parent = true
	var vis: Dictionary = HatchVisuals.setup(car_model, wheel_visuals_root, _rays, config.wheel_radius, archetype, paint_color)
	car_model = vis["car_model"] as Node3D
	_car_model_base_basis = car_model.transform.basis
	_door_fl = vis["door_fl"] as Node3D
	_door_fr = vis["door_fr"] as Node3D
	_steer_wheel = vis["steer_wheel"] as Node3D
	_model_wheels = vis["model_wheels"] as Array[Node3D]
	_extra_wheels = vis.get("extra_wheels", []) as Array[Node3D]
	_wheel_spin_axis = String(vis["wheel_spin_axis"])
	_door_swing_sign = float(vis.get("door_swing_sign", 1.0))
	_taillight_mats = vis["taillight_mats"] as Array[StandardMaterial3D]
	_headlight_mats = vis["headlight_mats"] as Array[StandardMaterial3D]
	_police_red_mat = vis["police_red_mat"] as StandardMaterial3D
	_police_blue_mat = vis["police_blue_mat"] as StandardMaterial3D
	_damage = VehicleDamage.new()
	_damage.name = "VehicleDamage"
	add_child(_damage)
	if _pending_health_ratio >= 0.0 and _damage.has_method("set_health_ratio"):
		_damage.call("set_health_ratio", _pending_health_ratio)
	if not EventBus.time_of_day_changed.is_connected(_on_time_of_day_changed):
		EventBus.time_of_day_changed.connect(_on_time_of_day_changed)
	_seat_profile = VehicleSeatProfiles.get_profile(archetype)
	if vehicle_camera != null:
		vehicle_camera.follow_height = float(_seat_profile.get("camera_height", 1.72))
		vehicle_camera.follow_distance = float(_seat_profile.get("camera_dist", 6.1))
	if VehicleCatalog.get_vehicle_class(archetype) == "motorcycle":
		var body_cs: CollisionShape3D = get_node_or_null("BodyCollision") as CollisionShape3D
		if body_cs != null:
			var bshape: BoxShape3D = BoxShape3D.new()
			bshape.size = Vector3(0.72, 0.88, 2.05)
			body_cs.shape = bshape
			body_cs.position = Vector3(0.0, 0.56, 0.0)
		var cab_cs: CollisionShape3D = get_node_or_null("CabinCollision") as CollisionShape3D
		if cab_cs != null:
			cab_cs.disabled = true
	if interactable != null:
		interactable.prompt_label = VehicleCatalog.get_prompt_label(archetype)
		interactable.interacted.connect(_on_interacted)


func configure_vehicle(new_archetype: String, new_color: Color = Color(0.11, 0.17, 0.25)) -> void:
	archetype = new_archetype
	paint_color = new_color
	config = VehicleCatalog.create_config(archetype)


func has_visible_interior() -> bool:
	return should_show_driver()

func should_show_driver() -> bool:
	if _seat_profile.is_empty():
		_seat_profile = VehicleSeatProfiles.get_profile(archetype)
	return bool(_seat_profile.get("show_driver", true))

func get_seat_profile() -> Dictionary:
	if _seat_profile.is_empty():
		_seat_profile = VehicleSeatProfiles.get_profile(archetype)
	return _seat_profile

func is_motorcycle() -> bool:
	return VehicleCatalog.get_vehicle_class(archetype) == "motorcycle"

func get_rider_lean_rad() -> float:
	return _visual_roll_rad

func get_rider_pitch_rad() -> float:
	return _visual_pitch_rad


func set_ai_enabled(enabled: bool) -> void:
	_ai_active = enabled
	if not enabled:
		_ai_throttle = 0.0
		_ai_steer = 0.0
		_ai_handbrake = false


func is_ai_controlled() -> bool:
	return _ai_active and not _is_driven


func set_ai_controls(throttle: float, steer: float, handbrake: bool) -> void:
	_ai_throttle = clampf(throttle, -1.0, 1.0)
	_ai_steer = clampf(steer, -1.0, 1.0)
	_ai_handbrake = handbrake


## Stops AI traffic cleanly when the player presses Enter Car so boarding is smooth.
func stop_ai_for_boarding() -> void:
	if _ai_active:
		_was_ai_before_boarding = true
		_ai_active = false
		_ai_throttle = 0.0
		_ai_steer = 0.0
		_ai_handbrake = true
		linear_velocity *= 0.15
		angular_velocity *= 0.20

func set_pursuit_mode(active: bool) -> void:
	_pursuit_mode = active

func is_in_pursuit() -> bool:
	return _pursuit_mode and _ai_active

func get_health() -> float:
	return _damage.health if _damage != null else 100.0

func apply_damage(amount: float) -> void:
	if _damage != null:
		_damage.apply_damage(amount, _is_driven)

func repair_vehicle() -> void:
	if _damage != null:
		_damage.repair()
	if _is_driven:
		EventBus.vehicle_health_changed.emit(1.0, false)
	EventBus.vehicle_repaired.emit(self)

func _on_time_of_day_changed(_hour: float, is_night: bool) -> void:
	_is_night_lights = is_night


func set_door_open(is_left: bool, open_amount: float) -> void:
	var clamped: float = clampf(open_amount, 0.0, 1.0)
	if is_left:
		_door_fl_target = clamped
	else:
		_door_fr_target = clamped


func get_door_open_amount(is_left: bool) -> float:
	return _door_fl_cur if is_left else _door_fr_cur


func get_steer_normalized() -> float:
	return _steer_input_sm


func get_front_steer_angles() -> Vector2:
	return Vector2(_steer_left_rad, _steer_right_rad)


func get_grounded_wheel_count() -> int:
	return _grounded_wheels


func get_physics_roll_deg() -> float:
	return rad_to_deg(asin(clampf(global_transform.basis.x.y, -1.0, 1.0)))


func get_body_roll_deg() -> float:
	return get_physics_roll_deg() + rad_to_deg(_visual_roll_rad)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_driven:
		return
	if event.is_action_pressed("interact"):
		exit_vehicle()
	elif event.is_action_pressed("reset_scene"):
		EventBus.reset_requested.emit()


func _physics_process(delta: float) -> void:
	_door_fl_cur = move_toward(_door_fl_cur, _door_fl_target, 4.6 * delta)
	_door_fr_cur = move_toward(_door_fr_cur, _door_fr_target, 4.6 * delta)
	if _door_fl != null:
		_door_fl.rotation.y = _door_swing_sign * _door_fl_cur * MAX_DOOR_ANGLE_RAD
	if _door_fr != null:
		_door_fr.rotation.y = -_door_swing_sign * _door_fr_cur * MAX_DOOR_ANGLE_RAD
	_update_distance_lod(delta)

	var raw_throttle: float = 0.0
	var raw_steer: float = 0.0
	var handbrake_active: bool = false
	var disabled_engine: bool = _damage != null and _damage.is_disabled()
	var engine_active: bool = (_is_driven or _ai_active) and not disabled_engine
	if _is_driven:
		raw_throttle = Input.get_axis("move_back", "move_forward")
		raw_steer = Input.get_axis("move_right", "move_left")
		handbrake_active = Input.is_action_pressed("handbrake")
		if _has_touch_override:
			if absf(_touch_throttle) > 0.01:
				raw_throttle = _touch_throttle
			if absf(_touch_steer) > 0.01:
				raw_steer = _touch_steer
			if _touch_handbrake:
				handbrake_active = true
	elif _ai_active:
		raw_throttle = _ai_throttle
		raw_steer = _ai_steer
		handbrake_active = _ai_handbrake
	else:
		handbrake_active = true

	var throttle_rate: float = 2.4 if absf(raw_throttle) > absf(_smoothed_throttle) else 6.0
	_smoothed_throttle = move_toward(_smoothed_throttle, raw_throttle, throttle_rate * delta)
	var v_class: String = VehicleCatalog.get_vehicle_class(archetype)
	if v_class == "boat" or v_class == "aircraft":
		var st_res: Dictionary = SpecialVehiclePhysics.step_boat(self, delta, _smoothed_throttle, raw_steer, handbrake_active, _is_driven, config.max_speed_kmh) if v_class == "boat" else SpecialVehiclePhysics.step_aircraft(self, delta, _smoothed_throttle, raw_steer, handbrake_active, _is_driven, VehicleCatalog.is_jet_aircraft(archetype), config.max_speed_kmh)
		_visual_roll_rad = lerpf(_visual_roll_rad, float(st_res["visual_roll"]), minf(delta * 6.5, 1.0))
		_visual_pitch_rad = lerpf(_visual_pitch_rad, float(st_res["visual_pitch"]), minf(delta * 6.5, 1.0))
		if car_model != null:
			car_model.transform.basis = _car_model_base_basis * Basis(Vector3.FORWARD, _visual_roll_rad) * Basis(Vector3.RIGHT, _visual_pitch_rad)
		_grounded_wheels = 4
		if _is_driven:
			var sp_kmh: float = float(st_res["speed_kmh"])
			EventBus.vehicle_telemetry_updated.emit(sp_kmh, _smoothed_throttle < -0.1, handbrake_active)
			EventBus.vehicle_drivetrain_updated.emit(clampf(sp_kmh / maxf(config.max_speed_kmh, 1.0), 0.15, 1.0), 1 if sp_kmh < 60.0 else 4, 0.0)
		return
	if v_class == "motorcycle":
		_steer_input_sm = move_toward(_steer_input_sm, raw_steer, config.steer_response * delta)
		var m_res: Dictionary = SpecialVehiclePhysics.step_motorcycle(self, _rays, config, archetype, delta, _smoothed_throttle, _steer_input_sm, handbrake_active, engine_active)
		_visual_roll_rad = lerpf(_visual_roll_rad, float(m_res["visual_roll"]), minf(delta * 7.5, 1.0))
		_visual_pitch_rad = lerpf(_visual_pitch_rad, float(m_res["visual_pitch"]), minf(delta * 7.0, 1.0))
		if car_model != null:
			car_model.transform.basis = Basis.from_euler(Vector3(_visual_pitch_rad, 0.0, _visual_roll_rad)) * _car_model_base_basis
		_grounded_wheels = int(m_res["grounded"])
		var m_fwd_spd: float = linear_velocity.dot(-global_transform.basis.z)
		_wheel_spin += (m_fwd_spd / maxf(config.wheel_radius, 0.12)) * delta
		var f_steer: float = float(m_res["front_steer_rad"])
		_steer_angle = f_steer
		_steer_left_rad = f_steer
		_steer_right_rad = f_steer
		for wi: int in range(_model_wheels.size()):
			var piv: Node3D = _model_wheels[wi]
			if is_instance_valid(piv):
				piv.rotation.y = f_steer if wi == 0 else 0.0
				var wm: Node3D = piv.get_child(0) as Node3D
				if wm != null:
					wm.rotation.x = -_wheel_spin
		_check_player_vehicle_impact()
		if _police_red_mat != null and _police_blue_mat != null:
			var siren_rate: float = 12.0 if _pursuit_mode else (7.5 if engine_active else 2.2)
			_siren_phase += delta * siren_rate
			var red_on: bool = fmod(_siren_phase, 2.0) < 1.0
			var siren_bright: bool = engine_active or _pursuit_mode
			_police_red_mat.emission_energy_multiplier = 6.5 if (siren_bright and red_on) else 0.4
			_police_blue_mat.emission_energy_multiplier = 6.5 if (siren_bright and not red_on) else 0.4
		if _is_driven:
			var m_kmh: float = float(m_res["speed_kmh"])
			var gear_est: int = clampi(int(m_kmh / maxf(config.max_speed_kmh / 6.0, 12.0)) + 1, 1, 6)
			EventBus.vehicle_telemetry_updated.emit(m_kmh, m_fwd_spd < -0.4, handbrake_active)
			EventBus.vehicle_drivetrain_updated.emit(clampf(m_kmh / maxf(config.max_speed_kmh, 1.0), 0.16, 1.0), gear_est, 0.0)
		return

	var forward_dir: Vector3 = -global_transform.basis.z
	var up_dir: Vector3 = global_transform.basis.y
	var forward_speed: float = linear_velocity.dot(forward_dir)
	var speed_kmh: float = absf(forward_speed) * 3.6
	var torque_mul: float = _drivetrain.update(delta, forward_speed, _smoothed_throttle, engine_active)

	var speed_decay: float = maxf(1.0 / (1.0 + pow(speed_kmh / 52.0, 1.45)), config.high_speed_steer_factor)
	var is_returning: bool = absf(raw_steer) < 0.05 or (signf(raw_steer) != signf(_steer_input_sm) and absf(_steer_input_sm) > 0.05)
	var steer_rate: float = (8.8 if is_returning else config.steer_response) * clampf(1.0 - speed_kmh / 180.0, 0.55, 1.0)
	_steer_input_sm = move_toward(_steer_input_sm, raw_steer, steer_rate * delta)
	_steer_angle = _steer_input_sm * deg_to_rad(config.max_steer_deg) * speed_decay
	_compute_ackermann_angles(_steer_angle)

	var compressions: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var hit_points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var hit_flags: Array[bool] = [false, false, false, false]
	var visual_ys: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	_grounded_wheels = 0
	for i: int in range(4):
		var ray: RayCast3D = _rays[i]
		ray.force_raycast_update()
		visual_ys[i] = -config.suspension_rest_dist
		if ray.is_colliding():
			var hp: Vector3 = ray.get_collision_point()
			var susp_len: float = ray.global_position.distance_to(hp) - config.wheel_radius
			compressions[i] = clampf(config.suspension_rest_dist - susp_len, 0.0, config.suspension_rest_dist)
			hit_points[i] = hp
			hit_flags[i] = true
			visual_ys[i] = -clampf(susp_len, 0.04, config.suspension_rest_dist + 0.08)
			_grounded_wheels += 1

	var wheel_mass_share: float = mass * 0.25
	var max_slip: float = 0.0
	var total_lat_force: float = 0.0
	var total_long_force: float = 0.0
	var opp_indices: Array[int] = [1, 0, 3, 2]
	for i: int in range(4):
		var ray: RayCast3D = _rays[i]
		var is_front: bool = i < 2
		var wheel_steer: float = (_steer_left_rad if i == 0 else _steer_right_rad) if is_front else 0.0
		if hit_flags[i]:
			var comp: float = compressions[i]
			var comp_vel: float = (comp - _prev_compressions[i]) / maxf(delta, 0.001)
			var damp_mul: float = 0.90 if comp_vel >= 0.0 else 1.12
			var arb_f: float = (comp - compressions[opp_indices[i]]) * config.anti_roll_strength
			var spring_f: float = maxf(comp * config.spring_strength + comp_vel * config.spring_damper * damp_mul + arb_f, 0.0)
			var contact_offset: Vector3 = hit_points[i] - global_position
			apply_force(up_dir * spring_f, contact_offset)

			var tire_offset: Vector3 = (hit_points[i] + up_dir * ROLL_CENTER_HEIGHT) - global_position
			var wheel_basis: Basis = global_transform.basis.rotated(up_dir, wheel_steer) if is_front else global_transform.basis
			var wheel_forward: Vector3 = -wheel_basis.z
			var wheel_right: Vector3 = wheel_basis.x
			var point_vel: Vector3 = linear_velocity + angular_velocity.cross(contact_offset)
			var lat_vel: float = point_vel.dot(wheel_right)
			var grip: float = config.front_grip if is_front else (config.rear_handbrake_grip if handbrake_active else config.rear_grip)
			var load_scale: float = clampf(spring_f / maxf(wheel_mass_share * 9.81, 1.0), 0.55, 1.45)
			var max_lat_w: float = config.max_lateral_force * 0.34 * load_scale
			var lat_force: float = max_lat_w * tanh((-lat_vel * wheel_mass_share * grip) / maxf(max_lat_w, 1.0))
			apply_force(wheel_right * lat_force, tire_offset)
			total_lat_force += lat_force
			if absf(forward_speed) > 4.0:
				max_slip = maxf(max_slip, maxf(absf(lat_vel) / maxf(absf(forward_speed), 5.0), 0.6 if (handbrake_active and not is_front) else 0.0))

			var long_f: float = _wheel_long_force(_smoothed_throttle, handbrake_active, is_front, point_vel.dot(wheel_forward), wheel_mass_share, torque_mul, engine_active)
			apply_force(wheel_forward * long_f, tire_offset)
			total_long_force += long_f
		_prev_compressions[i] = compressions[i]
		if i < _model_wheels.size():
			var pivot: Node3D = _model_wheels[i]
			pivot.position = Vector3(ray.position.x, ray.position.y + visual_ys[i], ray.position.z)
			pivot.rotation.y = wheel_steer
			var wm: Node3D = pivot.get_child(0) as Node3D
			if wm != null:
				if _wheel_spin_axis == "x":
					wm.rotation.x = -_wheel_spin
				else:
					wm.rotation.z = -_wheel_spin

	for ew: Node3D in _extra_wheels:
		if is_instance_valid(ew):
			ew.rotation.x = _wheel_spin
	if _steer_wheel != null:
		_steer_wheel.rotation.z = _steer_angle * 2.5

	var lat_g: float = clampf(total_lat_force / maxf(mass * 9.81, 1.0), -1.0, 1.0)
	var long_g: float = clampf(total_long_force / maxf(mass * 9.81, 1.0), -1.0, 1.0)
	var target_vroll: float = lat_g * deg_to_rad(VISUAL_MAX_ROLL_DEG) if _grounded_wheels >= 2 else 0.0
	var target_vpitch: float = long_g * deg_to_rad(VISUAL_MAX_PITCH_DEG) if _grounded_wheels >= 2 else 0.0
	_visual_roll_rad = lerpf(_visual_roll_rad, target_vroll, minf(7.5 * delta, 1.0))
	_visual_pitch_rad = lerpf(_visual_pitch_rad, target_vpitch, minf(6.5 * delta, 1.0))
	car_model.transform.basis = Basis.from_euler(Vector3(_visual_pitch_rad, 0.0, _visual_roll_rad)) * _car_model_base_basis

	_apply_stability_assist(handbrake_active)
	_check_player_vehicle_impact()
	var speed_sq: float = linear_velocity.length_squared()
	if speed_sq > 0.1:
		apply_central_force(-linear_velocity * sqrt(speed_sq) * config.aero_drag)
	_wheel_spin += (forward_speed / maxf(config.wheel_radius, 0.1)) * delta

	var braking: bool = engine_active and (_smoothed_throttle < -0.1 or handbrake_active)
	for tm: StandardMaterial3D in _taillight_mats:
		tm.emission_energy_multiplier = 4.4 if braking else (0.75 if engine_active else 0.25)
	if _damage != null:
		_damage.tick_velocity(linear_velocity, delta, _is_driven)
	var head_energy: float = (4.8 if _is_night_lights else 2.4) if engine_active else (1.2 if _is_night_lights else 0.2)
	for hm: StandardMaterial3D in _headlight_mats:
		hm.emission_energy_multiplier = head_energy
	if _police_red_mat != null and _police_blue_mat != null:
		var siren_rate: float = 12.0 if _pursuit_mode else (7.5 if engine_active else 2.2)
		_siren_phase += delta * siren_rate
		var red_on: bool = fmod(_siren_phase, 2.0) < 1.0
		var siren_bright: bool = engine_active or _pursuit_mode
		_police_red_mat.emission_energy_multiplier = 6.5 if (siren_bright and red_on) else 0.4
		_police_blue_mat.emission_energy_multiplier = 6.5 if (siren_bright and not red_on) else 0.4

	if _is_driven:
		EventBus.vehicle_drivetrain_updated.emit(_drivetrain.rpm_norm, _drivetrain.gear, clampf(max_slip, 0.0, 1.0))
		EventBus.vehicle_telemetry_updated.emit(absf(forward_speed) * 3.6, forward_speed < -0.5, handbrake_active)


func _compute_ackermann_angles(center_steer: float) -> void:
	if absf(center_steer) < 0.001:
		_steer_left_rad = 0.0
		_steer_right_rad = 0.0
		return
	var turn_radius: float = _wheelbase / tan(absf(center_steer))
	var inner: float = atan(_wheelbase / maxf(turn_radius - _half_track, 0.65))
	var outer: float = atan(_wheelbase / (turn_radius + _half_track))
	if center_steer > 0.0:
		_steer_left_rad = inner
		_steer_right_rad = outer
	else:
		_steer_left_rad = -outer
		_steer_right_rad = -inner


func enter_vehicle(_driver: Node3D) -> void:
	if _is_driven:
		return
	_is_driven = true
	_ai_active = false
	_drivetrain.reset()
	_smoothed_throttle = 0.0
	_steer_input_sm = 0.0
	_touch_throttle = 0.0
	_touch_steer = 0.0
	_touch_handbrake = false
	_has_touch_override = false
	if interactable != null:
		interactable.interact_enabled = false
	if vehicle_camera != null:
		vehicle_camera.set_active(true)
	EventBus.player_entered_vehicle.emit(self)
	if _damage != null:
		EventBus.vehicle_health_changed.emit(_damage.get_health_ratio(), _damage.is_smoking())
	if archetype == "police":
		EventBus.crime_committed.emit(2, "سرقة سيارة شرطة")
	elif _was_ai_before_boarding:
		EventBus.crime_committed.emit(1, "الاستيلاء على سيارة من الشارع")
	_was_ai_before_boarding = false


func exit_vehicle() -> void:
	if not _is_driven:
		return
	_is_driven = false
	_ai_active = false
	_smoothed_throttle = 0.0
	_steer_input_sm = 0.0
	_touch_throttle = 0.0
	_touch_steer = 0.0
	_touch_handbrake = false
	_has_touch_override = false
	linear_velocity *= 0.35
	if interactable != null:
		interactable.interact_enabled = true
	if vehicle_camera != null:
		vehicle_camera.set_active(false)
	EventBus.player_exited_vehicle.emit(self)


func set_touch_controls(throttle: float, steer: float, handbrake: bool) -> void:
	_touch_throttle = clampf(throttle, -1.0, 1.0)
	_touch_steer = clampf(steer, -1.0, 1.0)
	_touch_handbrake = handbrake
	_has_touch_override = true


func get_door_waypoints(is_left: bool) -> Dictionary:
	var sp: Dictionary = get_seat_profile()
	var seat_local: Vector3 = sp.get("seat_pos", Vector3(-0.36, 0.17, 0.04)) as Vector3
	var door_x: float = float(sp.get("door_side_x", 1.26))
	var door_z: float = float(sp.get("door_z", 0.04))
	var side: float = -1.0 if is_left else 1.0
	var is_moto: bool = is_motorcycle()
	var outside_raw: Vector3 = to_global(Vector3(side * door_x, 0.0, door_z))
	var sill_local: Vector3 = Vector3(side * (door_x * 0.56), seat_local.y + 0.18 if is_moto else 0.06, door_z)
	var entry_seat_local: Vector3 = seat_local if is_moto else Vector3(side * absf(seat_local.x), seat_local.y, seat_local.z)
	return {
		"is_left": is_left,
		"is_motorcycle": is_moto,
		"outside": _snap_to_ground(outside_raw),
		"sill": to_global(sill_local),
		"seat": to_global(entry_seat_local),
		"driver_seat": to_global(seat_local),
		"forward": (-global_transform.basis.z).normalized(),
		"inward": (global_transform.basis.x * (-side)).normalized(),
		"outward": (global_transform.basis.x * side).normalized(),
	}


func get_approach_corner_if_needed(actor_pos: Vector3, is_left: bool) -> Dictionary:
	var local_actor: Vector3 = to_local(actor_pos)
	var side: float = -1.0 if is_left else 1.0
	if local_actor.z < -1.55 and absf(local_actor.x) < 1.25:
		return {"needed": true, "pos": _snap_to_ground(to_global(Vector3(side * 1.48, 0.0, -1.55)))}
	if local_actor.z > 1.75 and absf(local_actor.x) < 1.25:
		return {"needed": true, "pos": _snap_to_ground(to_global(Vector3(side * 1.48, 0.0, 1.70)))}
	return {"needed": false, "pos": actor_pos}


func _snap_to_ground(pos: Vector3) -> Vector3:
	if get_world_3d() == null:
		return pos
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 1.4, pos + Vector3.DOWN * 2.0, 1)
	q.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var hp: Vector3 = hit["position"] as Vector3
		return Vector3(pos.x, hp.y, pos.z)
	return pos


func get_exit_door_info() -> Dictionary:
	for is_left: bool in [true, false]:
		var wp: Dictionary = get_door_waypoints(is_left)
		var out_pos: Vector3 = wp["outside"] as Vector3
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9, out_pos + Vector3.UP * 0.6, 1)
		q.exclude = [get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return wp
	var fallback: Dictionary = get_door_waypoints(true)
	fallback["outside"] = global_position + Vector3.UP * 2.1
	return fallback


func get_exit_world_position() -> Vector3:
	return get_exit_door_info()["outside"] as Vector3


func get_nearest_door_info(actor_pos: Vector3) -> Dictionary:
	var sp: Dictionary = get_seat_profile()
	var dx: float = float(sp.get("door_side_x", 1.26))
	var dz: float = float(sp.get("door_z", 0.04))
	var left_door: Vector3 = to_global(Vector3(-dx, 0.0, dz))
	var right_door: Vector3 = to_global(Vector3(dx, 0.0, dz))
	var use_left: bool = actor_pos.distance_squared_to(left_door) <= actor_pos.distance_squared_to(right_door)
	return {"is_left": use_left, "pos": left_door if use_left else right_door}


func get_nearest_door_position(actor_pos: Vector3) -> Vector3:
	return get_nearest_door_info(actor_pos)["pos"] as Vector3


func reset_to_transform(spawn_transform: Transform3D) -> void:
	global_transform = spawn_transform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	repair_vehicle()
	_drivetrain.reset()
	_smoothed_throttle = 0.0
	_steer_input_sm = 0.0
	_steer_angle = 0.0
	_steer_left_rad = 0.0
	_steer_right_rad = 0.0
	_visual_roll_rad = 0.0
	_visual_pitch_rad = 0.0
	if car_model != null:
		car_model.transform.basis = _car_model_base_basis
	_door_fl_target = 0.0
	_door_fr_target = 0.0
	_door_fl_cur = 0.0
	_door_fr_cur = 0.0
	_prev_compressions = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])


func is_driven() -> bool:
	return _is_driven


func _wheel_long_force(throttle: float, hb: bool, is_front: bool, w_spd: float, w_mass: float, torque_mul: float, engine_active: bool) -> float:
	if hb and not is_front:
		return clampf(-w_spd * w_mass * 8.0, -config.brake_force * 0.36, config.brake_force * 0.36)
	if hb and not engine_active:
		return clampf(-w_spd * w_mass * 7.0, -config.brake_force * 0.25, config.brake_force * 0.25)
	var max_fwd: float = config.max_speed_kmh / 3.6
	var max_rev: float = config.max_reverse_kmh / 3.6
	if throttle > 0.01:
		if w_spd < -0.5:
			return config.brake_force * 0.32 * throttle
		if w_spd < max_fwd:
			return config.engine_force * 0.25 * throttle * torque_mul
	elif throttle < -0.01:
		if w_spd > 0.5:
			return config.brake_force * 0.32 * throttle
		if absf(w_spd) < max_rev:
			return config.reverse_force * 0.25 * throttle
	return -w_spd * w_mass * config.rolling_drag


func _apply_stability_assist(handbrake_active: bool) -> void:
	var up_dot: float = clampf(global_transform.basis.y.dot(Vector3.UP), -1.0, 1.0)
	if up_dot < 0.992:
		var tilt_axis: Vector3 = global_transform.basis.y.cross(Vector3.UP)
		apply_torque(tilt_axis * (1.0 - up_dot) * mass * 22.0)
	if _grounded_wheels >= 3 and not handbrake_active:
		var yaw_rate: float = angular_velocity.dot(global_transform.basis.y)
		if linear_velocity.length() > 5.0 and absf(yaw_rate) > 1.15:
			apply_torque(-global_transform.basis.y * (yaw_rate - signf(yaw_rate) * 1.15) * mass * 0.45)


func _on_interacted(actor: Node3D) -> void:
	stop_ai_for_boarding()
	if actor != null and actor.has_method("start_vehicle_entry"):
		actor.call("start_vehicle_entry", self)
	else:
		enter_vehicle(actor)


func get_health_ratio() -> float:
	if _damage != null:
		return _damage.get_health_ratio()
	return 1.0

func set_health_ratio(ratio: float) -> void:
	_pending_health_ratio = clampf(ratio, 0.05, 1.0)
	if _damage != null and _damage.has_method("set_health_ratio"):
		_damage.call("set_health_ratio", _pending_health_ratio)

func _update_distance_lod(delta: float) -> void:
	if VehicleCatalog.get_vehicle_class(archetype) in ["boat", "aircraft", "motorcycle", "swat"]:
		return
	if _is_driven:
		if _using_lowpoly_lod:
			_set_lowpoly_lod_active(false)
		return
	_lod_check_timer += delta
	if _lod_check_timer < 0.30:
		return
	_lod_check_timer = 0.0
	var viewer: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	if viewer == null or not is_instance_valid(viewer):
		return
	var dsq: float = global_position.distance_squared_to(viewer.global_position)
	if not _using_lowpoly_lod and dsq > 34.0 * 34.0:
		_set_lowpoly_lod_active(true)
	elif _using_lowpoly_lod and dsq < 28.0 * 28.0:
		_set_lowpoly_lod_active(false)

func _set_lowpoly_lod_active(use_lp: bool) -> void:
	if use_lp and _lowpoly_lod == null:
		_lowpoly_lod = HatchVisuals.instantiate_lowpoly_lod(archetype)
		if _lowpoly_lod != null:
			add_child(_lowpoly_lod)
	if _lowpoly_lod == null:
		return
	_using_lowpoly_lod = use_lp
	_lowpoly_lod.visible = use_lp
	if car_model != null and is_instance_valid(car_model):
		car_model.visible = not use_lp
	if wheel_visuals_root != null and is_instance_valid(wheel_visuals_root):
		wheel_visuals_root.visible = not use_lp


## Detects physical front/side vehicle-to-player impacts (v0.16.0) when player is on foot.
## Applies realistic deceleration recoil to the vehicle and delegates velocity-scaled pushback,
## stagger/knockdown, cooldown deduplication & health damage to PlayerController.
func _check_player_vehicle_impact() -> void:
	if _is_driven:
		return
	var p: Node3D = GameManager.active_player
	if p == null or not is_instance_valid(p) or GameManager.is_driving():
		return
	if p.has_method("is_in_vehicle") and bool(p.call("is_in_vehicle")):
		return
	if p.has_method("is_transitioning_vehicle") and bool(p.call("is_transitioning_vehicle")):
		return
	var spd: float = linear_velocity.length()
	if spd < 1.2:
		return
	var local_p: Vector3 = to_local(p.global_position + Vector3.UP * 0.85)
	var v_class: String = VehicleCatalog.get_vehicle_class(archetype)
	var half_w: float = 0.58 if v_class == "motorcycle" else 1.22
	var half_l: float = 1.35 if v_class == "motorcycle" else 2.48
	if absf(local_p.x) <= half_w and absf(local_p.z) <= half_l and local_p.y >= -0.35 and local_p.y <= 2.15:
		var push_n: Vector3 = p.global_position - global_position
		push_n.y = 0.0
		var v_dir: Vector3 = Vector3(linear_velocity.x, 0.0, linear_velocity.z)
		if v_dir.length_squared() > 0.04:
			push_n = (push_n.normalized() * 0.45 + v_dir.normalized() * 0.55).normalized()
		elif push_n.length_squared() > 0.001:
			push_n = push_n.normalized()
		else:
			push_n = (-global_transform.basis.z).normalized()
		if p.has_method("apply_vehicle_impact"):
			var applied: bool = bool(p.call("apply_vehicle_impact", self, linear_velocity, push_n))
			if applied:
				# Visible vehicle deceleration / recoil proportional to impact energy
				var damp_mul: float = 0.76 if spd > 10.5 else (0.86 if spd > 4.8 else 0.95)
				linear_velocity.x *= damp_mul
				linear_velocity.z *= damp_mul
