class_name PlayerController
extends CharacterBody3D
## Third-person character controller with:
## - Stride-matched natural UAL1 Walk / Jog / Sprint (1:1 grip on asphalt, ZERO foot skating!)
## - Exact animation-event footsteps (on_anim_footstep called at DEF-foot.L/R lowest Y)
## - Grounded human jump physics & real hinged car door open -> enter -> close / open -> exit -> close.

enum ActionState {
	ON_FOOT = 0,
	ENTERING_CAR = 1,
	IN_VEHICLE = 2,
	EXITING_CAR = 3,
}

# Tuned directly to measured UAL1 natural stride speeds (Walk=1.04, Jog=2.51, Sprint=3.28 m/s).
@export var walk_speed: float = 1.48
@export var sprint_speed: float = 4.55
@export var acceleration: float = 9.0
@export var air_acceleration: float = 4.2
@export var deceleration: float = 11.5
@export var turn_speed: float = 8.8
@export var jump_velocity: float = 4.9
@export var custom_gravity: float = 13.8
@export var coyote_duration: float = 0.12
@export var jump_buffer_duration: float = 0.12

@onready var visual_root: Node3D = $VisualRoot
@onready var char_model: Node3D = $VisualRoot/CharacterModel
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var camera_pivot: ThirdPersonCamera = $CameraPivot
@onready var interaction_sensor: InteractionSensor = $InteractionSensor

var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _state: ActionState = ActionState.ON_FOOT
var _coyote_timer: float = 0.0
var _air_grace_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _jump_launch_timer: float = 0.0
var _land_timer: float = 0.0
var _was_on_floor: bool = true
var _sprint_override: bool = false

var _target_car: Node3D = null
var _entry_door_pos: Vector3 = Vector3.ZERO
var _entry_is_left: bool = true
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
			EventBus.player_footstep_sfx.emit(hspeed > 3.2)


func _unhandled_input(event: InputEvent) -> void:
	if _state != ActionState.ON_FOOT:
		return
	if event.is_action_pressed("interact"):
		EventBus.interact_requested.emit()
	elif event.is_action_pressed("reset_scene"):
		EventBus.reset_requested.emit()


func _physics_process(delta: float) -> void:
	match _state:
		ActionState.IN_VEHICLE:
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
			_land_timer = 0.20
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
		_play_animation("jump_start", 0.08, 1.55)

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
	var current_hvel: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var rate: float = (acceleration if on_floor else air_acceleration) if desired_hvel.length_squared() > 0.001 else deceleration
	var new_hvel: Vector3 = current_hvel.move_toward(desired_hvel, rate * delta)
	velocity.x = new_hvel.x
	velocity.z = new_hvel.z

	move_and_slide()
	_update_visuals_and_animation(new_hvel, delta, on_floor)


## Walks to nearest door -> swings real hinged door open -> steps in -> closes door -> starts engine.
func start_vehicle_entry(vehicle: Node3D) -> void:
	if _state != ActionState.ON_FOOT or vehicle == null:
		return
	_target_car = vehicle
	if vehicle.has_method("get_nearest_door_info"):
		var info: Dictionary = vehicle.call("get_nearest_door_info", global_position)
		_entry_is_left = bool(info["is_left"])
		_entry_door_pos = info["pos"] as Vector3
	else:
		_entry_is_left = true
		_entry_door_pos = vehicle.global_position + vehicle.global_transform.basis.x * -1.55
	_state = ActionState.ENTERING_CAR
	_trans_phase = 0
	_trans_timer = 0.0
	_sprint_override = false
	velocity = Vector3.ZERO
	visual_root.position = Vector3.ZERO
	interaction_sensor.set_sensor_enabled(false)
	collision_shape.set_deferred("disabled", true)


