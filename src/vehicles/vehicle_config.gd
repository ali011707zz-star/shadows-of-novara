class_name VehicleConfig
extends Resource
## Tuning resource for a 4x RayCast3D vehicle running at 60Hz.

@export var display_name: String = "سيدان سليم"
@export var mass_kg: float = 1200.0
@export var center_of_mass: Vector3 = Vector3(0.0, 0.25, 0.0)

@export_group("Suspension")
@export var wheel_radius: float = 0.36
@export var suspension_rest_dist: float = 0.44
@export var spring_strength: float = 34000.0
@export var spring_damper: float = 4600.0
@export var anti_roll_strength: float = 6500.0

@export_group("Drive & Steering")
@export var engine_force: float = 11500.0
@export var brake_force: float = 15500.0
@export var reverse_force: float = 7000.0
@export var max_speed_kmh: float = 115.0
@export var max_reverse_kmh: float = 32.0
@export var max_steer_deg: float = 32.0
@export var high_speed_steer_factor: float = 0.48
@export var steer_response: float = 8.0

@export_group("Grip & Drift")
@export var front_grip: float = 10.5
@export var rear_grip: float = 9.8
@export var rear_handbrake_grip: float = 2.0
@export var max_lateral_force: float = 11500.0
@export var rolling_drag: float = 1.6
@export var aero_drag: float = 0.42
