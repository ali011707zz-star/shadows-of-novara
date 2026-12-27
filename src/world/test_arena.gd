class_name TestArena
extends Node3D
## 440m x 440m Open-World City of Novara (v0.10.0):
## 5 realistic Poly Haven PBR districts, 15 drivable vehicles (all 5 archetypes),
## live AI traffic & Police Pursuit, 8 walking Rocketbox citizens, Day/Night cycle,
## Vehicle Damage & Garage Repair, Arabic Story Missions, Cash Economy & GPS Minimap.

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
var _traffic_manager: TrafficManager = null
var _pedestrian_manager: PedestrianManager = null
var _day_night: DayNightCycle = null
var _wanted_system: WantedSystem = null
var _mission_manager: MissionManager = null

func _ready() -> void:
	_player_spawn = player.global_transform
	_vehicle_spawn = vehicle.global_transform
	_save_system.load_save()
	_builder.build(city_root)
	_apply_planar_environment_pbr()

	_traffic_manager = TrafficManager.new()
	_traffic_manager.name = "TrafficManager"
	vehicles_root.add_child(_traffic_manager)
	_traffic_manager.setup(vehicle)

	_pedestrian_manager = PedestrianManager.new()
	_pedestrian_manager.name = "PedestrianManager"
	add_child(_pedestrian_manager)
	_pedestrian_manager.setup()

	_day_night = DayNightCycle.new()
	_day_night.name = "DayNightCycle"
	add_child(_day_night)
	_day_night.setup(sun_light, world_env, _builder.get_material("window_lit"), _save_system.time_hour)

	_wanted_system = WantedSystem.new()
	_wanted_system.name = "WantedSystem"
	add_child(_wanted_system)
	_wanted_system.setup(_traffic_manager, _save_system)

	_mission_manager = MissionManager.new()
	_mission_manager.name = "MissionManager"
	add_child(_mission_manager)
	_mission_manager.setup(_save_system, _wanted_system)

	if hud_root != null and hud_root.open_world_hud != null:
		hud_root.open_world_hud.bind_world_sources(_traffic_manager, _pedestrian_manager, _save_system.cash)

	EventBus.reset_requested.connect(_on_reset_requested)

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

func _on_reset_requested() -> void:
	if GameManager.active_vehicle != null and is_instance_valid(GameManager.active_vehicle):
		var active_v: RaycastVehicle = GameManager.active_vehicle as RaycastVehicle
		if active_v != null and active_v.is_driven():
			active_v.exit_vehicle()
	elif vehicle.is_driven():
		vehicle.exit_vehicle()
	player.reset_to_transform(_player_spawn)
	vehicle.reset_to_transform(_vehicle_spawn)

func _apply_planar_environment_pbr() -> void:
	var ground_mat: StandardMaterial3D = _builder.get_material("asphalt")
	if ground_mat != null:
		var gm: StandardMaterial3D = ground_mat.duplicate() as StandardMaterial3D
		gm.uv1_scale = Vector3(78.0, 78.0, 1.0)
		var g_mi: MeshInstance3D = get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
		if g_mi != null:
			g_mi.material_override = gm
	var wall_mat: StandardMaterial3D = _builder.get_material("wall_beige")
	if wall_mat != null:
		var wm: StandardMaterial3D = wall_mat.duplicate() as StandardMaterial3D
		wm.uv1_scale = Vector3(74.0, 1.0, 1.0)
		for wn: String in ["WallNorth", "WallSouth", "WallWest", "WallEast"]:
			var w_mi: MeshInstance3D = get_node_or_null(wn + "/MeshInstance3D") as MeshInstance3D
			if w_mi != null:
				w_mi.material_override = wm
