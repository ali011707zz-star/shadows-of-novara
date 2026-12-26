class_name RaycastVehicle
extends RigidBody3D
## Custom 4x RayCast3D vehicle with 5-speed automatic transmission, pedal smoothing,
## speed-sensitive steering, realistic stance, slip telemetry, and OVCS sedan visuals.

@export var config: VehicleConfig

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
var _steer_wheel: Node3D = null
var _taillight_mats: Array[StandardMaterial3D] = []
var _headlight_mats: Array[StandardMaterial3D] = []
var _prev_compressions: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _drivetrain: VehicleDrivetrain = VehicleDrivetrain.new()

var _is_driven: bool = false
var _steer_angle: float = 0.0
var _wheel_spin: float = 0.0
var _smoothed_throttle: float = 0.0
var _smoothed_steer: float = 0.0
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
	linear_damp = 0.04
	angular_damp = 0.72

	_rays = [ray_fl, ray_fr, ray_rl, ray_rr]
	var max_ray_len: float = config.suspension_rest_dist + config.wheel_radius + 0.30
	for ray: RayCast3D in _rays:
		ray.target_position = Vector3(0.0, -max_ray_len, 0.0)
		ray.collision_mask = 1
		ray.exclude_parent = true

	_setup_ovcs_visuals()
	if interactable != null:
		interactable.interacted.connect(_on_interacted)


func _setup_ovcs_visuals() -> void:
	var template_wheel: MeshInstance3D = car_model.find_child("Wheel", true, false) as MeshInstance3D
	_steer_wheel = car_model.find_child("Cockpit_Steer", true, false) as Node3D

	if template_wheel != null and template_wheel.mesh != null:
		template_wheel.visible = false
		var wheel_mesh: Mesh = template_wheel.mesh
		for i: int in range(4):
			var pivot: Node3D = Node3D.new()
			pivot.name = "WheelPivot_%d" % i
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.name = "WheelMesh"
			mi.mesh = wheel_mesh
			if i == 1 or i == 3:
				mi.rotation.y = PI
			pivot.add_child(mi)
			pivot.position = Vector3(_rays[i].position.x, config.wheel_radius, _rays[i].position.z)
			wheel_visuals_root.add_child(pivot)
			_model_wheels.append(pivot)

	var body_mi: MeshInstance3D = car_model.find_child("Body", true, false) as MeshInstance3D
	if body_mi != null and body_mi.mesh != null:
		for s: int in range(body_mi.mesh.get_surface_count()):
			var mat: Material = body_mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var sm: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				var mname: String = sm.resource_name.to_lower()
				if "glass_-_red" in mname:
					sm.emission_enabled = true
					sm.emission = Color(1.0, 0.1, 0.06, 1.0)
					sm.emission_energy_multiplier = 0.5
					_taillight_mats.append(sm)
				elif "headlight" in mname:
					sm.emission_enabled = true
					sm.emission = Color(1.0, 0.96, 0.84, 1.0)
					sm.emission_energy_multiplier = 0.4
					_headlight_mats.append(sm)
				elif "car_paint" in mname:
					sm.metallic = 0.72
					sm.roughness = 0.22
					sm.clearcoat_enabled = true
					sm.clearcoat = 0.85
					sm.clearcoat_roughness = 0.08
				body_mi.set_surface_override_material(s, sm)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_driven:
		return
	if event.is_action_pressed("interact"):
		exit_vehicle()
	elif event.is_action_pressed("reset_scene"):
		EventBus.reset_requested.emit()


