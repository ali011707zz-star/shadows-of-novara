class_name ThirdPersonCamera
extends Node3D
## Multi-touch and mouse orbit camera pivot using SpringArm3D for wall collision avoidance.
## Reserves the right side of the screen for touch dragging so VirtualJoystick stays isolated.

@export var touch_sensitivity: float = 0.0062
@export var mouse_sensitivity: float = 0.004
@export var min_pitch_deg: float = -32.0
@export var max_pitch_deg: float = 52.0
@export var look_zone_start_ratio: float = 0.50

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var _yaw: float = 0.0
var _pitch: float = deg_to_rad(-18.0)
var _look_finger_index: int = -1
var _mouse_dragging: bool = false
var active: bool = true


func _ready() -> void:
	_apply_rotation()
	set_active(active)


## Activates or deactivates camera ownership and touch tracking.
func set_active(enabled: bool) -> void:
	active = enabled
	_look_finger_index = -1
	_mouse_dragging = false
	if camera != null:
		camera.current = enabled


## Returns the flat horizontal camera basis projected onto the XZ plane.
func get_flat_yaw_basis() -> Basis:
	return Basis(Vector3.UP, _yaw)


## Sets camera yaw in radians (used when exiting a vehicle or resetting).
func set_yaw(yaw_rad: float) -> void:
	_yaw = yaw_rad
	_apply_rotation()


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return

	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		var viewport_width: float = maxf(get_viewport().get_visible_rect().size.x, 1.0)
		if touch.pressed:
			if _look_finger_index == -1 and touch.position.x >= viewport_width * look_zone_start_ratio:
				_look_finger_index = touch.index
		elif touch.index == _look_finger_index:
			_look_finger_index = -1
		return

	if event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _look_finger_index:
			_apply_look_delta(drag.relative * touch_sensitivity)
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_dragging = mb.pressed
		return

	if event is InputEventMouseMotion and _mouse_dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_apply_look_delta(mm.relative * mouse_sensitivity)


func _apply_look_delta(delta: Vector2) -> void:
	_yaw -= delta.x
	_pitch = clampf(_pitch - delta.y, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	_apply_rotation()


func _apply_rotation() -> void:
	rotation = Vector3(_pitch, _yaw, 0.0)
