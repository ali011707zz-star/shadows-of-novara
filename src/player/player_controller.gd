class_name PlayerController
extends CharacterBody3D
## Third-person character controller driving a Rocketbox adult male (MIT) with:
## - Native Rocketbox MoCap (idle/walk) + retargeted Quaternius UAL1 (sprint/jog/jump/car_enter/car_exit)
## - Grounded human jump physics (jump_start -> jump_air -> jump_land)
## - Smooth multi-stage vehicle enter/exit transition instead of instant teleport.

enum ActionState {
	ON_FOOT = 0,
	ENTERING_CAR = 1,
	IN_VEHICLE = 2,
	EXITING_CAR = 3,
}

@export var walk_speed: float = 3.5
@export var sprint_speed: float = 6.9
@export var acceleration: float = 16.0
@export var air_acceleration: float = 5.5
@export var deceleration: float = 18.0
@export var turn_speed: float = 11.5
@export var jump_velocity: float = 5.5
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
var _jump_buffer_timer: float = 0.0
var _land_timer: float = 0.0
var _was_on_floor: bool = true
var _sprint_override: bool = false

var _target_car: Node3D = null
var _trans_phase: int = 0
var _trans_timer: float = 0.0


func _ready() -> void:
	GameManager.active_player = self
	_setup_character_animations()
	EventBus.player_entered_vehicle.connect(_on_entered_vehicle)
	EventBus.player_exited_vehicle.connect(_on_exited_vehicle)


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
	if on_floor and not _was_on_floor:
		_land_timer = 0.24
	_was_on_floor = on_floor
	_land_timer = maxf(_land_timer - delta, 0.0)

	if on_floor:
		_coyote_timer = coyote_duration
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y -= custom_gravity * delta

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_duration
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_land_timer = 0.0
		_play_animation("jump_start", 0.08, 1.55)

	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis: Basis = camera_pivot.get_flat_yaw_basis()
	var move_dir: Vector3 = cam_basis.x * input_vec.x + cam_basis.z * input_vec.y
	move_dir.y = 0.0
	var analog_mag: float = minf(move_dir.length(), 1.0)
	if move_dir.length_squared() > 1.0:
		move_dir = move_dir.normalized()

	var sprinting: bool = _sprint_override or Input.is_action_pressed("sprint")
	var target_speed: float = (sprint_speed if sprinting else walk_speed) * maxf(analog_mag, 0.0)
	var desired_hvel: Vector3 = move_dir.normalized() * target_speed if move_dir.length_squared() > 0.0001 else Vector3.ZERO

	var current_hvel: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var rate: float = deceleration
	if desired_hvel.length_squared() > 0.001:
		rate = acceleration if on_floor else air_acceleration
	var new_hvel: Vector3 = current_hvel.move_toward(desired_hvel, rate * delta)
	velocity.x = new_hvel.x
	velocity.z = new_hvel.z

	move_and_slide()
	_update_visuals_and_animation(new_hvel, delta, on_floor)


## Smoothly walks the player to the driver door and plays Sitting_Enter before driving.
func start_vehicle_entry(vehicle: Node3D) -> void:
	if _state != ActionState.ON_FOOT or vehicle == null:
		return
	_target_car = vehicle
	_state = ActionState.ENTERING_CAR
	_trans_phase = 0
	_trans_timer = 0.0
	_sprint_override = false
	velocity = Vector3.ZERO
	interaction_sensor.set_sensor_enabled(false)
	collision_shape.set_deferred("disabled", true)


