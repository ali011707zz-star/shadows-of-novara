class_name PlayerController
extends CharacterBody3D
## Third-person character controller with:
## - Brisk responsive Walk (2.28 m/s) & athletic Sprint (4.65 m/s) with stride-matched cadence
## - Exact animation-event footsteps (on_anim_footstep at DEF-foot.L/R lowest Y)
## - Measured roof-clearance Bezier car entry/exit aligned to novara_hatch.glb door & steering wheel.

enum ActionState {
	ON_FOOT = 0,
	ENTERING_CAR = 1,
	IN_VEHICLE = 2,
	EXITING_CAR = 3,
}

@export var walk_speed: float = 2.28
@export var sprint_speed: float = 4.65
@export var acceleration: float = 10.5
@export var air_acceleration: float = 4.6
@export var deceleration: float = 12.5
@export var turn_speed: float = 9.5
@export var jump_velocity: float = 4.95
@export var custom_gravity: float = 13.8
@export var coyote_duration: float = 0.12
@export var jump_buffer_duration: float = 0.12

@onready var visual_root: Node3D = $VisualRoot
@onready var char_model: Node3D = $VisualRoot/CharacterModel
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var camera_pivot: ThirdPersonCamera = $CameraPivot
@onready var interaction_sensor: InteractionSensor = $InteractionSensor

var _anim_player: AnimationPlayer = null
var _foot_ik: NovaraFootIK = null
var _current_anim: String = ""
var _state: ActionState = ActionState.ON_FOOT
var _coyote_timer: float = 0.0
var _air_grace_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _jump_launch_timer: float = 0.0
var _land_timer: float = 0.0
var _was_on_floor: bool = true
var _sprint_override: bool = false
var _health: float = 100.0
var _max_health: float = 100.0
var _regen_delay: float = 0.0
var _impact_stun_timer: float = 0.0
var _impact_knockdown_timer: float = 0.0
var _impact_count: int = 0
var _last_impact_tier: String = "none"
var _veh_impact_cooldowns: Dictionary = {}
var _target_car: Node3D = null
var _entry_door_pos: Vector3 = Vector3.ZERO
var _entry_corner_pos: Vector3 = Vector3.ZERO
var _entry_has_corner: bool = false
var _entry_is_left: bool = true
var _door_wp: Dictionary = {}
var _trans_phase: int = 0
var _trans_timer: float = 0.0


func _ready() -> void:
	floor_snap_length = 0.25
	GameManager.active_player = self
	_setup_character_animations()
	EventBus.player_entered_vehicle.connect(_on_entered_vehicle)
	EventBus.player_exited_vehicle.connect(_on_exited_vehicle)


## Invoked directly by UalRetargeter TYPE_METHOD tracks at exact foot-plant frames.
func on_anim_footstep() -> void:
	if _state == ActionState.ON_FOOT and is_on_floor():
		var hspeed: float = Vector2(velocity.x, velocity.z).length()
		if hspeed > 0.45:
			EventBus.player_footstep_sfx.emit(hspeed > 3.4)


func _unhandled_input(event: InputEvent) -> void:
	if _state != ActionState.ON_FOOT:
		return
	if event.is_action_pressed("interact"):
		EventBus.interact_requested.emit()
	elif event.is_action_pressed("reset_scene"):
		EventBus.reset_requested.emit()


