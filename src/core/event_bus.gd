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
signal vehicle_health_changed(health_ratio: float, is_smoking: bool)
signal vehicle_repaired(vehicle: Node3D)

signal vehicle_door_sfx()
signal vehicle_door_open_sfx()
signal vehicle_door_close_sfx()
signal vehicle_engine_start_sfx()
signal player_footstep_sfx(sprinting: bool)

signal game_mode_changed(new_mode: int)
signal reset_requested()

# v0.10.0 Open-World Systems (Day/Night, Wanted, Economy, Missions, Dialogue, Pedestrians)
signal time_of_day_changed(hour_float: float, is_night: bool)
signal time_skip_requested()
signal wanted_level_changed(stars: int, heat_ratio: float)
signal player_busted(bail_amount: int)
signal cash_changed(new_cash: int, delta: int)
signal mission_updated(title: String, objective: String, target_pos: Vector3, has_target: bool)
signal mission_completed(title: String, reward: int)
signal dialogue_shown(speaker: String, text: String, duration: float)
signal notification_toast(message: String, color: Color)
signal crime_committed(severity: int, reason_ar: String)

# v0.11.0 Interactive Full Map, Custom GPS Waypoint & Fast Travel
signal map_toggle_requested()
signal custom_waypoint_set(world_pos: Vector3)
signal custom_waypoint_cleared()
signal fast_travel_requested(world_pos: Vector3)

# v0.12.0 World Streaming, Graphics Presets & Debug Performance HUD
signal chunk_loaded(cx: int, cz: int)
signal chunk_unloaded(cx: int, cz: int)
signal graphics_quality_changed(preset_name: String)
signal debug_overlay_toggled(is_visible: bool)

# v0.13.0 Mega-World Smartphone, Vehicle Delivery & Street Races
signal phone_toggle_requested()
signal vehicle_delivery_requested(archetype: String)
signal race_challenge_requested(race_id: String)
signal wanted_clear_requested()

# v0.16.0 Player Health & Vehicle Impact Telemetry
signal player_health_changed(health: float, max_health: float)
signal player_vehicle_impact(tier: String, impact_speed_ms: float)