func _tick_entering_car(delta: float) -> void:
	if _target_car == null:
		_abort_vehicle_transition()
		return
	_trans_timer += delta
	var door_pos: Vector3 = _target_car.global_position + _target_car.global_transform.basis.x * -1.42
	if _target_car.has_method("get_driver_door_position"):
		door_pos = _target_car.call("get_driver_door_position")
	door_pos.y = global_position.y

	if _trans_phase == 0:
		var to_door: Vector3 = door_pos - global_position
		to_door.y = 0.0
		var dist: float = to_door.length()
		if dist > 0.16 and _trans_timer < 0.75:
			var step_dir: Vector3 = to_door / dist
			global_position += step_dir * minf(dist, 4.4 * delta)
			var move_yaw: float = atan2(-step_dir.x, -step_dir.z)
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, move_yaw, minf(14.0 * delta, 1.0))
			_play_animation("walk", 0.1, 1.4)
		else:
			_trans_phase = 1
			_trans_timer = 0.0
			# Face inward toward driver seat (+X in car space).
			var seat_dir: Vector3 = _target_car.global_transform.basis.x
			visual_root.rotation.y = atan2(-seat_dir.x, -seat_dir.z)
			_play_animation("car_enter", 0.1, 1.65)
	elif _trans_phase == 1:
		var seat_target: Vector3 = _target_car.global_position + _target_car.global_transform.basis.x * -0.55 + _target_car.global_transform.basis.z * -0.05
		global_position = global_position.lerp(Vector3(seat_target.x, _target_car.global_position.y + 0.12, seat_target.z), minf(3.6 * delta, 1.0))
		if _trans_timer >= 0.62:
			var car: Node3D = _target_car
			_target_car = null
			if car.has_method("enter_vehicle"):
				car.call("enter_vehicle", self)


func _tick_exiting_car(delta: float) -> void:
	_trans_timer += delta
	if _trans_timer >= 0.56:
		_state = ActionState.ON_FOOT
		collision_shape.set_deferred("disabled", false)
		interaction_sensor.set_sensor_enabled(true)
		_play_animation("idle", 0.15, 1.0)


func _abort_vehicle_transition() -> void:
	_state = ActionState.ON_FOOT
	_target_car = null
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
	_jump_buffer_timer = 0.0
	_land_timer = 0.0
	visible = true
	collision_shape.set_deferred("disabled", false)
	interaction_sensor.set_sensor_enabled(true)
	visual_root.rotation.x = 0.0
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
	if speed > 0.22:
		var target_yaw: float = atan2(-horizontal_velocity.x, -horizontal_velocity.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, minf(turn_speed * delta, 1.0))

	var target_lean: float = -0.06 if (on_floor and speed > 4.9) else 0.0
	visual_root.rotation.x = lerpf(visual_root.rotation.x, target_lean, minf(9.0 * delta, 1.0))

	if not on_floor:
		if velocity.y > 1.2 and _current_anim != "jump_start":
			_play_animation("jump_start", 0.08, 1.5)
		elif velocity.y <= 1.2:
			_play_animation("jump_air", 0.14, 1.0)
	elif _land_timer > 0.0 and speed < 1.2:
		_play_animation("jump_land", 0.08, 1.8)
	elif speed > 5.0:
		_play_animation("sprint", 0.14, clampf(speed / 6.3, 0.92, 1.18))
	elif speed > 3.8:
		_play_animation("jog", 0.14, clampf(speed / 4.4, 0.9, 1.2))
	elif speed > 0.25:
		_play_animation("walk", 0.16, clampf(speed / 2.8, 0.85, 1.35))
	else:
		_play_animation("idle", 0.2, 1.0)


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
	collision_shape.set_deferred("disabled", true)
	interaction_sensor.set_sensor_enabled(false)
	camera_pivot.set_active(false)


func _on_exited_vehicle(vehicle: Node3D) -> void:
	var exit_pos: Vector3 = vehicle.global_position + vehicle.global_transform.basis.x * -2.35 + Vector3.UP * 0.15
	if vehicle.has_method("get_exit_world_position"):
		exit_pos = vehicle.call("get_exit_world_position")
	global_position = exit_pos
	velocity = Vector3.ZERO
	_state = ActionState.EXITING_CAR
	_trans_timer = 0.0
	visible = true
	var out_dir: Vector3 = -vehicle.global_transform.basis.x
	visual_root.rotation.y = atan2(-out_dir.x, -out_dir.z)
	camera_pivot.set_yaw(vehicle.global_transform.basis.get_euler().y)
	camera_pivot.set_active(true)
	_play_animation("car_exit", 0.05, 1.65)
