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

## v0.12.0 World Streaming, 35-Vehicle Catalog, Diverse Citizens & Mobile Quality Contracts

### EventBus Signals (Added)
- `chunk_loaded(cx: int, cz: int)`
- `chunk_unloaded(cx: int, cz: int)`
- `graphics_quality_changed(preset_name: String)`
- `debug_overlay_toggled(is_visible: bool)`

### WorldStreamer (`res://src/world/world_streamer.gd`)
- `setup(vehicle_spawn_cb: Callable = Callable()) -> void`
- `world_to_chunk(world_pos: Vector3) -> Vector2i`
- `is_chunk_loaded(cx: int, cz: int) -> bool`
- `get_loaded_chunk_count() -> int`, `get_current_chunk() -> Vector2i`
- `get_streaming_stats() -> Dictionary`
- `ensure_area_loaded(world_pos: Vector3) -> void` (mandatory pre-teleport call for Fast Travel)
- `record_parked_vehicle_state(slot_id, world_pos, rot_y, archetype, health) -> void`
- `get_parked_vehicle_state(slot_id: String) -> Dictionary`
- `apply_quality_preset(radius: int, vis_end: float) -> void`
- `get_district_at(world_pos: Vector3) -> String`
- `snap_to_nearest_road(world_pos: Vector3) -> Vector3`

### VehicleCatalog (`res://src/vehicles/vehicle_catalog.gd`)
- `get_all_archetypes() -> PackedStringArray` (35 distinct verified CC BY 4.0 vehicles across 14 categories)
- `get_archetype_count() -> int`
- `get_lowpoly_lod_path(archetype: String) -> String`
- `pick_for_district(district_id: String, seed_idx: int) -> String`

### GraphicsSettings (`res://src/systems/graphics_settings.gd`) & DebugPerfHUD (`res://src/ui/debug_perf_hud.gd`)
- `GraphicsSettings.apply_preset(preset_name: String)` (`"low"`, `"medium"`, `"high"`)
- `DebugPerfHUD.toggle_overlay() -> void`

### v0.13.0 Mega-World Smartphone & Activities Signals
- `phone_toggle_requested()` — Toggles `SmartphoneOverlay`
- `vehicle_delivery_requested(archetype: String)` — Spawns any of the 58 `VehicleCatalog` vehicles near the player via `TrafficManager.deliver_vehicle()`
- `race_challenge_requested(race_id: String)` — Starts a Mega-World GPS checkpoint race in `MissionManager`
- `wanted_clear_requested()` — Clears active police pursuit via `WantedSystem`


---

## v0.15.0 Road Stability, Pedestrian & Foot IK Contracts
- `RoadVisibilityProfile` (`src/world/road_visibility_profile.gd`):
  - `for_preset(preset: String, vis_end: float) -> RoadVisibilityProfile`
  - `apply_road_ensemble(gi: GeometryInstance3D)` — guarantees identical `visibility_range_end` & `margin` across `Roads`, `Sidewalks`, `RoadCurbs`, and `IntersectionAprons`.
- `RoadRibbonBuilder` (`src/world/road_ribbon_builder.gd`):
  - `sample_quadratic_curve(...)`, `sample_roundabout_ring(...)`, `build_connected_ribbon(...)` — builds continuous road + curb + sidewalk meshes and matching `StaticBody3D` colliders.
- `SidewalkNavGraph` (`src/world/sidewalk_nav_graph.gd`):
  - `register_chunk(coord, chunk_data)`, `unregister_chunk(coord)`, `find_nearest_node(pos, max_radius)`, `pick_next_node(cur_id, prev_id, allow_crosswalk, seed)`, `is_crosswalk_edge(a, b)`, `get_stats()`.
- `CrowdRVOSolver` (`src/world/crowd_rvo_solver.gd`):
  - `register_agent(pos, radius, max_speed, personality) -> int`, `set_agent_state(...)`, `step(focus_pos, obstacles) -> Dictionary`, `get_safe_velocity(aid) -> Vector3`.
- `NovaraFootIK` (`src/player/foot_ik_controller.gd`, `extends SkeletonModifier3D`):
  - Auto-resolves both Rocketbox (`Bip01`) and Vinish (`Hips/UpperLeg/LowerLeg/Foot`) skeletons; exposes `is_setup_ok()`, `get_pelvis_offset()`, `get_locked_foot_count()`, `get_foot_ground_offsets()`, `get_max_foot_slide_error()`.
- `PedestrianNPC` (`src/world/pedestrian_npc.gd`, now `extends CharacterBody3D`):
  - Physical gravity + `move_and_slide()` + `floor_snap_length`, `bind_nav_graph()`, `on_chunk_handoff()`, `set_rvo_safe_velocity()`, `get_foot_ik()`, `get_actual_speed()`, `get_ground_clearance_error()`.
- `WorldStreamer`: exposes `get_sidewalk_graph() -> SidewalkNavGraph`; deterministic load order registers nav graph & builds colliders BEFORE masking HLOD, and unload order restores HLOD BEFORE freeing chunk nodes.
- `PlayerController`: attaches `NovaraFootIK` (`get_foot_ik()`), enabled strictly during `ActionState.ON_FOOT`.

## v0.16.0 Living City, Real Traffic, Motorcycles & Seat Profiles Contracts
- `RoadRibbonBuilder.build_chunk_road_network(parent, chunk_data, asphalt_mat, sidewalk_mat, curb_mat, profile) -> int` — Production connected `ArrayMesh` ribbons for straight streets, Bezier curves, roundabouts, intersection aprons, curbs, sidewalks, and border-clipped `SidewalkColliders`.
- `RoadTrafficRouter` (`src/vehicles/road_traffic_router.gd`) — Road-class speed limits (`local: 36`, `secondary: 50`, `primary: 66`, `highway: 92`), synchronized N-S/E-W traffic signals (`should_stop_for_signal`), road-aligned police pursuit (`pick_pursuit_waypoint`), and safe off-screen reinforcement spawning (`pick_road_spawn_point` at `115..165m`).
- `TrafficManager.bind_world_streamer(ws)`, `get_ambient_police_patrol_count() -> int`, `get_road_router() -> RoadTrafficRouter`.
- `VehicleSeatProfiles` (`src/vehicles/vehicle_seat_profiles.gd`) — Per-model & per-category driver seat/rider/camera profiles (`get_profile`, `should_show_driver`, `get_head_clearance`).
- `VehicleTuningOverrides.apply(archetype, cfg)` (`src/vehicles/vehicle_tuning_overrides.gd`) — Per-model handling, speed, suspension, grip & braking overrides across the 58-vehicle fleet.
- `SpecialVehiclePhysics.step_motorcycle(body, rays, config, archetype, delta, throttle, steer, handbrake, engine_active) -> Dictionary` — Dedicated 2-wheel motorcycle physics with gyroscopic self-balancing and speed/steer-proportional lean.
- `PlayerController.apply_vehicle_impact(vehicle, impact_vel, push_normal) -> bool`, `get_health() -> float`, `get_last_impact_tier() -> String`, `is_impact_recovering() -> bool`.
- `EventBus.player_health_changed(health, max_health)` and `EventBus.player_vehicle_impact(tier, impact_speed_ms)`.