func _physics_process(delta: float) -> void:
	if _foot_ik != null:
		_foot_ik.active = (_state == ActionState.ON_FOOT)
	match _state:
		ActionState.IN_VEHICLE:
			_tick_in_vehicle()
			return
		ActionState.ENTERING_CAR:
			_tick_entering_car(delta)
			return
		ActionState.EXITING_CAR:
			_tick_exiting_car(delta)
			return

	var on_floor: bool = is_on_floor()
	if on_floor:
		if not _was_on_floor and _air_grace_timer > 0.14:
			_land_timer = 0.18
		_air_grace_timer = 0.0
		_coyote_timer = coyote_duration
	else:
		_air_grace_timer += delta
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y -= custom_gravity * delta
	_was_on_floor = on_floor
	_land_timer = maxf(_land_timer - delta, 0.0)
	_jump_launch_timer = maxf(_jump_launch_timer - delta, 0.0)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_duration
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_land_timer = 0.0
		_jump_launch_timer = 0.24
		_play_animation("jump_start", 0.08, 1.45)

	_tick_impact_and_health(delta)

	var current_hvel: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var new_hvel: Vector3 = current_hvel
	if _impact_knockdown_timer > 0.0 or _impact_stun_timer > 0.0:
		var drag_rate: float = 11.5 if on_floor else 2.2
		new_hvel = current_hvel.move_toward(Vector3.ZERO, drag_rate * delta)
	else:
		var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var cam_basis: Basis = camera_pivot.get_flat_yaw_basis()
		var move_dir: Vector3 = cam_basis.x * input_vec.x + cam_basis.z * input_vec.y
		move_dir.y = 0.0
		var analog_mag: float = minf(move_dir.length(), 1.0)
		if move_dir.length_squared() > 1.0:
			move_dir = move_dir.normalized()

		var sprinting: bool = _sprint_override or Input.is_action_pressed("sprint")
		var target_speed: float = (sprint_speed if sprinting else walk_speed) * analog_mag
		var desired_hvel: Vector3 = move_dir.normalized() * target_speed if move_dir.length_squared() > 0.0001 else Vector3.ZERO
		var rate: float = (acceleration if on_floor else air_acceleration) if desired_hvel.length_squared() > 0.001 else deceleration
		new_hvel = current_hvel.move_toward(desired_hvel, rate * delta)
	velocity.x = new_hvel.x
	velocity.z = new_hvel.z
	move_and_slide()
	_resolve_vehicle_slide_collisions()
	if _impact_knockdown_timer > 0.0:
		var kd_tilt: float = clampf(_impact_knockdown_timer / 0.75, 0.0, 1.0) * deg_to_rad(-62.0)
		visual_root.rotation.x = lerpf(visual_root.rotation.x, kd_tilt, minf(12.0 * delta, 1.0))
		visual_root.position.y = lerpf(visual_root.position.y, -0.32 * clampf(_impact_knockdown_timer / 0.75, 0.0, 1.0), minf(12.0 * delta, 1.0))
		_play_animation("jump_land", 0.08, 0.65)
	elif _impact_stun_timer > 0.0:
		visual_root.rotation.x = lerpf(visual_root.rotation.x, deg_to_rad(-18.0), minf(12.0 * delta, 1.0))
		visual_root.position.y = lerpf(visual_root.position.y, 0.0, minf(10.0 * delta, 1.0))
		_play_animation("jump_land", 0.08, 1.05)
	else:
		visual_root.position.y = lerpf(visual_root.position.y, 0.0, minf(12.0 * delta, 1.0))
		_update_visuals_and_animation(new_hvel, delta, on_floor)


func start_vehicle_entry(vehicle: Node3D) -> void:
	if _state != ActionState.ON_FOOT or vehicle == null:
		return
	_target_car = vehicle
	if vehicle.has_method("stop_ai_for_boarding"):
		vehicle.call("stop_ai_for_boarding")
	if vehicle.has_method("get_nearest_door_info"):
		var info: Dictionary = vehicle.call("get_nearest_door_info", global_position)
		_entry_is_left = bool(info["is_left"])
		_entry_door_pos = info["pos"] as Vector3
	else:
		_entry_is_left = true
		_entry_door_pos = vehicle.global_position + vehicle.global_transform.basis.x * -1.26
	if vehicle.has_method("get_door_waypoints"):
		_door_wp = vehicle.call("get_door_waypoints", _entry_is_left)
		_entry_door_pos = _door_wp["outside"] as Vector3
	else:
		_door_wp = {}
	_entry_has_corner = false
	if vehicle.has_method("get_approach_corner_if_needed"):
		var corner: Dictionary = vehicle.call("get_approach_corner_if_needed", global_position, _entry_is_left)
		_entry_has_corner = bool(corner.get("needed", false))
		_entry_corner_pos = corner.get("pos", global_position) as Vector3
	_state = ActionState.ENTERING_CAR
	_trans_phase = 0
	_trans_timer = 0.0
	_sprint_override = false
	velocity = Vector3.ZERO
	visual_root.position = Vector3.ZERO
	visual_root.rotation.x = 0.0
	interaction_sensor.set_sensor_enabled(false)
	collision_shape.set_deferred("disabled", true)