func _tick_entering_car(delta: float) -> void:
	if _target_car == null:
		_abort_vehicle_transition()
		return
	_trans_timer += delta
	var door_pos: Vector3 = Vector3(_entry_door_pos.x, global_position.y, _entry_door_pos.z)

	if _trans_phase == 0:
		# Phase 0: Walk to the outside door handle.
		var to_door: Vector3 = door_pos - global_position
		to_door.y = 0.0
		var dist: float = to_door.length()
		if dist > 0.14 and _trans_timer < 0.85:
			var step_dir: Vector3 = to_door / dist
			global_position += step_dir * minf(dist, 2.6 * delta)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-step_dir.x, -step_dir.z), minf(12.0 * delta, 1.0))
			_play_animation("ual_walk", 0.14, 1.35)
		else:
			_trans_phase = 1
			_trans_timer = 0.0
			var to_car: Vector3 = _target_car.global_position - global_position
			to_car.y = 0.0
			if to_car.length_squared() > 0.001:
				visual_root.rotation.y = atan2(-to_car.x, -to_car.z)
			if _target_car.has_method("set_door_open"):
				_target_car.call("set_door_open", _entry_is_left, 1.0)
			EventBus.vehicle_door_open_sfx.emit()
			_play_animation("idle", 0.12, 1.0)
	elif _trans_phase == 1:
		# Phase 1: Wait smoothly as real car door swings open (0.34s).
		if _trans_timer >= 0.34:
			_trans_phase = 2
			_trans_timer = 0.0
			_play_animation("car_enter", 0.10, 1.55)
	elif _trans_phase == 2:
		# Phase 2: Step cleanly into the open doorframe (staying outside roof!).
		if _trans_timer >= 0.42:
			_trans_phase = 3
			_trans_timer = 0.0
			visible = false
			if _target_car.has_method("set_door_open"):
				_target_car.call("set_door_open", _entry_is_left, 0.0)
			EventBus.vehicle_door_close_sfx.emit()
	elif _trans_phase == 3:
		# Phase 3: Door swings shut -> hand control over & crank engine!
		if _trans_timer >= 0.28:
			var car: Node3D = _target_car
			_target_car = null
			if car.has_method("enter_vehicle"):
				car.call("enter_vehicle", self)


func _tick_exiting_car(delta: float) -> void:
	_trans_timer += delta
	if _trans_phase == 0 and _trans_timer >= 0.26:
		_trans_phase = 1
		_trans_timer = 0.0
		if _target_car != null and _target_car.has_method("set_door_open"):
			_target_car.call("set_door_open", true, 0.0)
		EventBus.vehicle_door_close_sfx.emit()
	elif _trans_phase == 1 and _trans_timer >= 0.28:
		_target_car = null
		_state = ActionState.ON_FOOT
		collision_shape.set_deferred("disabled", false)
		interaction_sensor.set_sensor_enabled(true)
		_play_animation("idle", 0.18, 1.0)


func _abort_vehicle_transition() -> void:
	_state = ActionState.ON_FOOT
	_target_car = null
	visual_root.position = Vector3.ZERO
	collision_shape.set_deferred("disabled", false)
	interaction_sensor.set_sensor_enabled(true)
	_play_animation("idle", 0.1, 1.0)


func set_sprint_override(enabled: bool) -> void:
	_sprint_override = enabled


func is_sprinting() -> bool:
	return _sprint_override or Input.is_action_pressed("sprint")


func is_transitioning_vehicle() -> bool:
	return _state == ActionState.ENTERING_CAR or _state == ActionState.EXITING_CAR


func reset_to_transform(spawn_transform: Transform3D) -> void:
	_state = ActionState.ON_FOOT
	_target_car = null
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	_coyote_timer = 0.0
	_air_grace_timer = 0.0
	_jump_buffer_timer = 0.0
	_jump_launch_timer = 0.0
	_land_timer = 0.0
	visible = true
	collision_shape.set_deferred("disabled", false)
	interaction_sensor.set_sensor_enabled(true)
	visual_root.position = Vector3.ZERO
	visual_root.rotation = Vector3.ZERO
	camera_pivot.set_yaw(spawn_transform.basis.get_euler().y)
	camera_pivot.set_active(true)
	_play_animation("idle", 0.1, 1.0)


