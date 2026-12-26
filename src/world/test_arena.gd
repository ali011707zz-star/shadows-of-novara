class_name TestArena
extends Node3D
## Bootstrap scene combining milestones 0.1 + 0.2 + 0.3:
## FPS test courtyard, on-foot player, drivable RayCast3D sedan, and mobile HUD.

@onready var player: PlayerController = $Player
@onready var vehicle: RaycastVehicle = $SalimSedan
@onready var bollards: MultiMeshInstance3D = $CourtyardBollards

var _player_spawn: Transform3D
var _vehicle_spawn: Transform3D


func _ready() -> void:
	_player_spawn = player.global_transform
	_vehicle_spawn = vehicle.global_transform
	_populate_bollards_multimesh()
	EventBus.reset_requested.connect(_on_reset_requested)


func _on_reset_requested() -> void:
	if vehicle.is_driven():
		vehicle.exit_vehicle()
	player.reset_to_transform(_player_spawn)
	vehicle.reset_to_transform(_vehicle_spawn)


func _populate_bollards_multimesh() -> void:
	if bollards == null or bollards.multimesh == null:
		return
	var positions: Array[Vector3] = []
	for i: int in range(-4, 5):
		positions.append(Vector3(float(i) * 10.0, 0.55, -24.0))
		positions.append(Vector3(float(i) * 10.0, 0.55, 24.0))
	for j: int in range(-1, 2):
		positions.append(Vector3(-28.0, 0.55, float(j) * 12.0))
		positions.append(Vector3(28.0, 0.55, float(j) * 12.0))

	var mm: MultiMesh = bollards.multimesh
	mm.instance_count = positions.size()
	for idx: int in range(positions.size()):
		mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, positions[idx]))
