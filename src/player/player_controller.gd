class_name PlayerController
extends CharacterBody3D
## Third-person character controller with camera-relative movement, coyote time,
## jump buffering, touch sprint override, and clean vehicle enter/exit state switching.

@export var walk_speed: float = 5.2
@export var sprint_speed: float = 8.8
@export var acceleration: float = 16.0
@export var air_acceleration: float = 6.0
@export var deceleration: float = 18.0
@export var turn_speed: float = 12.0
@export var jump_velocity: float = 6.8
@export var coyote_duration: float = 0.12
@export var jump_buffer_duration: float = 0.12

@onready var visual_root: Node3D = $VisualRoot
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var camera_pivot: ThirdPersonCamera = $CameraPivot
@onready var interaction_sensor: InteractionSensor = $InteractionSensor

var _gravity: float = 9.8
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _sprint_override: bool = false
var _in_vehicle: bool = false
var _walk_bob_phase: float = 0.0
var _base_visual_y: float = 0.0


func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_base_visual_y = visual_root.position.y
	GameManager.active_player = self
	EventBus.player_entered_vehicle.connect(_on_entered_vehicle)
	EventBus.player_exited_vehicle.connect(_on_exited_vehicle)


func _unhandled_input(event: InputEvent) -> void:
	if _in_vehicle:
		return
	if event.is_action_pressed("interact"):
		EventBus.interact_requested.emit()
	elif event.is_action_pressed("reset_scene"):
		EventBus.reset_requested.emit()


func _physics_process(delta: float) -> void:
	if _in_vehicle:
		return

	if is_on_floor():
		_coyote_timer = coyote_duration
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y -= _gravity * delta

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_duration
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0

	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis: Basis = camera_pivot.get_flat_yaw_basis()
	var move_dir: Vector3 = (cam_basis.x * input_vec.x + cam_basis.z * input_vec.y)
	move_dir.y = 0.0
	if move_dir.length_squared() > 1.0:
		move_dir = move_dir.normalized()

	var sprinting: bool = _sprint_override or Input.is_action_pressed("sprint")
	var target_speed: float = sprint_speed if sprinting else walk_speed
	var desired_hvel: Vector3 = move_dir * target_speed

	var current_hvel: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var rate: float = deceleration
	if move_dir.length_squared() > 0.001:
		rate = acceleration if is_on_floor() else air_acceleration
	var new_hvel: Vector3 = current_hvel.move_toward(desired_hvel, rate * delta)
	velocity.x = new_hvel.x
	velocity.z = new_hvel.z

	move_and_slide()
	_update_visuals(new_hvel, delta)


## Sets the touch HUD sprint toggle state.
func set_sprint_override(enabled: bool) -> void:
	_sprint_override = enabled


## Teleports the player cleanly to a world spawn transform.
func reset_to_transform(spawn_transform: Transform3D) -> void:
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	visual_root.position.y = _base_visual_y
	camera_pivot.set_yaw(spawn_transform.basis.get_euler().y)


## Returns true when the player is currently seated in a vehicle.
func is_in_vehicle() -> bool:
	return _in_vehicle


func _update_visuals(horizontal_velocity: Vector3, delta: float) -> void:
	var speed: float = horizontal_velocity.length()
	if speed > 0.25:
		var target_yaw: float = atan2(-horizontal_velocity.x, -horizontal_velocity.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, minf(turn_speed * delta, 1.0))
		if is_on_floor():
			_walk_bob_phase += delta * clampf(speed * 2.1, 6.0, 15.0)
			visual_root.position.y = _base_visual_y + absf(sin(_walk_bob_phase)) * 0.075
			visual_root.rotation.z = sin(_walk_bob_phase) * 0.04
		else:
			visual_root.position.y = lerpf(visual_root.position.y, _base_visual_y, 10.0 * delta)
			visual_root.rotation.z = lerpf(visual_root.rotation.z, 0.0, 10.0 * delta)
	else:
		visual_root.position.y = lerpf(visual_root.position.y, _base_visual_y, 12.0 * delta)
		visual_root.rotation.z = lerpf(visual_root.rotation.z, 0.0, 12.0 * delta)


func _on_entered_vehicle(_vehicle: Node3D) -> void:
	_in_vehicle = true
	_sprint_override = false
	velocity = Vector3.ZERO
	visible = false
	collision_shape.set_deferred("disabled", true)
	interaction_sensor.set_sensor_enabled(false)
	camera_pivot.set_active(false)


func _on_exited_vehicle(vehicle: Node3D) -> void:
	var exit_pos: Vector3 = vehicle.global_position + vehicle.global_transform.basis.x * -2.2 + Vector3.UP * 0.2
	if vehicle.has_method("get_exit_world_position"):
		exit_pos = vehicle.call("get_exit_world_position")
	global_position = exit_pos
	velocity = Vector3.ZERO
	_in_vehicle = false
	visible = true
	collision_shape.set_deferred("disabled", false)
	interaction_sensor.set_sensor_enabled(true)
	camera_pivot.set_yaw(vehicle.global_transform.basis.get_euler().y)
	camera_pivot.set_active(true)