func _physics_process(delta: float) -> void:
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

	# Smooth pedals & steering so touch buttons behave like real analog controls.
	_smoothed_throttle = move_toward(_smoothed_throttle, raw_throttle, (4.8 if absf(raw_throttle) > 0.05 else 6.5) * delta)
	_smoothed_steer = move_toward(_smoothed_steer, raw_steer, (3.8 if absf(raw_steer) > 0.05 else 5.2) * delta)

	var forward_dir: Vector3 = -global_transform.basis.z
	var forward_speed: float = linear_velocity.dot(forward_dir)
	var torque_mul: float = _drivetrain.update(delta, forward_speed, _smoothed_throttle, _is_driven)
	var speed_ratio: float = clampf(absf(forward_speed) / maxf(config.max_speed_kmh / 3.6, 1.0), 0.0, 1.0)
	var steer_limit_rad: float = deg_to_rad(config.max_steer_deg) * lerpf(1.0, config.high_speed_steer_factor, sqrt(speed_ratio))
	_steer_angle = lerpf(_steer_angle, _smoothed_steer * steer_limit_rad, minf(config.steer_response * delta, 1.0))

	var compressions: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var rest_hit_dist: float = config.suspension_rest_dist + config.wheel_radius
	var wheel_mass_share: float = mass * 0.25
	var max_slip: float = 0.0

	for i: int in range(4):
		var ray: RayCast3D = _rays[i]
		var is_front: bool = i < 2
		ray.force_raycast_update()

		var visual_local_y: float = -config.suspension_rest_dist - 0.06
		if ray.is_colliding():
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

			var wheel_basis: Basis = global_transform.basis
			if is_front:
				wheel_basis = wheel_basis.rotated(up_dir, _steer_angle)
			var wheel_forward: Vector3 = -wheel_basis.z
			var wheel_right: Vector3 = wheel_basis.x
			var point_vel: Vector3 = linear_velocity + angular_velocity.cross(force_offset)

			var lat_vel: float = point_vel.dot(wheel_right)
			var grip: float = config.front_grip if is_front else (config.rear_handbrake_grip if handbrake_active else config.rear_grip)
			var lat_force_mag: float = clampf(-lat_vel * wheel_mass_share * grip, -config.max_lateral_force, config.max_lateral_force)
			apply_force(wheel_right * lat_force_mag, force_offset)

			if absf(forward_speed) > 4.0:
				var slip: float = absf(lat_vel) / maxf(absf(forward_speed), 5.0)
				if handbrake_active and not is_front:
					slip = maxf(slip, 0.65)
				max_slip = maxf(max_slip, slip)

			var long_f: float = _wheel_long_force(_smoothed_throttle, handbrake_active, is_front, point_vel.dot(wheel_forward), wheel_mass_share, torque_mul)
			apply_force(wheel_forward * long_f, force_offset)

		_prev_compressions[i] = compressions[i]
		if i < _model_wheels.size():
			var pivot: Node3D = _model_wheels[i]
			pivot.position = Vector3(ray.position.x, ray.position.y + visual_local_y, ray.position.z)
			pivot.rotation.y = _steer_angle if is_front else 0.0
			var wm: Node3D = pivot.get_child(0) as Node3D
			if wm != null:
				wm.rotation.x = _wheel_spin if (i == 1 or i == 3) else -_wheel_spin

	if _steer_wheel != null:
		_steer_wheel.rotation.z = -_steer_angle * 2.4

	_apply_anti_roll(compressions, 0, 1)
	_apply_anti_roll(compressions, 2, 3)

	var speed_sq: float = linear_velocity.length_squared()
	if speed_sq > 0.1:
		apply_central_force(-linear_velocity * sqrt(speed_sq) * config.aero_drag)

	_wheel_spin += (forward_speed / maxf(config.wheel_radius, 0.1)) * delta

	var braking: bool = _is_driven and (_smoothed_throttle < -0.1 or handbrake_active)
	for tm: StandardMaterial3D in _taillight_mats:
		tm.emission_energy_multiplier = 4.2 if braking else (0.75 if _is_driven else 0.25)
	for hm: StandardMaterial3D in _headlight_mats:
		hm.emission_energy_multiplier = 2.4 if _is_driven else 0.2

	if _is_driven:
		EventBus.vehicle_drivetrain_updated.emit(_drivetrain.rpm_norm, _drivetrain.gear, clampf(max_slip, 0.0, 1.0))
		EventBus.vehicle_telemetry_updated.emit(absf(forward_speed) * 3.6, forward_speed < -0.5, handbrake_active)


