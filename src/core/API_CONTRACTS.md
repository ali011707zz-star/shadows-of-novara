# API Contracts — Shadows of Novara

This document defines the cross-system signal contracts exposed by the `EventBus` autoload (`src/core/event_bus.gd`). Update this file whenever a signal is added or changed.

## `EventBus` Signals

| Signal | Signature | Emitter(s) | Listener(s) | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `interaction_available` | `(target: Node, label: String)` | `InteractionSensor` | `OnFootHUD` | Shows the contextual vector interact button with the given Arabic label. |
| `interaction_cleared` | `()` | `InteractionSensor` | `OnFootHUD` | Hides the contextual interact button when leaving range. |
| `interact_requested` | `()` | `OnFootHUD`, `PlayerController` | `InteractionSensor` | Triggers the nearest active `InteractableComponent`. |
| `player_entered_vehicle` | `(vehicle: Node3D)` | `RaycastVehicle` | `GameManager`, `HUDRoot`, `PlayerController`, `VehicleCamera` | Transitions mode from `ON_FOOT` to `DRIVING`. |
| `player_exited_vehicle` | `(vehicle: Node3D)` | `RaycastVehicle` | `GameManager`, `HUDRoot`, `PlayerController`, `VehicleCamera` | Transitions mode from `DRIVING` to `ON_FOOT`. |
| `vehicle_telemetry_updated` | `(speed_kmh: float, is_reversing: bool, is_handbraking: bool)` | `RaycastVehicle` | `DrivingHUD` (`RpmGauge`) | Updates digital speedometer, gear indicator, and brake/drift ring. |
| `vehicle_drivetrain_updated` | `(rpm_norm: float, gear: int, slip_ratio: float)` | `RaycastVehicle` | `DrivingHUD` (`RpmGauge`), `CityAudio` | Drives circular RPM tachometer arc, engine RPM crossfade, and tire squeal. |
| `vehicle_door_sfx` | `()` | Legacy / `RaycastVehicle` | `CityAudio` | Plays generic car door sound effect. |
| `vehicle_door_open_sfx` | `()` | `PlayerController` | `CityAudio` | Plays real door latch & swing-open audio. |
| `vehicle_door_close_sfx` | `()` | `PlayerController` | `CityAudio` | Plays real door shut audio. |
| `vehicle_engine_start_sfx` | `()` | `RaycastVehicle` | `CityAudio` | Plays starter crank & engine ignition sound. |
| `player_footstep_sfx` | `(sprinting: bool)` | `PlayerController` | `CityAudio` | Plays asphalt footstep audio synchronized to foot-plant animation events. |
| `game_mode_changed` | `(new_mode: int)` | `GameManager` | `HUDRoot` | Crossfades active HUD layout with `GameManager.Mode`. |
| `reset_requested` | `()` | `HUDRoot`, `PlayerController`, `RaycastVehicle` | `TestArena` | Teleports player and vehicle back to spawn positions. |

## Collision Layers

| Bit | Layer | Usage |
| :-: | :--- | :--- |
| 1 | `1` | World geometry (ground, walls, ramps, props) |
| 2 | `2` | Player (`CharacterBody3D`) |
| 3 | `4` | Vehicles (`RigidBody3D`) |
| 4 | `8` | Interactables (`InteractableComponent` `Area3D`) |