func _tick_in_vehicle() -> void:
	if _target_car == null:
		_abort_vehicle_transition()
		return
	var wp: Dictionary = _target_car.call("get_door_waypoints", true)
	var seat_pos: Vector3 = wp["driver_seat"] as Vector3
	var sp: Dictionary = _target_car.call("get_seat_profile") if _target_car.has_method("get_seat_profile") else {}
	var r_scale: float = float(sp.get("rider_scale", 1.0))
	var seat_rot_deg: Vector3 = sp.get("seat_rot_deg", Vector3.ZERO) as Vector3
	var lean_sync: float = float(sp.get("lean_sync", 0.0))
	var bike_lean: float = 0.0
	var bike_pitch: float = 0.0
	if lean_sync > 0.01 and _target_car.has_method("get_rider_lean_rad"):
		bike_lean = float(_target_car.call("get_rider_lean_rad")) * lean_sync
		bike_pitch = float(_target_car.call("get_rider_pitch_rad")) * lean_sync
	# Rotate rider cleanly around motorcycle roll/pitch pivot so pelvis stays locked ON the saddle during lean!
	var rider_basis: Basis = _target_car.global_transform.basis
	if absf(bike_lean) > 0.001 or absf(bike_pitch) > 0.001:
		rider_basis = rider_basis * Basis.from_euler(Vector3(bike_pitch, 0.0, bike_lean))
	global_transform = Transform3D(rider_basis, seat_pos)
	visual_root.position = Vector3.ZERO
	visual_root.scale = Vector3.ONE * r_scale
	# Apply per-model torso tuck/recline & subtle steering lean into handlebars
	var steer_n: float = float(_target_car.call("get_steer_normalized")) if _target_car.has_method("get_steer_normalized") else 0.0
	visual_root.rotation = Vector3(
		deg_to_rad(seat_rot_deg.x),
		deg_to_rad(seat_rot_deg.y) + steer_n * (0.14 if lean_sync > 0.5 else 0.0),
		deg_to_rad(seat_rot_deg.z)
	)
	var show_driver: bool = true
	if _target_car.has_method("should_show_driver"):
		show_driver = bool(_target_car.call("should_show_driver"))
	elif _target_car.has_method("has_visible_interior"):
		show_driver = bool(_target_car.call("has_visible_interior"))
	visible = show_driver
	_play_animation("driving", 0.14, 1.0)


