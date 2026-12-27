class_name RaycastVehicle
extends RigidBody3D
## Custom 4x RayCast3D vehicle with:
## - Real hinged opening/closing doors (Door_FL / Door_FR / Door_RL / Door_RR)
## - Ackermann front steering, Pacejka-style soft-knee grip, realistic cornering roll & pitch
## - 5-speed progressive automatic drivetrain, steering wheel spin, clearcoat paint & taillights.

@export var config: VehicleConfig

const MAX_DOOR_ANGLE_RAD: float = deg_to_rad(62.0)

@onready var ray_fl: RayCast3D = $WheelRays/RayFL
@onready var ray_fr: RayCast3D = $WheelRays/RayFR
@onready var ray_rl: RayCast3D = $WheelRays/RayRL
@onready var ray_rr: RayCast3D = $WheelRays/RayRR
@onready var car_model: Node3D = $CarModel
@onready var wheel_visuals_root: Node3D = $WheelVisuals
@onready var interactable: InteractableComponent = $InteractableComponent
@onready var exit_left: Marker3D = $ExitLeft
@onready var exit_right: Marker3D = $ExitRight
@onready var vehicle_camera: VehicleCamera = $VehicleCamera

var _rays: Array[RayCast3D] = []
var _model_wheels: Array[Node3D] = []
var _door_fl: Node3D = null
var _door_fr: Node3D = null
var _steer_wheel: Node3D = null
var _taillight_mats: Array[StandardMaterial3D] = []
var _headlight_mats: Array[StandardMaterial3D] = []
var _prev_compressions: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _drivetrain: VehicleDrivetrain = VehicleDrivetrain.new()
var _wheelbase: float = 2.52
var _half_track: float = 0.78

var _door_fl_target: float = 0.0
var _door_fr_target: float = 0.0
var _door_fl_cur: float = 0.0
var _door_fr_cur: float = 0.0
var _is_driven: bool = false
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


func _ready() -> void:
	if config == null:
		config = VehicleConfig.new()
	mass = config.mass_kg
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = config.center_of_mass
	linear_damp = 0.03
	angular_damp = 0.72
	_rays = [ray_fl, ray_fr, ray_rl, ray_rr]
	_wheelbase = maxf(absf(ray_fl.position.z - ray_rl.position.z), 1.8)
	_half_track = maxf(absf(ray_fr.position.x - ray_fl.position.x) * 0.5, 0.6)
	var max_ray_len: float = config.suspension_rest_dist + config.wheel_radius + 0.32
	for ray: RayCast3D in _rays:
		ray.target_position = Vector3(0.0, -max_ray_len, 0.0)
		ray.collision_mask = 1
		ray.exclude_parent = true
	_setup_hatch_visuals()
	if interactable != null:
		interactable.interacted.connect(_on_interacted)


