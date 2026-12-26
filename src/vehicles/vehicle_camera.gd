class_name VehicleCamera
extends Node3D
## Decoupled chase camera for vehicles. Uses top_level to stay level over bumps.

@export var follow_height: float = 1.75
@export var follow_distance: float = 5.8
@export var base_fov: float = 68.0
@export var max_fov: float = 82.0
@export var position_smooth: float = 15.0
@export var yaw_smooth: float = 6.2
@export var pitch_deg: float = -13.0

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var _target_vehicle: RigidBody3D = null
var _current_yaw: float = 0.0
var active: bool = false


func _ready() -> void:
	top_level = true
	spring_arm.spring_length = follow_distance
	_target_vehicle = get_parent() as RigidBody3D
	if _target_vehicle != null:
		_current_yaw = _target_vehicle.global_transform.basis.get_euler().y
		global_position = _target_vehicle.global_position + Vector3.UP * follow_height
	set_active(false)


## Enables or disables chase camera ownership.
func set_active(enabled: bool) -> void:
	active = enabled
	if camera != null:
		camera.current = enabled
	if enabled and _target_vehicle != null:
		_current_yaw = _target_vehicle.global_transform.basis.get_euler().y
		global_position = _target_vehicle.global_position + Vector3.UP * follow_height
		rotation = Vector3(deg_to_rad(pitch_deg), _current_yaw, 0.0)


func _physics_process(delta: float) -> void:
	if _target_vehicle == null:
		return

	var target_pos: Vector3 = _target_vehicle.global_position + Vector3.UP * follow_height
	global_position = global_position.lerp(target_pos, minf(position_smooth * delta, 1.0))

	var forward_xz: Vector3 = -_target_vehicle.global_transform.basis.z
	forward_xz.y = 0.0
	if forward_xz.length_squared() > 0.001:
		var target_yaw: float = atan2(-forward_xz.x, -forward_xz.z)
		_current_yaw = lerp_angle(_current_yaw, target_yaw, minf(yaw_smooth * delta, 1.0))

	rotation = Vector3(deg_to_rad(pitch_deg), _current_yaw, 0.0)

	if active and camera != null:
		var speed_kmh: float = _target_vehicle.linear_velocity.length() * 3.6
		var target_fov: float = lerpf(base_fov, max_fov, clampf(speed_kmh / 110.0, 0.0, 1.0))
		camera.fov = lerpf(camera.fov, target_fov, minf(6.0 * delta, 1.0))