func _tick_entering_car(delta: float) -> void:
	if _target_car == null:
		_abort_vehicle_transition()
		return
	if _target_car.has_method("get_door_waypoints"):
		_door_wp = _target_car.call("get_door_waypoints", _entry_is_left)
	_trans_timer += delta
	var outside_pos: Vector3 = _door_wp.get("outside", _entry_door_pos) as Vector3
	var sill_pos: Vector3 = _door_wp.get("sill", _entry_door_pos) as Vector3
	var seat_pos: Vector3 = _door_wp.get("seat", _target_car.global_position) as Vector3
	var driver_seat_pos: Vector3 = _door_wp.get("driver_seat", seat_pos) as Vector3
	var inward_dir: Vector3 = _door_wp.get("inward", (_target_car.global_position - global_position).normalized()) as Vector3
	var fwd_dir: Vector3 = _door_wp.get("forward", -_target_car.global_transform.basis.z) as Vector3
	var inward_yaw: float = atan2(-inward_dir.x, -inward_dir.z)
	var fwd_yaw: float = atan2(-fwd_dir.x, -fwd_dir.z)

	if _trans_phase == 0:
		# Phase 0: Walk cleanly around fender (if needed) to open-door threshold (z=+0.04).
		var walk_target: Vector3 = _entry_corner_pos if _entry_has_corner else outside_pos
		var to_pt: Vector3 = Vector3(walk_target.x - global_position.x, 0.0, walk_target.z - global_position.z)
		var dist: float = to_pt.length()
		if dist > 0.14 and _trans_timer < 1.25:
			var step_dir: Vector3 = to_pt / dist
			global_position += step_dir * minf(dist, 2.40 * delta)
			global_position.y = lerpf(global_position.y, walk_target.y, minf(10.0 * delta, 1.0))
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-step_dir.x, -step_dir.z), minf(12.0 * delta, 1.0))
			_play_animation("ual_walk", 0.12, 1.55)
		elif _entry_has_corner:
			_entry_has_corner = false
		else:
			_trans_phase = 1
			_trans_timer = 0.0
			global_position = outside_pos
			visual_root.rotation.y = inward_yaw
			var is_moto_e: bool = _target_car.has_method("is_motorcycle") and bool(_target_car.call("is_motorcycle"))
			if not is_moto_e:
				if _target_car.has_method("set_door_open"):
					_target_car.call("set_door_open", _entry_is_left, 1.0)
				EventBus.vehicle_door_open_sfx.emit()
				_play_animation("car_enter", 0.10, 0.95)
			else:
				_play_animation("driving", 0.14, 1.0)
	elif _trans_phase == 1:
		# Phase 1: Stay outside roofline while hinged door swings wide & player begins crouching (0.28s).
		global_position = outside_pos
		var u1: float = clampf(_trans_timer / 0.28, 0.0, 1.0)
		visual_root.position.y = lerpf(0.0, -0.14, u1 * u1)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, inward_yaw, minf(14.0 * delta, 1.0))
		if _trans_timer >= 0.28:
			_trans_phase = 2
			_trans_timer = 0.0
			_play_animation("car_enter", 0.06, 1.45)
	elif _trans_phase == 2:
		# Phase 2: Quadratic Bezier outside->sill->seat while ducking strictly below 1.63m roofline!
		var u: float = clampf(_trans_timer / 0.66, 0.0, 1.0)
		var s: float = u * u * (3.0 - 2.0 * u)
		var inv_s: float = 1.0 - s
		global_position = (inv_s * inv_s) * outside_pos + (2.0 * inv_s * s) * sill_pos + (s * s) * seat_pos
		# Cars duck beneath roofline; motorcycles swing smoothly over the saddle!
		var is_moto_m: bool = _target_car.has_method("is_motorcycle") and bool(_target_car.call("is_motorcycle"))
		visual_root.position.y = (0.14 * sin(s * PI)) if is_moto_m else (-0.22 * sin(clampf(s * 0.85 + 0.15, 0.0, 1.0) * PI))
		visual_root.rotation.y = lerp_angle(inward_yaw, fwd_yaw, clampf((s - 0.15) / 0.85, 0.0, 1.0))
		if _trans_timer >= 0.66:
			_trans_phase = 3
			_trans_timer = 0.0
			visual_root.position = Vector3.ZERO
			visual_root.rotation.x = 0.0
			_play_animation("driving", 0.14, 1.0)
			if _target_car.has_method("set_door_open"):
				_target_car.call("set_door_open", _entry_is_left, 0.0)
			EventBus.vehicle_door_close_sfx.emit()
	elif _trans_phase == 3:
		# Phase 3: Seated on cushion with hands on wheel while door closes (slides across if entered right door).
		var slide_dur: float = 0.24 if not _entry_is_left else 0.10
		var su: float = clampf(_trans_timer / slide_dur, 0.0, 1.0)
		var ss: float = su * su * (3.0 - 2.0 * su)
		global_transform = Transform3D(_target_car.global_transform.basis, seat_pos.lerp(driver_seat_pos, ss))
		visual_root.position = Vector3.ZERO
		visual_root.rotation = Vector3.ZERO
		if _trans_timer >= 0.28:
			var car: Node3D = _target_car
			if car.has_method("enter_vehicle"):
				car.call("enter_vehicle", self)


