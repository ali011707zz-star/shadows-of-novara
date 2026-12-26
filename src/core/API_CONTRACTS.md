# API Contracts — Shadows of Novara

This document defines the cross-system signal contracts exposed by the `EventBus` autoload (`src/core/event_bus.gd`). Update this file whenever a signal is added or changed.

## `EventBus` Signals

| Signal | Signature | Emitter(s) | Listener(s) | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `interaction_available` | `(target: Node, label: String)` | `InteractionSensor` | `OnFootHUD` | Shows the contextual interact button with the given label. |
| `interaction_cleared` | `()` | `InteractionSensor` | `OnFootHUD` | Hides the contextual interact button when leaving range. |
| `interact_requested` | `()` | `OnFootHUD`, `PlayerController` | `InteractionSensor` | Triggers the nearest active `InteractableComponent`. |
| `player_entered_vehicle` | `(vehicle: Node3D)` | `RaycastVehicle` | `GameManager`, `HUDRoot`, `PlayerController`, `VehicleCamera` | Transitions mode from `ON_FOOT` to `DRIVING`. |
| `player_exited_vehicle` | `(vehicle: Node3D)` | `RaycastVehicle` | `GameManager`, `HUDRoot`, `PlayerController`, `VehicleCamera` | Transitions mode from `DRIVING` to `ON_FOOT`. |
| `vehicle_telemetry_updated` | `(speed_kmh: float, is_reversing: bool, is_handbraking: bool)` | `RaycastVehicle` | `DrivingHUD` | Updates speedometer and brake indicators. |
| `game_mode_changed` | `(new_mode: int)` | `GameManager` | `HUDRoot` | Syncs active UI layout with `GameManager.Mode`. |
| `reset_requested` | `()` | `HUDRoot`, `PlayerController` | `TestArena` | Teleports player and vehicle back to spawn positions. |

## Collision Layers

| Bit | Layer | Usage |
| :-: | :--- | :--- |
| 1 | `1` | World geometry (ground, walls, ramps, props) |
| 2 | `2` | Player (`CharacterBody3D`) |
| 3 | `4` | Vehicles (`RigidBody3D`) |
| 4 | `8` | Interactables (`InteractableComponent` `Area3D`) |
