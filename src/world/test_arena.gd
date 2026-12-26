class_name TestArena
extends Node3D
## Old Town Novara realistic district powered by NovaraBuilder (zero cartoon Kenney blocks!).
## Uses planar Poly Haven PBR UVs (no uv1_triplanar) for high mobile FPS.

@onready var player: PlayerController = $Player
@onready var vehicle: RaycastVehicle = $SalimSedan
@onready var city_root: Node3D = $CityBlocks

var _player_spawn: Transform3D
var _vehicle_spawn: Transform3D
var _builder: NovaraBuilder = NovaraBuilder.new()


func _ready() -> void:
	_player_spawn = player.global_transform
	_vehicle_spawn = vehicle.global_transform
	_builder.build(city_root)
	_apply_planar_environment_pbr()
	EventBus.reset_requested.connect(_on_reset_requested)


func _on_reset_requested() -> void:
	if vehicle.is_driven():
		vehicle.exit_vehicle()
	player.reset_to_transform(_player_spawn)
	vehicle.reset_to_transform(_vehicle_spawn)


func _apply_planar_environment_pbr() -> void:
	var ground_mat: StandardMaterial3D = _builder.get_material("asphalt")
	if ground_mat != null:
		var gm: StandardMaterial3D = ground_mat.duplicate() as StandardMaterial3D
		gm.uv1_scale = Vector3(24.0, 24.0, 1.0)
		var g_mi: MeshInstance3D = get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
		if g_mi != null:
			g_mi.material_override = gm

	var wall_mat: StandardMaterial3D = _builder.get_material("wall_beige")
	if wall_mat != null:
		var wm: StandardMaterial3D = wall_mat.duplicate() as StandardMaterial3D
		wm.uv1_scale = Vector3(22.0, 1.0, 1.0)
		for wn: String in ["WallNorth", "WallSouth", "WallWest", "WallEast"]:
			var w_mi: MeshInstance3D = get_node_or_null(wn + "/MeshInstance3D") as MeshInstance3D
			if w_mi != null:
				w_mi.material_override = wm