func _tick_exiting_car(delta: float) -> void:
	if _target_car == null:
		_abort_vehicle_transition()
		return
	if _target_car.has_method("get_door_waypoints"):
		_door_wp = _target_car.call("get_door_waypoints", _entry_is_left)
	_trans_timer += delta
	var outside_pos: Vector3 = _door_wp.get("outside", global_position) as Vector3
	var sill_pos: Vector3 = _door_wp.get("sill", global_position) as Vector3
	var seat_pos: Vector3 = _door_wp.get("seat", global_position) as Vector3
	var fwd_dir: Vector3 = _door_wp.get("forward", -_target_car.global_transform.basis.z) as Vector3
	var out_dir: Vector3 = _door_wp.get("outward", -_target_car.global_transform.basis.x) as Vector3
	var fwd_yaw: float = atan2(-fwd_dir.x, -fwd_dir.z)
	var out_yaw: float = atan2(-out_dir.x, -out_dir.z)
	global_transform.basis = Basis.IDENTITY

	if _trans_phase == 0:
		# Phase 0: Seated cleanly inside cabin while hinged door opens wide (0.22s).
		global_position = seat_pos
		visual_root.position = Vector3.ZERO
		visual_root.rotation.y = lerp_angle(fwd_yaw, out_yaw, clampf(_trans_timer / 0.22, 0.0, 1.0) * 0.28)
		if _trans_timer >= 0.22:
			_trans_phase = 1
			_trans_timer = 0.0
	elif _trans_phase == 1:
		# Phase 1: Duck smoothly below doorframe along Bezier seat->sill->outside onto asphalt (0.58s).
		var u: float = clampf(_trans_timer / 0.58, 0.0, 1.0)
		var s: float = u * u * (3.0 - 2.0 * u)
		var inv_s: float = 1.0 - s
		global_position = (inv_s * inv_s) * seat_pos + (2.0 * inv_s * s) * sill_pos + (s * s) * outside_pos
		visual_root.position.y = -0.20 * sin(s * PI)
		visual_root.rotation.y = lerp_angle(fwd_yaw, out_yaw, 0.28 + s * 0.72)
		if _trans_timer >= 0.58:
			_trans_phase = 2
			_trans_timer = 0.0
			global_position = outside_pos
			visual_root.position = Vector3.ZERO
			visual_root.rotation.x = 0.0
			if _target_car.has_method("set_door_open"):
				_target_car.call("set_door_open", _entry_is_left, 0.0)
			EventBus.vehicle_door_close_sfx.emit()
			_play_animation("idle", 0.14, 1.0)
	elif _trans_phase == 2:
		var move_input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if _trans_timer >= 0.22 or move_input.length_squared() > 0.04:
			_target_car = null
			_door_wp = {}
			_state = ActionState.ON_FOOT
			global_transform.basis = Basis.IDENTITY
			visual_root.position = Vector3.ZERO
			visual_root.rotation.x = 0.0
			collision_shape.set_deferred("disabled", false)
			interaction_sensor.set_sensor_enabled(true)
			if move_input.length_squared() <= 0.04:
				_play_animation("idle", 0.16, 1.0)


