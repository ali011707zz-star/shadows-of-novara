class_name TestArena
extends Node3D
## Novara vertical-blockout courtyard built from CC0 Kenney City/Car kits
## and a rigged Quaternius humanoid character.

const TILE_SIZE: float = 12.0
const CITY_PATH: String = "res://src/assets/cc0/kenney_city_kit/"
const CAR_PATH: String = "res://src/assets/cc0/kenney_car_kit/"

@onready var player: PlayerController = $Player
@onready var vehicle: RaycastVehicle = $SalimSedan
@onready var city_root: Node3D = $CityBlocks

var _player_spawn: Transform3D
var _vehicle_spawn: Transform3D


func _ready() -> void:
	_player_spawn = player.global_transform
	_vehicle_spawn = vehicle.global_transform
	_build_city_district()
	_build_grounded_ramps()
	EventBus.reset_requested.connect(_on_reset_requested)


func _on_reset_requested() -> void:
	if vehicle.is_driven():
		vehicle.exit_vehicle()
	player.reset_to_transform(_player_spawn)
	vehicle.reset_to_transform(_vehicle_spawn)


func _build_city_district() -> void:
	# [file, grid_x, grid_z, rot_y_deg, has_box_collider]
	var tiles: Array[Array] = [
		# Central avenue (open north-south driving corridor at x = 0)
		["road-straight-lightposts.glb", 0, 2, 0.0, false],
		["road-straight.glb", 0, 1, 0.0, false],
		["road-intersection.glb", 0, 0, 0.0, false],
		["road-straight-lightposts.glb", 0, -1, 0.0, false],
		["road-straight.glb", 0, 3, 0.0, false],

		# Cross street at z = 0
		["road-straight-lightposts.glb", -1, 0, 90.0, false],
		["road-straight-lightposts.glb", 1, 0, 90.0, false],
		["road-straight.glb", -2, 0, 90.0, false],
		["road-straight.glb", 2, 0, 90.0, false],

		# Salim's Garage centerpiece at north end of the avenue (facing +Z)
		["building-garage.glb", 0, -2, 0.0, true],

		# Surrounding Old Town Novara buildings & greenery
		["building-small-a.glb", -1, -2, 0.0, true],
		["building-small-b.glb", 1, -2, 0.0, true],
		["building-small-c.glb", -2, -2, 90.0, true],
		["building-small-d.glb", 2, -2, -90.0, true],
		["pavement-fountain.glb", -1, -1, 0.0, false],
		["grass-trees-tall.glb", 1, -1, 0.0, false],
		["grass-trees.glb", -2, -1, 45.0, false],
		["building-small-b.glb", 2, -1, 180.0, true],

		# South-west cafe / shops plaza & south-east park
		["building-small-d.glb", -2, 1, 90.0, true],
		["building-small-a.glb", -1, 1, 90.0, true],
		["pavement.glb", 1, 1, 0.0, false],
		["grass-trees.glb", 1, 2, 90.0, false],
		["building-small-c.glb", -2, 2, 0.0, true],
		["grass-trees-tall.glb", -1, 2, 0.0, false],
		["building-small-a.glb", -3, 0, 90.0, true],
		["grass-trees.glb", -3, 1, 0.0, false],
		["grass-trees-tall.glb", -3, -1, 0.0, false],
	]

	for entry: Array in tiles:
		_spawn_city_tile(
			String(entry[0]),
			int(entry[1]),
			int(entry[2]),
			float(entry[3]),
			bool(entry[4])
		)

	# Parked neighborhood cars (static props) and roadside cones/crates.
	_spawn_prop_car("taxi.glb", Vector3(-13.5, 0.0, 2.8), 90.0)
	_spawn_prop_car("sedan.glb", Vector3(13.5, 0.0, -2.8), -90.0)
	_spawn_small_prop("cone.glb", Vector3(-5.0, 0.0, -16.5), 1.45)
	_spawn_small_prop("cone.glb", Vector3(5.0, 0.0, -16.5), 1.45)
	_spawn_small_prop("cone.glb", Vector3(-5.0, 0.0, -12.5), 1.45)
	_spawn_small_prop("cone.glb", Vector3(5.0, 0.0, -12.5), 1.45)
	_spawn_small_prop("box.glb", Vector3(5.4, 0.0, -19.5), 1.35)
	_spawn_small_prop("box.glb", Vector3(6.6, 0.0, -19.2), 1.2)


