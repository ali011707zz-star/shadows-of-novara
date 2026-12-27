class_name VehicleCamera
extends Node3D
## Decoupled chase camera for vehicles with free touch/mouse orbit,
## cornering look-ahead yaw lead, and gentle auto-recenter while moving.

@export var follow_height: float = 1.72
@export var follow_distance: float = 5.65
@export var base_fov: float = 68.0
@export var max_fov: float = 83.0
@export var position_smooth: float = 14.5
@export var yaw_smooth: float = 5.8
@export var pitch_deg: float = -11.5
@export var max_turn_lead_deg: float = 6.5
@export var touch_sensitivity: float = 0.0058
@export var mouse_sensitivity: float = 0.004
@export var min_pitch_deg: float = -40.0
@export var max_pitch_deg: float = 10.0
@export var recenter_delay: float = 1.8

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var _target_vehicle: RigidBody3D = null
var _current_yaw: float = 0.0
var _turn_lead_yaw: float = 0.0
var _user_yaw_offset: float = 0.0
var _user_pitch: float = deg_to_rad(-11.5)
var _idle_orbit_timer: float = 99.0
var _look_finger_index: int = -1
var _mouse_dragging: bool = false
var active: bool = false


func _ready() -> void:
	top_level = true
	spring_arm.spring_length = follow_distance
	_user_pitch = deg_to_rad(pitch_deg)
	_target_vehicle = get_parent() as RigidBody3D
	if _target_vehicle != null:
		_current_yaw = _target_vehicle.global_transform.basis.get_euler().y
		global_position = _target_vehicle.global_position + Vector3.UP * follow_height
	set_active(false)


func set_active(enabled: bool) -> void:
	active = enabled
	_look_finger_index = -1
	_mouse_dragging = false
	_user_yaw_offset = 0.0
	_turn_lead_yaw = 0.0
	_user_pitch = deg_to_rad(pitch_deg)
	_idle_orbit_timer = 99.0
	if camera != null:
		camera.current = enabled
	if enabled and _target_vehicle != null:
		_current_yaw = _target_vehicle.global_transform.basis.get_euler().y
		global_position = _target_vehicle.global_position + Vector3.UP * follow_height
		rotation = Vector3(_user_pitch, _current_yaw, 0.0)


func get_user_yaw_offset() -> float:
	return _user_yaw_offset


func apply_look_delta(delta: Vector2) -> void:
	_user_yaw_offset -= delta.x
	_user_pitch = clampf(_user_pitch - delta.y, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	_idle_orbit_timer = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			if _look_finger_index == -1:
				_look_finger_index = touch.index
				_idle_orbit_timer = 0.0
		elif touch.index == _look_finger_index:
			_look_finger_index = -1
		return
	if event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _look_finger_index:
			apply_look_delta(drag.relative * touch_sensitivity)
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_dragging = mb.pressed
			if mb.pressed:
				_idle_orbit_timer = 0.0
		return
	if event is InputEventMouseMotion and _mouse_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		apply_look_delta(mm.relative * mouse_sensitivity)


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

	var speed_kmh: float = _target_vehicle.linear_velocity.length() * 3.6
	var steer_norm: float = 0.0
	if _target_vehicle.has_method("get_steer_normalized"):
		steer_norm = float(_target_vehicle.call("get_steer_normalized"))
	var speed_blend: float = clampf((speed_kmh - 6.0) / 36.0, 0.0, 1.0)
	var desired_lead: float = steer_norm * deg_to_rad(max_turn_lead_deg) * speed_blend
	_turn_lead_yaw = lerpf(_turn_lead_yaw, desired_lead, minf(4.5 * delta, 1.0))

	if _look_finger_index == -1 and not _mouse_dragging:
		_idle_orbit_timer += delta
		if _idle_orbit_timer > recenter_delay and speed_kmh > 8.0:
			_user_yaw_offset = lerp_angle(_user_yaw_offset, 0.0, minf(2.2 * delta, 1.0))
			_user_pitch = lerpf(_user_pitch, deg_to_rad(pitch_deg), minf(1.8 * delta, 1.0))

	rotation = Vector3(_user_pitch, _current_yaw + _turn_lead_yaw + _user_yaw_offset, 0.0)

	if active and camera != null:
		var target_fov: float = lerpf(base_fov, max_fov, clampf(speed_kmh / 125.0, 0.0, 1.0))
		camera.fov = lerpf(camera.fov, target_fov, minf(6.0 * delta, 1.0))