func _abort_vehicle_transition() -> void:
	_state = ActionState.ON_FOOT
	_target_car = null
	_door_wp = {}
	_entry_has_corner = false
	visible = true
	visual_root.position = Vector3.ZERO
	visual_root.rotation = Vector3.ZERO
	visual_root.scale = Vector3.ONE
	collision_shape.set_deferred("disabled", false)
	interaction_sensor.set_sensor_enabled(true)
	camera_pivot.set_active(true)
	_play_animation("idle", 0.15, 1.0)


func set_sprint_override(active: bool) -> void:
	_sprint_override = active


func is_sprinting() -> bool:
	return _sprint_override or Input.is_action_pressed("sprint")


func is_transitioning_vehicle() -> bool:
	return _state == ActionState.ENTERING_CAR or _state == ActionState.EXITING_CAR


func reset_to_transform(spawn_transform: Transform3D) -> void:
	_state = ActionState.ON_FOOT
	_target_car = null
	_door_wp = {}
	_entry_has_corner = false
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	_coyote_timer = 0.0
	_air_grace_timer = 0.0
	_jump_buffer_timer = 0.0
	_jump_launch_timer = 0.0
	_land_timer = 0.0
	_health = _max_health
	_impact_stun_timer = 0.0
	_impact_knockdown_timer = 0.0
	_veh_impact_cooldowns.clear()
	visible = true
	collision_shape.set_deferred("disabled", false)
	interaction_sensor.set_sensor_enabled(true)
	visual_root.position = Vector3.ZERO
	visual_root.rotation = Vector3.ZERO
	visual_root.scale = Vector3.ONE
	camera_pivot.set_yaw(spawn_transform.basis.get_euler().y)
	camera_pivot.set_active(true)
	_play_animation("idle", 0.1, 1.0)


func is_in_vehicle() -> bool:
	return _state == ActionState.IN_VEHICLE


func get_current_animation() -> String:
	return _current_anim


func get_foot_ik() -> NovaraFootIK:
	return _foot_ik

func _find_player_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c: Node in node.get_children():
		var f: Skeleton3D = _find_player_skeleton(c)
		if f != null:
			return f
	return null

func _setup_character_animations() -> void:
	_anim_player = RocketboxAnimator.setup_avatar(char_model)
	var skel: Skeleton3D = _find_player_skeleton(char_model)
	if skel != null:
		_foot_ik = NovaraFootIK.new()
		_foot_ik.name = "PlayerNovaraFootIK"
		_foot_ik.active = true
		skel.add_child(_foot_ik)
	_play_animation("idle", 0.0, 1.0)


func _update_visuals_and_animation(horizontal_velocity: Vector3, delta: float, on_floor: bool) -> void:
	var speed: float = horizontal_velocity.length()
	if speed > 0.16:
		var target_yaw: float = atan2(-horizontal_velocity.x, -horizontal_velocity.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, minf(turn_speed * delta, 1.0))
	visual_root.rotation.x = lerpf(visual_root.rotation.x, 0.0, minf(10.0 * delta, 1.0))

	if not on_floor and (_jump_launch_timer > 0.0 or _air_grace_timer > 0.12):
		if _jump_launch_timer > 0.0 and velocity.y > 0.75:
			_play_animation("jump_start", 0.08, 1.35)
		else:
			_play_animation("jump_air", 0.15, 1.0)
	elif _land_timer > 0.0 and speed < 2.8:
		_play_animation("jump_land", 0.07, 1.75)
	elif speed > 3.55:
		_play_animation("sprint", 0.16, clampf(speed / 3.95, 0.90, 1.25))
	elif speed > 2.48:
		_play_animation("jog", 0.16, clampf(speed / 2.95, 0.84, 1.22))
	elif speed > 0.14:
		_play_animation("ual_walk", 0.18, clampf(speed / 1.38, 0.80, 1.72))
	else:
		_play_animation("idle", 0.20, 1.0)


