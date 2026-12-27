class_name TestArena
extends Node3D
## 440m x 440m City of Novara with 5 realistic Poly Haven PBR districts,
## 6 parked drivable hero vehicles + 7 live AI traffic vehicles (14 drivable total).

@onready var player: PlayerController = $Player
@onready var vehicle: RaycastVehicle = $SalimSedan
@onready var city_root: Node3D = $CityBlocks
@onready var vehicles_root: Node3D = $Vehicles

var _player_spawn: Transform3D
var _vehicle_spawn: Transform3D
var _builder: NovaraBuilder = NovaraBuilder.new()
var _traffic_manager: TrafficManager = null

func _ready() -> void:
	_player_spawn = player.global_transform
	_vehicle_spawn = vehicle.global_transform
	_builder.build(city_root)
	_apply_planar_environment_pbr()
	_traffic_manager = TrafficManager.new()
	_traffic_manager.name = "TrafficManager"
	vehicles_root.add_child(_traffic_manager)
	_traffic_manager.setup(vehicle)
	EventBus.reset_requested.connect(_on_reset_requested)

func get_traffic_manager() -> TrafficManager:
	return _traffic_manager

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