func _setup_hatch_visuals() -> void:
	var hinges: Dictionary = {
		"Door_FL": Vector3(0.773, 0.816, -0.89),
		"Door_FR": Vector3(0.773, 0.816, 0.89),
		"Door_RL": Vector3(-0.307, 0.853, -0.913),
		"Door_RR": Vector3(-0.307, 0.853, 0.913),
	}
	for dname: String in hinges.keys():
		var dn: Node3D = car_model.find_child(dname, true, false) as Node3D
		if dn != null:
			dn.position = hinges[dname] as Vector3
	_door_fl = car_model.find_child("Door_FL", true, false) as Node3D
	_door_fr = car_model.find_child("Door_FR", true, false) as Node3D
	_steer_wheel = car_model.find_child("Steering_Wheel_Mesh", true, false) as Node3D

	var wheel_l: MeshInstance3D = car_model.find_child("Wheel_L_Mesh", true, false) as MeshInstance3D
	var wheel_r: MeshInstance3D = car_model.find_child("Wheel_R_Mesh", true, false) as MeshInstance3D
	if wheel_l != null:
		wheel_l.visible = false
	if wheel_r != null:
		wheel_r.visible = false
	for i: int in range(4):
		var src_w: MeshInstance3D = wheel_l if (i == 0 or i == 2) else wheel_r
		if src_w == null or src_w.mesh == null:
			continue
		var pivot: Node3D = Node3D.new()
		pivot.name = "WheelPivot_%d" % i
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "WheelMesh"
		mi.mesh = src_w.mesh
		mi.rotation.y = PI * 0.5
		pivot.add_child(mi)
		pivot.position = Vector3(_rays[i].position.x, config.wheel_radius, _rays[i].position.z)
		wheel_visuals_root.add_child(pivot)
		_model_wheels.append(pivot)

	var paint_override: StandardMaterial3D = StandardMaterial3D.new()
	paint_override.albedo_color = Color(0.11, 0.17, 0.25, 1.0)
	paint_override.metallic = 0.72
	paint_override.roughness = 0.20
	paint_override.clearcoat_enabled = true
	paint_override.clearcoat = 0.85
	paint_override.clearcoat_roughness = 0.08
	paint_override.cull_mode = BaseMaterial3D.CULL_DISABLED

	var glass_override: StandardMaterial3D = StandardMaterial3D.new()
	glass_override.albedo_color = Color(0.08, 0.12, 0.16, 0.28)
	glass_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_override.metallic = 0.32
	glass_override.roughness = 0.06
	glass_override.cull_mode = BaseMaterial3D.CULL_DISABLED

	var trim_override: StandardMaterial3D = StandardMaterial3D.new()
	trim_override.albedo_color = Color(0.14, 0.15, 0.17, 1.0)
	trim_override.roughness = 0.78
	trim_override.cull_mode = BaseMaterial3D.CULL_DISABLED

	var seat_override: StandardMaterial3D = StandardMaterial3D.new()
	seat_override.albedo_color = Color(0.18, 0.19, 0.21, 1.0)
	seat_override.roughness = 0.88
	seat_override.cull_mode = BaseMaterial3D.CULL_DISABLED

	var tail_mat: StandardMaterial3D = StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.75, 0.06, 0.05, 1.0)
	tail_mat.roughness = 0.25
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.10, 0.06, 1.0)
	tail_mat.emission_energy_multiplier = 0.5
	tail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_taillight_mats.append(tail_mat)

	var head_mat: StandardMaterial3D = StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.95, 0.96, 0.98, 1.0)
	head_mat.metallic = 0.4
	head_mat.roughness = 0.15
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.95, 0.82, 1.0)
	head_mat.emission_energy_multiplier = 0.3
	head_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_headlight_mats.append(head_mat)

	for node: Node in car_model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var m: Material = mi.mesh.surface_get_material(s)
			if m == null:
				continue
			var mn: String = m.resource_name.to_lower()
			if mn == "carpaint":
				mi.set_surface_override_material(s, paint_override)
			elif mn == "glass":
				mi.set_surface_override_material(s, glass_override)
			elif mn == "cream" or mn == "biege" or mn == "beige":
				mi.set_surface_override_material(s, trim_override)
			elif "seatstone" in mn:
				mi.set_surface_override_material(s, seat_override)
			elif "taillightred" in mn or "lightreflectorred" in mn:
				mi.set_surface_override_material(s, tail_mat)
			elif mn == "lightreflector":
				mi.set_surface_override_material(s, head_mat)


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