func _play_animation(anim_name: String, blend: float, speed_scale: float) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name:
		_anim_player.speed_scale = speed_scale
		return
	_current_anim = anim_name
	_anim_player.speed_scale = speed_scale
	_anim_player.play(anim_name, blend)


func _on_entered_vehicle(vehicle: Node3D) -> void:
	_state = ActionState.IN_VEHICLE
	_target_car = vehicle
	_sprint_override = false
	velocity = Vector3.ZERO
	var show_driver: bool = true
	if vehicle != null and vehicle.has_method("should_show_driver"):
		show_driver = bool(vehicle.call("should_show_driver"))
	elif vehicle != null and vehicle.has_method("has_visible_interior"):
		show_driver = bool(vehicle.call("has_visible_interior"))
	visible = show_driver
	visual_root.position = Vector3.ZERO
	visual_root.rotation = Vector3.ZERO
	collision_shape.set_deferred("disabled", true)
	interaction_sensor.set_sensor_enabled(false)
	camera_pivot.set_active(false)
	_play_animation("driving", 0.12, 1.0)


func _on_exited_vehicle(vehicle: Node3D) -> void:
	_target_car = vehicle
	if vehicle.has_method("get_exit_door_info"):
		_door_wp = vehicle.call("get_exit_door_info")
		_entry_is_left = bool(_door_wp["is_left"])
	else:
		_door_wp = {}
		_entry_is_left = true
	var seat_pos: Vector3 = _door_wp.get("seat", vehicle.global_position + vehicle.global_transform.basis.x * -0.36) as Vector3
	global_transform = Transform3D(Basis.IDENTITY, seat_pos)
	velocity = Vector3.ZERO
	_state = ActionState.EXITING_CAR
	_trans_phase = 0
	_trans_timer = 0.0
	visible = true
	visual_root.position = Vector3.ZERO
	visual_root.rotation = Vector3.ZERO
	visual_root.scale = Vector3.ONE
	var is_moto_x: bool = vehicle.has_method("is_motorcycle") and bool(vehicle.call("is_motorcycle"))
	if not is_moto_x and vehicle.has_method("set_door_open"):
		vehicle.call("set_door_open", _entry_is_left, 1.0)
	if not is_moto_x:
		EventBus.vehicle_door_open_sfx.emit()
	var fwd_dir: Vector3 = _door_wp.get("forward", -vehicle.global_transform.basis.z) as Vector3
	visual_root.rotation.y = atan2(-fwd_dir.x, -fwd_dir.z)
	camera_pivot.set_yaw(vehicle.global_transform.basis.get_euler().y)
	camera_pivot.set_active(true)
	_play_animation("car_exit", 0.04, 1.38)


func _tick_impact_and_health(delta: float) -> void:
	if _impact_stun_timer > 0.0:
		_impact_stun_timer = maxf(_impact_stun_timer - delta, 0.0)
	if _impact_knockdown_timer > 0.0:
		_impact_knockdown_timer = maxf(_impact_knockdown_timer - delta, 0.0)
	if _regen_delay > 0.0:
		_regen_delay = maxf(_regen_delay - delta, 0.0)
	elif _health < _max_health:
		var prev_hp_i: int = int(round(_health))
		_health = minf(_health + 4.5 * delta, _max_health)
		if int(round(_health)) != prev_hp_i or _health >= _max_health:
			EventBus.player_health_changed.emit(_health, _max_health)
	if not _veh_impact_cooldowns.is_empty():
		var expired: Array = []
		for k: Variant in _veh_impact_cooldowns.keys():
			var rem: float = float(_veh_impact_cooldowns[k]) - delta
			if rem <= 0.0:
				expired.append(k)
			else:
				_veh_impact_cooldowns[k] = rem
		for ek: Variant in expired:
			_veh_impact_cooldowns.erase(ek)