func _spawn_city_tile(file_name: String, gx: int, gz: int, rot_deg: float, solid: bool) -> void:
	var scene: PackedScene = load(CITY_PATH + file_name) as PackedScene
	if scene == null:
		return
	var node: Node3D = scene.instantiate() as Node3D
	node.position = Vector3(float(gx) * TILE_SIZE, 0.0, float(gz) * TILE_SIZE)
	node.rotation_degrees = Vector3(0.0, rot_deg, 0.0)
	node.scale = Vector3(TILE_SIZE, TILE_SIZE, TILE_SIZE)
	city_root.add_child(node)

	if solid:
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(float(gx) * TILE_SIZE, 4.2, float(gz) * TILE_SIZE)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(TILE_SIZE * 0.86, 8.4, TILE_SIZE * 0.86)
		cs.shape = box
		body.add_child(cs)
		city_root.add_child(body)


func _spawn_prop_car(file_name: String, pos: Vector3, rot_deg: float) -> void:
	var scene: PackedScene = load(CAR_PATH + file_name) as PackedScene
	if scene == null:
		return
	var wrapper: StaticBody3D = StaticBody3D.new()
	wrapper.collision_layer = 1
	wrapper.collision_mask = 0
	wrapper.position = pos
	wrapper.rotation_degrees = Vector3(0.0, rot_deg, 0.0)

	var model: Node3D = scene.instantiate() as Node3D
	model.scale = Vector3(1.5, 1.5, 1.5)
	wrapper.add_child(model)

	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(2.1, 1.6, 4.0)
	cs.shape = box
	cs.position = Vector3(0.0, 0.8, 0.0)
	wrapper.add_child(cs)
	city_root.add_child(wrapper)


func _spawn_small_prop(file_name: String, pos: Vector3, prop_scale: float) -> void:
	var scene: PackedScene = load(CAR_PATH + file_name) as PackedScene
	if scene == null:
		return
	var node: Node3D = scene.instantiate() as Node3D
	node.position = pos
	node.scale = Vector3(prop_scale, prop_scale, prop_scale)
	city_root.add_child(node)


func _build_grounded_ramps() -> void:
	# Wedge ramps with exact flush bottom at y=0 (zero floating gap or overlapping bollards).
	_spawn_wedge_ramp(Vector3(36.0, 0.0, 14.0), 0.0, 6.5, 2.2, 11.0)
	_spawn_wedge_ramp(Vector3(36.0, 0.0, -14.0), 180.0, 6.5, 2.2, 11.0)


func _spawn_wedge_ramp(pos: Vector3, yaw_deg: float, width: float, height: float, length: float) -> void:
	var hw: float = width * 0.5
	var hl: float = length * 0.5
	var pts: PackedVector3Array = PackedVector3Array([
		Vector3(-hw, 0.0, hl),
		Vector3(hw, 0.0, hl),
		Vector3(-hw, 0.0, -hl),
		Vector3(hw, 0.0, -hl),
		Vector3(-hw, height, -hl),
		Vector3(hw, height, -hl),
	])

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)

	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = pts
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.5, 0.44, 1.0)
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	# Slope top face (CCW outward -> CW reversed for Godot)
	_add_quad(st, pts[0], pts[4], pts[5], pts[1])
	# Back vertical face
	_add_quad(st, pts[2], pts[3], pts[5], pts[4])
	# Left & right triangle faces
	st.add_vertex(pts[0]); st.add_vertex(pts[2]); st.add_vertex(pts[4])
	st.add_vertex(pts[1]); st.add_vertex(pts[5]); st.add_vertex(pts[3])
	st.generate_normals()

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	body.add_child(mi)
	city_root.add_child(body)


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
