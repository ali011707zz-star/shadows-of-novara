class_name TestArena
extends Node3D
## 2x2 km (2048m x 2048m) Streamed Berlin-Inspired Open-World City of Novara (v0.12.0):
## - 8x8 (256m) WorldStreamer with async ResourceLoader, frame-budgeted instantiation (<=45/frame),
##   Bayer-dither fade-in, HLOD distant skyline, and persistent WorldStateRegistry.
## - 35 verified CC BY 4.0 vehicles across 14 categories + 12 low-poly distant LOD proxies.
## - 18 diverse animated citizens (Rocketbox + all 8 rigged Vinish.dev characters).
## - Graphics Quality Presets (Low/Medium/High), Toggleable Debug HUD, Day/Night, Police Chase,
##   Arabic Missions, SaveSystem, 2x2km Interactive Map & Chunk-Safe Fast Travel.

@onready var player: PlayerController = $Player
@onready var vehicle: RaycastVehicle = $SalimSedan
@onready var city_root: Node3D = $CityBlocks
@onready var vehicles_root: Node3D = $Vehicles
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var hud_root: HUDRoot = $HUDRoot

var _player_spawn: Transform3D
var _vehicle_spawn: Transform3D
var _builder: NovaraBuilder = NovaraBuilder.new()
var _save_system: SaveSystem = SaveSystem.new()
var _world_streamer: WorldStreamer = null
var _traffic_manager: TrafficManager = null
var _pedestrian_manager: PedestrianManager = null
var _day_night: DayNightCycle = null
var _wanted_system: WantedSystem = null
var _mission_manager: MissionManager = null
var _waypoint_beacon: WaypointBeacon = null
var _graphics_settings: GraphicsSettings = null

func _ready() -> void:
	_player_spawn = player.global_transform
	_vehicle_spawn = vehicle.global_transform
	_save_system.load_save()

	# 0. Initialize bounded dynamic street lamp light pool before hub/chunks register lamps
	var light_pool: StreetLightPool = StreetLightPool.new()
	light_pool.name = "StreetLightPool"
	add_child(light_pool)
	light_pool.setup(2 if OS.get_name() == "Android" else 6)

	# 1. Build iconic central Salim's Garage Hub & Novara Spire monument overlooking Downtown lakefront
	_builder.build_hub_only(city_root)
	DubaiArchitecture.spawn_novara_spire(city_root, Vector3(298.0, 0.0, -341.0))
	_apply_planar_environment_pbr()

	# 2. Initialize Traffic Manager (35-vehicle CC BY 4.0 catalog + live AI & police pursuit)
	_traffic_manager = TrafficManager.new()
	_traffic_manager.name = "TrafficManager"
	vehicles_root.add_child(_traffic_manager)
	_traffic_manager.setup(vehicle)

	# 3. Initialize 2x2 km WorldStreamer (8x8 256m Berlin-inspired Novara chunks + HLOD skyline)
	_world_streamer = WorldStreamer.new()
	_world_streamer.name = "WorldStreamer"
	city_root.add_child(_world_streamer)
	_world_streamer.setup(Callable(_traffic_manager, "spawn_chunk_parked_vehicle"))
	_traffic_manager.bind_world_streamer(_world_streamer)

	# 4. Initialize Diverse Animated Citizens (Rocketbox + 8 rigged Vinish.dev people)
	_pedestrian_manager = PedestrianManager.new()
	_pedestrian_manager.name = "PedestrianManager"
	add_child(_pedestrian_manager)
	_pedestrian_manager.setup()
	_pedestrian_manager.bind_world_streamer(_world_streamer)

	# 5. Initialize Day/Night Cycle (syncs sun, fog, hub windows & streamed chunk windows!)
	_day_night = DayNightCycle.new()
	_day_night.name = "DayNightCycle"
	add_child(_day_night)
	_day_night.setup(sun_light, world_env, _builder.get_material("window_lit") as StandardMaterial3D, _save_system.time_hour, _world_streamer)

	# 6. Wanted, Missions, Waypoint Beacon & Mobile Graphics Presets
	_wanted_system = WantedSystem.new()
	_wanted_system.name = "WantedSystem"
	add_child(_wanted_system)
	_wanted_system.setup(_traffic_manager, _save_system)

	_mission_manager = MissionManager.new()
	_mission_manager.name = "MissionManager"
	add_child(_mission_manager)
	_mission_manager.setup(_save_system, _wanted_system)

	_waypoint_beacon = WaypointBeacon.new()
	_waypoint_beacon.name = "WaypointBeacon"
	add_child(_waypoint_beacon)

	_graphics_settings = GraphicsSettings.new()
	_graphics_settings.name = "GraphicsSettings"
	add_child(_graphics_settings)
	var default_preset: String = "low" if OS.get_name() == "Android" else "medium"
	_graphics_settings.setup(sun_light, _world_streamer, _traffic_manager, _pedestrian_manager, default_preset, world_env)

	if hud_root != null and hud_root.open_world_hud != null:
		hud_root.open_world_hud.bind_world_sources(_traffic_manager, _pedestrian_manager, _save_system.cash, _world_streamer, _graphics_settings)

	EventBus.reset_requested.connect(_on_reset_requested)
	EventBus.fast_travel_requested.connect(_on_fast_travel_requested)
	EventBus.vehicle_delivery_requested.connect(_on_vehicle_delivery_requested)