## Activates player driving mode on this vehicle (called after entry animation or directly).
func enter_vehicle(_driver: Node3D) -> void:
	if _is_driven:
		return
	_is_driven = true
	_drivetrain.reset()
	_smoothed_throttle = 0.0
	_smoothed_steer = 0.0
	if interactable != null:
		interactable.interact_enabled = false
	if vehicle_camera != null:
		vehicle_camera.set_active(true)
	EventBus.vehicle_door_sfx.emit()
	EventBus.vehicle_engine_start_sfx.emit()
	EventBus.player_entered_vehicle.emit(self)


## Exits driving mode and returns control to the player.
func exit_vehicle() -> void:
	if not _is_driven:
		return
	_is_driven = false
	_touch_throttle = 0.0
	_touch_steer = 0.0
	_touch_handbrake = false
	_smoothed_throttle = 0.0
	_smoothed_steer = 0.0
	_has_touch_override = false
	if interactable != null:
		interactable.interact_enabled = true
	if vehicle_camera != null:
		vehicle_camera.set_active(false)
	EventBus.vehicle_door_sfx.emit()
	EventBus.player_exited_vehicle.emit(self)


## Sets mobile DrivingHUD touch inputs (throttle [-1..1], steer [-1..1], handbrake).
func set_touch_controls(throttle: float, steer: float, handbrake: bool) -> void:
	_touch_throttle = clampf(throttle, -1.0, 1.0)
	_touch_steer = clampf(steer, -1.0, 1.0)
	_touch_handbrake = handbrake
	_has_touch_override = true


## Computes a safe world exit point outside either door.
func get_exit_world_position() -> Vector3:
	var candidates: Array[Vector3] = [exit_left.global_position, exit_right.global_position, global_position + Vector3.UP * 2.2]
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for pos: Vector3 in candidates:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9, pos + Vector3.UP * 0.6, 1)
		q.exclude = [get_rid()]
		if space_state.intersect_ray(q).is_empty():
			return pos
	return global_position + Vector3.UP * 2.3


## Returns driver door world stand position for smooth entry walk-up.
func get_driver_door_position() -> Vector3:
	return to_global(Vector3(-1.48, 0.0, 0.16))


## Returns the closer door stand position (driver or passenger), strictly outside the body.
func get_nearest_door_position(actor_pos: Vector3) -> Vector3:
	var left_door: Vector3 = to_global(Vector3(-1.48, 0.0, 0.16))
	var right_door: Vector3 = to_global(Vector3(1.48, 0.0, 0.16))
	return left_door if actor_pos.distance_squared_to(left_door) <= actor_pos.distance_squared_to(right_door) else right_door


func reset_to_transform(spawn_transform: Transform3D) -> void:
	global_transform = spawn_transform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_drivetrain.reset()
	_smoothed_throttle = 0.0
	_smoothed_steer = 0.0
	_prev_compressions = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])


func is_driven() -> bool:
	return _is_driven


func _wheel_long_force(throttle: float, hb: bool, is_front: bool, w_spd: float, w_mass: float, torque_mul: float) -> float:
	if hb and not is_front:
		return clampf(-w_spd * w_mass * 8.5, -config.brake_force * 0.35, config.brake_force * 0.35)
	if hb and not _is_driven:
		return clampf(-w_spd * w_mass * 6.5, -config.brake_force * 0.22, config.brake_force * 0.22)
	var max_fwd: float = config.max_speed_kmh / 3.6
	var max_rev: float = config.max_reverse_kmh / 3.6
	if throttle > 0.01:
		if w_spd < -0.5:
			return config.brake_force * 0.30 * throttle
		if w_spd < max_fwd:
			return config.engine_force * 0.25 * throttle * torque_mul
	elif throttle < -0.01:
		if w_spd > 0.5:
			return config.brake_force * 0.30 * throttle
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


func _on_interacted(actor: Node3D) -> void:
	if actor != null and actor.has_method("start_vehicle_entry"):
		actor.call("start_vehicle_entry", self)
	else:
		enter_vehicle(actor)