func get_body_roll_deg() -> float:
	var right_y: float = clampf(global_transform.basis.x.y, -1.0, 1.0)
	return rad_to_deg(asin(right_y))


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
		_door_fl.rotation.y = -_door_fl_cur * MAX_DOOR_ANGLE_RAD
	if _door_fr != null:
		_door_fr.rotation.y = _door_fr_cur * MAX_DOOR_ANGLE_RAD

	var raw_throttle: float = 0.0
	var raw_steer: float = 0.0
	var handbrake_active: bool = false
	if _is_driven:
		raw_throttle = Input.get_axis("move_back", "move_forward")
		raw_steer = Input.get_axis("move_right", "move_left")
		handbrake_active = Input.is_action_pressed("handbrake")
		if _has_touch_override:
			if absf(_touch_throttle) > 0.01:
				raw_throttle = _touch_throttle
			if absf(_touch_steer) > 0.01:
				raw_steer = _touch_steer
			handbrake_active = handbrake_active or _touch_handbrake
	else:
		handbrake_active = true

	# Progressive pedal smoothing & fast countersteer return-to-center.
	_smoothed_throttle = move_toward(_smoothed_throttle, raw_throttle, (4.0 if absf(raw_throttle) > 0.05 else 6.0) * delta)
	var steer_rate: float = 12.0 if (absf(raw_steer) < 0.05 or signf(raw_steer) != signf(_steer_input_sm)) else 4.6
	_steer_input_sm = move_toward(_steer_input_sm, raw_steer, steer_rate * delta)
	var nl_steer: float = signf(_steer_input_sm) * pow(absf(_steer_input_sm), 1.42)

	var forward_dir: Vector3 = -global_transform.basis.z
	var forward_speed: float = linear_velocity.dot(forward_dir)
	var torque_mul: float = _drivetrain.update(delta, forward_speed, _smoothed_throttle, _is_driven)
	var speed_decay: float = 1.0 / (1.0 + absf(forward_speed) * 0.052)
	_steer_angle = nl_steer * deg_to_rad(config.max_steer_deg) * clampf(speed_decay, config.high_speed_steer_factor, 1.0)
	_compute_ackermann_angles(_steer_angle)

	var compressions: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var rest_hit_dist: float = config.suspension_rest_dist + config.wheel_radius
	var wheel_mass_share: float = mass * 0.25
	var max_slip: float = 0.0
	var total_lat_force: float = 0.0
	var total_long_force: float = 0.0
	var grounded_wheels: int = 0

	for i: int in range(4):
		var ray: RayCast3D = _rays[i]
		var is_front: bool = i < 2
		var wheel_steer: float = (_steer_left_rad if i == 0 else _steer_right_rad) if is_front else 0.0
		ray.force_raycast_update()
		var visual_local_y: float = -config.suspension_rest_dist - 0.06

		if ray.is_colliding():
			grounded_wheels += 1
			var hit_point: Vector3 = ray.get_collision_point()
			var hit_dist: float = ray.global_position.distance_to(hit_point)
			var compression: float = clampf(rest_hit_dist - hit_dist, 0.0, 0.36)
			compressions[i] = compression
			visual_local_y = -(hit_dist - config.wheel_radius)
			var comp_vel: float = (compression - _prev_compressions[i]) / maxf(delta, 0.001)
			var spring_f: float = maxf(compression * config.spring_strength + comp_vel * config.spring_damper, 0.0)
			var up_dir: Vector3 = global_transform.basis.y
			var force_offset: Vector3 = hit_point - global_position
			apply_force(up_dir * spring_f, force_offset)

			var wheel_basis: Basis = global_transform.basis.rotated(up_dir, wheel_steer) if is_front else global_transform.basis
			var wheel_forward: Vector3 = -wheel_basis.z
			var wheel_right: Vector3 = wheel_basis.x
			var point_vel: Vector3 = linear_velocity + angular_velocity.cross(force_offset)
			var lat_vel: float = point_vel.dot(wheel_right)
			var grip: float = config.front_grip if is_front else (config.rear_handbrake_grip if handbrake_active else config.rear_grip)
			# Pacejka-inspired smooth saturation curve (progressive bite -> controlled slip without snap).
			var raw_lat: float = -lat_vel * wheel_mass_share * grip
			var lat_force: float = config.max_lateral_force * tanh(raw_lat / maxf(config.max_lateral_force, 1.0))
			apply_force(wheel_right * lat_force, force_offset)
			total_lat_force += lat_force

			if absf(forward_speed) > 4.0:
				max_slip = maxf(max_slip, maxf(absf(lat_vel) / maxf(absf(forward_speed), 5.0), 0.6 if (handbrake_active and not is_front) else 0.0))

			var long_f: float = _wheel_long_force(_smoothed_throttle, handbrake_active, is_front, point_vel.dot(wheel_forward), wheel_mass_share, torque_mul)
			apply_force(wheel_forward * long_f, force_offset)
			total_long_force += long_f

		_prev_compressions[i] = compressions[i]
		if i < _model_wheels.size():
			var pivot: Node3D = _model_wheels[i]
			pivot.position = Vector3(ray.position.x, ray.position.y + visual_local_y, ray.position.z)
			pivot.rotation.y = wheel_steer
			var wm: Node3D = pivot.get_child(0) as Node3D
			if wm != null:
				wm.rotation.z = -_wheel_spin

	if _steer_wheel != null:
		_steer_wheel.rotation.x = -_steer_angle * 2.5

	_apply_anti_roll(compressions, 0, 1)
	_apply_anti_roll(compressions, 2, 3)

	# Sprung-mass cornering roll & acceleration/braking pitch feel (balanced & natural, ~3-6 deg in corners).
	if grounded_wheels >= 2:
		var lat_accel: float = clampf(total_lat_force / maxf(mass, 1.0), -11.0, 11.0)
		var long_accel: float = clampf(total_long_force / maxf(mass, 1.0), -12.0, 9.0)
		apply_torque(forward_dir * (-lat_accel * mass * 0.65))
		apply_torque(global_transform.basis.x * (long_accel * mass * 0.28))

	_apply_upright_stability()

	var speed_sq: float = linear_velocity.length_squared()
	if speed_sq > 0.1:
		apply_central_force(-linear_velocity * sqrt(speed_sq) * config.aero_drag)

	_wheel_spin += (forward_speed / maxf(config.wheel_radius, 0.1)) * delta

	var braking: bool = _is_driven and (_smoothed_throttle < -0.1 or handbrake_active)
	for tm: StandardMaterial3D in _taillight_mats:
		tm.emission_energy_multiplier = 4.4 if braking else (0.75 if _is_driven else 0.25)
	for hm: StandardMaterial3D in _headlight_mats:
		hm.emission_energy_multiplier = 2.4 if _is_driven else 0.2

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
		# Turning left (+Y): left wheel is inner, right wheel is outer.
		_steer_left_rad = inner
		_steer_right_rad = outer
	else:
		# Turning right (-Y): right wheel is inner, left wheel is outer.
		_steer_left_rad = -outer
		_steer_right_rad = -inner