func get_world_streamer() -> WorldStreamer:
	return _world_streamer

func get_graphics_settings() -> GraphicsSettings:
	return _graphics_settings

func get_traffic_manager() -> TrafficManager:
	return _traffic_manager

func get_pedestrian_manager() -> PedestrianManager:
	return _pedestrian_manager

func get_day_night_cycle() -> DayNightCycle:
	return _day_night

func get_wanted_system() -> WantedSystem:
	return _wanted_system

func get_mission_manager() -> MissionManager:
	return _mission_manager

func get_save_system() -> SaveSystem:
	return _save_system

func get_waypoint_beacon() -> WaypointBeacon:
	return _waypoint_beacon

func _on_fast_travel_requested(world_pos: Vector3) -> void:
	# CRITICAL STREAMING SAFETY: Preload destination chunk & collisions BEFORE teleporting!
	if _world_streamer != null:
		_world_streamer.ensure_area_loaded(world_pos)
	var safe_pos: Vector3 = _find_safe_ground_pos(Vector3(world_pos.x, 0.0, world_pos.z))
	if GameManager.is_driving() and GameManager.active_vehicle != null and is_instance_valid(GameManager.active_vehicle):
		var v: RigidBody3D = GameManager.active_vehicle
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		v.global_position = Vector3(safe_pos.x, safe_pos.y + 0.14, safe_pos.z)
	else:
		player.velocity = Vector3.ZERO
		player.global_position = Vector3(safe_pos.x, safe_pos.y + 0.08, safe_pos.z)
	EventBus.custom_waypoint_cleared.emit()
	var dist_ar: String = _world_streamer.get_district_at(safe_pos) if _world_streamer != null else "نوفارا"
	EventBus.notification_toast.emit("تم الانتقال السريع إلى %s!" % dist_ar, Color(0.26, 0.92, 1.0))

func _find_safe_ground_pos(pos: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(pos.x, 120.0, pos.z), Vector3(pos.x, -2.0, pos.z), 1)
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		var hp: Vector3 = hit["position"] as Vector3
		if hp.y <= 1.2:
			return hp
	# Building roof detected -> snap cleanly to nearest real 2x2 km road centerline!
	if _world_streamer != null:
		return _world_streamer.snap_to_nearest_road(pos)
	return Vector3(clampf(pos.x, -1960.0, 1960.0), 0.05, clampf(pos.z, -1960.0, 1960.0))

func _on_reset_requested() -> void:
	if GameManager.active_vehicle != null and is_instance_valid(GameManager.active_vehicle):
		var active_v: RaycastVehicle = GameManager.active_vehicle as RaycastVehicle
		if active_v != null and active_v.is_driven():
			active_v.exit_vehicle()
	elif vehicle.is_driven():
		vehicle.exit_vehicle()
	if _world_streamer != null:
		_world_streamer.ensure_area_loaded(_player_spawn.origin)
	player.reset_to_transform(_player_spawn)
	vehicle.reset_to_transform(_vehicle_spawn)

func _apply_planar_environment_pbr() -> void:
	var ground_mat: Material = _builder.get_material("ground_earth")
	if ground_mat != null:
		var g_mi: MeshInstance3D = get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
		if g_mi != null:
			g_mi.material_override = ground_mat
	var wall_mat: StandardMaterial3D = _builder.get_material("wall_beige") as StandardMaterial3D
	if wall_mat != null:
		var wm: StandardMaterial3D = wall_mat.duplicate() as StandardMaterial3D
		wm.uv1_scale = Vector3(280.0, 1.0, 1.0)
		for wn: String in ["WallNorth", "WallSouth", "WallWest", "WallEast"]:
			var w_mi: MeshInstance3D = get_node_or_null(wn + "/MeshInstance3D") as MeshInstance3D
			if w_mi != null:
				w_mi.material_override = wm

func _on_vehicle_delivery_requested(archetype: String) -> void:
	if _traffic_manager == null:
		return
	var actor: Node3D = GameManager.active_vehicle if GameManager.is_driving() else player
	var base_pos: Vector3 = actor.global_position if actor != null else Vector3.ZERO
	var yaw: float = actor.rotation.y if actor != null else 0.0
	var v: RaycastVehicle = _traffic_manager.deliver_vehicle(archetype, base_pos, yaw)
	if v != null:
		var lbl: String = VehicleCatalog.get_prompt_label(archetype).replace("قيادة ", "")
		var vc: String = VehicleCatalog.get_vehicle_class(archetype)
		if vc == "boat" and not SpecialVehiclePhysics.is_in_water_zone(base_pos):
			EventBus.custom_waypoint_set.emit(v.global_position)
			EventBus.notification_toast.emit("تم تجهيز %s في البحر عند الشاطئ!" % lbl, Color(0.24, 0.88, 1.0))
		else:
			EventBus.notification_toast.emit("تم توصيل %s أمامك مباشرة!" % lbl, Color(0.32, 0.96, 0.64))