func is_in_vehicle() -> bool:
	return _state == ActionState.IN_VEHICLE


func get_current_animation() -> String:
	return _current_anim


func _setup_character_animations() -> void:
	_anim_player = RocketboxAnimator.setup_avatar(char_model)
	_play_animation("idle", 0.0, 1.0)


func _update_visuals_and_animation(horizontal_velocity: Vector3, delta: float, on_floor: bool) -> void:
	var speed: float = horizontal_velocity.length()
	if speed > 0.16:
		var target_yaw: float = atan2(-horizontal_velocity.x, -horizontal_velocity.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, minf(turn_speed * delta, 1.0))

	var target_lean: float = -0.04 if (on_floor and speed > 3.2) else 0.0
	visual_root.rotation.x = lerpf(visual_root.rotation.x, target_lean, minf(8.0 * delta, 1.0))

	if not on_floor and (_jump_launch_timer > 0.0 or _air_grace_timer > 0.12):
		if _jump_launch_timer > 0.0 and velocity.y > 0.8:
			_play_animation("jump_start", 0.08, 1.5)
		else:
			_play_animation("jump_air", 0.16, 1.0)
	elif _land_timer > 0.0 and speed < 1.1:
		_play_animation("jump_land", 0.08, 1.65)
	elif speed > 3.25:
		_play_animation("sprint", 0.16, clampf(speed / 3.28, 0.90, 1.48))
	elif speed > 2.05:
		_play_animation("jog", 0.16, clampf(speed / 2.51, 0.82, 1.32))
	elif speed > 0.14:
		_play_animation("ual_walk", 0.20, clampf(speed / 1.04, 0.72, 1.48))
	else:
		_play_animation("idle", 0.22, 1.0)


func _play_animation(anim_name: String, blend: float, speed_scale: float) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name:
		_anim_player.speed_scale = speed_scale
		return
	_current_anim = anim_name
	_anim_player.speed_scale = speed_scale
	_anim_player.play(anim_name, blend)


func _on_entered_vehicle(_vehicle: Node3D) -> void:
	_state = ActionState.IN_VEHICLE
	_sprint_override = false
	velocity = Vector3.ZERO
	visible = false
	visual_root.position = Vector3.ZERO
	collision_shape.set_deferred("disabled", true)
	interaction_sensor.set_sensor_enabled(false)
	camera_pivot.set_active(false)


func _on_exited_vehicle(vehicle: Node3D) -> void:
	_target_car = vehicle
	var exit_pos: Vector3 = vehicle.global_position + vehicle.global_transform.basis.x * -2.15 + Vector3.UP * 0.05
	if vehicle.has_method("get_exit_world_position"):
		exit_pos = vehicle.call("get_exit_world_position")
	global_position = exit_pos
	velocity = Vector3.ZERO
	_state = ActionState.EXITING_CAR
	_trans_phase = 0
	_trans_timer = 0.0
	visible = true
	visual_root.position = Vector3.ZERO
	if vehicle.has_method("set_door_open"):
		vehicle.call("set_door_open", true, 1.0)
	EventBus.vehicle_door_open_sfx.emit()
	var to_away: Vector3 = global_position - vehicle.global_position
	to_away.y = 0.0
	if to_away.length_squared() > 0.001:
		visual_root.rotation.y = atan2(-to_away.x, -to_away.z)
	camera_pivot.set_yaw(vehicle.global_transform.basis.get_euler().y)
	camera_pivot.set_active(true)
	_play_animation("car_exit", 0.06, 1.65)
	if _anim_player != null and _anim_player.has_animation("car_exit"):
		_anim_player.seek(0.32, true)