func _resolve_vehicle_slide_collisions() -> void:
	var n_cols: int = get_slide_collision_count()
	for i: int in range(n_cols):
		var col: KinematicCollision3D = get_slide_collision(i)
		var collider: Object = col.get_collider()
		if collider is RigidBody3D and collider.has_method("get_health"):
			var rb: RigidBody3D = collider as RigidBody3D
			var spd: float = rb.linear_velocity.length()
			if spd >= 1.2:
				var nrm: Vector3 = col.get_normal()
				nrm.y = 0.0
				nrm = nrm.normalized() if nrm.length_squared() > 0.01 else (global_position - rb.global_position).normalized()
				apply_vehicle_impact(rb, rb.linear_velocity, nrm)

## Applies deduplicated, velocity-scaled vehicle-to-player impact (light / stagger / knockdown).
## Returns true if an impact was processed (false if within 0.5s cooldown or invalid state).
func apply_vehicle_impact(vehicle: Node3D, impact_vel: Vector3, push_normal: Vector3) -> bool:
	if _state != ActionState.ON_FOOT or vehicle == null or not is_instance_valid(vehicle):
		return false
	var vid: int = vehicle.get_instance_id()
	if _veh_impact_cooldowns.has(vid):
		return false
	var rel_vel: Vector3 = impact_vel - velocity
	rel_vel.y = 0.0
	var impact_spd: float = maxf(impact_vel.length(), rel_vel.length())
	if impact_spd < 1.2:
		return false

	_veh_impact_cooldowns[vid] = 0.50
	_impact_count += 1
	var dir: Vector3 = Vector3(push_normal.x, 0.0, push_normal.z)
	if dir.length_squared() < 0.001:
		dir = (global_position - vehicle.global_position)
		dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.RIGHT

	var push_spd: float = 0.0
	var up_hop: float = 0.0
	var dmg: float = 0.0
	if impact_spd < 4.8:
		_last_impact_tier = "light"
		push_spd = clampf(3.4 + impact_spd * 0.45, 3.6, 5.4)
		_impact_stun_timer = maxf(_impact_stun_timer, 0.22)
		dmg = 3.0
	elif impact_spd < 10.5:
		_last_impact_tier = "stagger"
		push_spd = clampf(5.8 + impact_spd * 0.34, 6.4, 9.2)
		up_hop = 1.65
		_impact_stun_timer = maxf(_impact_stun_timer, 0.58)
		dmg = 14.0
	else:
		_last_impact_tier = "knockdown"
		push_spd = clampf(8.5 + impact_spd * 0.28, 9.5, 13.0)
		up_hop = 2.45
		_impact_knockdown_timer = maxf(_impact_knockdown_timer, 1.25)
		_impact_stun_timer = maxf(_impact_stun_timer, 1.25)
		dmg = 28.0

	global_position += dir * 0.42
	velocity.x = dir.x * push_spd
	velocity.z = dir.z * push_spd
	if up_hop > 0.0 and is_on_floor():
		velocity.y = up_hop

	_health = maxf(_health - dmg, 0.0)
	_regen_delay = 5.5
	EventBus.player_health_changed.emit(_health, _max_health)
	EventBus.player_vehicle_impact.emit(_last_impact_tier, impact_spd)

	if _health <= 0.0:
		_health = _max_health
		EventBus.player_health_changed.emit(_health, _max_health)
		EventBus.notification_toast.emit("تعرضت لحادث قوي — تم إسعافك واستعادة عافيتك!", Color(0.95, 0.36, 0.30))
	return true

func get_health() -> float:
	return _health

func get_max_health() -> float:
	return _max_health

func get_impact_count() -> int:
	return _impact_count

func get_last_impact_tier() -> String:
	return _last_impact_tier

func is_impact_recovering() -> bool:
	return _impact_stun_timer > 0.0 or _impact_knockdown_timer > 0.0