func enter_vehicle(_driver: Node3D) -> void:
	if _is_driven:
		return
	_is_driven = true
	_drivetrain.reset()
	_smoothed_throttle = 0.0
	_steer_input_sm = 0.0
	set_door_open(true, 0.0)
	set_door_open(false, 0.0)
	if interactable != null:
		interactable.interact_enabled = false
	if vehicle_camera != null:
		vehicle_camera.set_active(true)
	EventBus.vehicle_engine_start_sfx.emit()
	EventBus.player_entered_vehicle.emit(self)


func exit_vehicle() -> void:
	if not _is_driven:
		return
	_is_driven = false
	_touch_throttle = 0.0
	_touch_steer = 0.0
	_touch_handbrake = false
	_smoothed_throttle = 0.0
	_steer_input_sm = 0.0
	_has_touch_override = false
	# Gently bleed forward velocity on exit so player never steps out of a runaway car.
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
	var side: float = -1.0 if is_left else 1.0
	var outside_raw: Vector3 = to_global(Vector3(side * 1.42, 0.0, 0.34))
	var outside_grounded: Vector3 = _snap_to_ground(outside_raw)
	return {
		"is_left": is_left,
		"outside": outside_grounded,
		"sill": to_global(Vector3(side * 0.94, 0.10, 0.24)),
		"seat": to_global(Vector3(side * 0.36, 0.22, 0.12)),
		"driver_seat": to_global(Vector3(-0.36, 0.22, 0.12)),
		"handle": to_global(Vector3(side * 0.86, 0.0, -0.08)),
		"forward": (-global_transform.basis.z).normalized(),
		"inward": (global_transform.basis.x * (-side)).normalized(),
		"outward": (global_transform.basis.x * side).normalized(),
	}


