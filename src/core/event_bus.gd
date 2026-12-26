extends Node
## Central typed signal bus for decoupled cross-system communication.
## Autoloaded as `EventBus`. Do NOT add `class_name EventBus`.

signal interaction_available(target: Node, label: String)
signal interaction_cleared()
signal interact_requested()

signal player_entered_vehicle(vehicle: Node3D)
signal player_exited_vehicle(vehicle: Node3D)

signal vehicle_telemetry_updated(speed_kmh: float, is_reversing: bool, is_handbraking: bool)
signal vehicle_drivetrain_updated(rpm_norm: float, gear: int, slip_ratio: float)
signal vehicle_door_sfx()
signal vehicle_door_open_sfx()
signal vehicle_door_close_sfx()
signal vehicle_engine_start_sfx()
signal player_footstep_sfx(sprinting: bool)
signal game_mode_changed(new_mode: int)
signal reset_requested()
