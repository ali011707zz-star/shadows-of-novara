class_name DrivingHUD
extends Control
## Mobile driving HUD with multi-touch steering pads, realistic gas/brake/handbrake pedals,
## circular RPM tachometer + digital speedometer, and sleek upper-right exit icon.

@onready var steer_left_btn: HudIconButton = $LeftControls/SteerLeftBtn
@onready var steer_right_btn: HudIconButton = $LeftControls/SteerRightBtn
@onready var gas_btn: HudIconButton = $RightControls/GasBtn
@onready var brake_btn: HudIconButton = $RightControls/BrakeBtn
@onready var handbrake_btn: HudIconButton = $RightControls/HandbrakeBtn
@onready var exit_btn: HudIconButton = $ExitButton
@onready var rpm_gauge: RpmGauge = $RpmGauge

var _left_held: bool = false
var _right_held: bool = false
var _gas_held: bool = false
var _brake_held: bool = false
var _handbrake_held: bool = false


func _ready() -> void:
	steer_left_btn.button_down.connect(func() -> void: _left_held = true)
	steer_left_btn.button_up.connect(func() -> void: _left_held = false)
	steer_right_btn.button_down.connect(func() -> void: _right_held = true)
	steer_right_btn.button_up.connect(func() -> void: _right_held = false)
	gas_btn.button_down.connect(func() -> void: _gas_held = true)
	gas_btn.button_up.connect(func() -> void: _gas_held = false)
	brake_btn.button_down.connect(func() -> void: _brake_held = true)
	brake_btn.button_up.connect(func() -> void: _brake_held = false)
	handbrake_btn.button_down.connect(func() -> void: _handbrake_held = true)
	handbrake_btn.button_up.connect(func() -> void: _handbrake_held = false)
	exit_btn.pressed.connect(_on_exit_pressed)

	EventBus.vehicle_telemetry_updated.connect(_on_telemetry_updated)
	EventBus.vehicle_drivetrain_updated.connect(_on_drivetrain_updated)
	visibility_changed.connect(_on_visibility_changed)


func _physics_process(_delta: float) -> void:
	if not visible:
		return
	var vehicle: RigidBody3D = GameManager.active_vehicle
	if vehicle == null or not vehicle.has_method("set_touch_controls"):
		return
	var throttle: float = (1.0 if _gas_held else 0.0) - (1.0 if _brake_held else 0.0)
	var steer: float = (1.0 if _left_held else 0.0) - (1.0 if _right_held else 0.0)
	vehicle.call("set_touch_controls", throttle, steer, _handbrake_held)


func _on_telemetry_updated(speed_kmh: float, is_reversing: bool, is_handbraking: bool) -> void:
	rpm_gauge.set_telemetry(speed_kmh, is_reversing, is_handbraking)


func _on_drivetrain_updated(rpm_norm: float, gear: int, _slip_ratio: float) -> void:
	rpm_gauge.set_drivetrain(rpm_norm, gear)


func _on_exit_pressed() -> void:
	var vehicle: RigidBody3D = GameManager.active_vehicle
	if vehicle != null and vehicle.has_method("exit_vehicle"):
		vehicle.call("exit_vehicle")


func _on_visibility_changed() -> void:
	if not visible:
		_left_held = false
		_right_held = false
		_gas_held = false
		_brake_held = false
		_handbrake_held = false