## Returns an obstacle-free corner waypoint if the actor approaches from ahead of the hood or behind the trunk.
func get_approach_corner_if_needed(actor_pos: Vector3, is_left: bool) -> Dictionary:
	var local_actor: Vector3 = to_local(actor_pos)
	var side: float = -1.0 if is_left else 1.0
	if local_actor.z < -1.55 and absf(local_actor.x) < 1.25:
		return {"needed": true, "pos": _snap_to_ground(to_global(Vector3(side * 1.55, 0.0, -1.65)))}
	if local_actor.z > 1.75 and absf(local_actor.x) < 1.25:
		return {"needed": true, "pos": _snap_to_ground(to_global(Vector3(side * 1.55, 0.0, 1.80)))}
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
	var left_door: Vector3 = to_global(Vector3(-1.42, 0.0, 0.34))
	var right_door: Vector3 = to_global(Vector3(1.42, 0.0, 0.34))
	var use_left: bool = actor_pos.distance_squared_to(left_door) <= actor_pos.distance_squared_to(right_door)
	return {"is_left": use_left, "pos": left_door if use_left else right_door}


func get_nearest_door_position(actor_pos: Vector3) -> Vector3:
	return get_nearest_door_info(actor_pos)["pos"] as Vector3


func reset_to_transform(spawn_transform: Transform3D) -> void:
	global_transform = spawn_transform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_drivetrain.reset()
	_smoothed_throttle = 0.0
	_steer_input_sm = 0.0
	_steer_angle = 0.0
	_steer_left_rad = 0.0
	_steer_right_rad = 0.0
	_door_fl_target = 0.0
	_door_fr_target = 0.0
	_door_fl_cur = 0.0
	_door_fr_cur = 0.0
	_prev_compressions = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])


func is_driven() -> bool:
	return _is_driven


func _wheel_long_force(throttle: float, hb: bool, is_front: bool, w_spd: float, w_mass: float, torque_mul: float) -> float:
	if hb and not is_front:
		return clampf(-w_spd * w_mass * 8.2, -config.brake_force * 0.36, config.brake_force * 0.36)
	if hb and not _is_driven:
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


func _apply_anti_roll(comp: PackedFloat32Array, l: int, r: int) -> void:
	var diff: float = comp[l] - comp[r]
	if absf(diff) < 0.001:
		return
	var f: float = diff * config.anti_roll_strength
	var up: Vector3 = global_transform.basis.y
	if _rays[l].is_colliding():
		apply_force(up * f, _rays[l].global_position - global_position)
	if _rays[r].is_colliding():
		apply_force(-up * f, _rays[r].global_position - global_position)


func _apply_upright_stability() -> void:
	var up_dot: float = clampf(global_transform.basis.y.dot(Vector3.UP), -1.0, 1.0)
	if up_dot < 0.92:
		var tilt_axis: Vector3 = global_transform.basis.y.cross(Vector3.UP)
		apply_torque(tilt_axis * (1.0 - up_dot) * mass * 28.0)


func _on_interacted(actor: Node3D) -> void:
	if actor != null and actor.has_method("start_vehicle_entry"):
		actor.call("start_vehicle_entry", self)
	else:
		enter_vehicle(actor)
