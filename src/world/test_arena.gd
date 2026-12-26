class_name TestArena
extends Node3D
## Novara vertical-blockout district built from CC0 Kenney City/Car kits
## and a rigged Quaternius humanoid character.
## Road meshes are offset to y=-0.28 so asphalt (0.025*12=0.30) sits flush at y=+0.02
## with zero Z-fighting against the Ground mesh (visual top y=-0.08, physics top y=0.0).

const TILE_SIZE: float = 12.0
const ROAD_Y_OFFSET: float = -0.28
const CITY_PATH: String = "res://src/assets/cc0/kenney_city_kit/"
const CAR_PATH: String = "res://src/assets/cc0/kenney_car_kit/"
const PBR_PATH: String = "res://src/assets/cc0/polyhaven_pbr/"

@onready var player: PlayerController = $Player
@onready var vehicle: RaycastVehicle = $SalimSedan
@onready var city_root: Node3D = $CityBlocks

var _player_spawn: Transform3D
var _vehicle_spawn: Transform3D


func _ready() -> void:
	_player_spawn = player.global_transform
	_vehicle_spawn = vehicle.global_transform
	_apply_polyhaven_pbr()
	_build_city_district()
	_build_grounded_ramps()
	EventBus.reset_requested.connect(_on_reset_requested)


func _on_reset_requested() -> void:
	if vehicle.is_driven():
		vehicle.exit_vehicle()
	player.reset_to_transform(_player_spawn)
	vehicle.reset_to_transform(_vehicle_spawn)


func _apply_polyhaven_pbr() -> void:
	var asphalt_mat: StandardMaterial3D = _make_pbr_material(
		"asphalt_02", Vector3(0.18, 0.18, 0.18), Color(0.92, 0.92, 0.92, 1.0), 0.94
	)
	var ground_mi: MeshInstance3D = get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
	if ground_mi != null:
		ground_mi.material_override = asphalt_mat

	var wall_mat: StandardMaterial3D = _make_pbr_material(
		"beige_wall_001", Vector3(0.24, 0.24, 0.24), Color(1.0, 0.96, 0.9, 1.0), 0.88
	)
	for wall_name: String in ["WallNorth", "WallSouth", "WallWest", "WallEast"]:
		var wall_mi: MeshInstance3D = get_node_or_null(wall_name + "/MeshInstance3D") as MeshInstance3D
		if wall_mi != null:
			wall_mi.material_override = wall_mat

	# Hexagonal concrete paving plazas framing the open east stunt & driving zones.
	var paving_mat: StandardMaterial3D = _make_pbr_material(
		"hexagonal_concrete_paving", Vector3(0.32, 0.32, 0.32), Color(1.0, 0.98, 0.94, 1.0), 0.86
	)
	_spawn_courtyard_pad(Vector3(36.0, -0.005, 18.0), Vector2(22.0, 22.0), paving_mat)
	_spawn_courtyard_pad(Vector3(36.0, -0.005, -20.0), Vector2(22.0, 22.0), paving_mat)


func _make_pbr_material(
	folder_name: String,
	uv_scale: Vector3,
	tint: Color,
	roughness_val: float,
	double_sided: bool = false
) -> StandardMaterial3D:
	var base: String = PBR_PATH + folder_name + "/" + folder_name
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = load(base + "_color_1k.jpg") as Texture2D
	var normal_tex: Texture2D = load(base + "_normal_gl_1k.jpg") as Texture2D
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 1.0
	var rough_tex: Texture2D = load(base + "_roughness_1k.jpg") as Texture2D
	if rough_tex != null:
		mat.roughness = roughness_val
		mat.roughness_texture = rough_tex
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		mat.roughness = roughness_val
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = uv_scale
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _spawn_courtyard_pad(center: Vector3, size_xz: Vector2, mat: StandardMaterial3D) -> void:
	var pad: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(size_xz.x, 0.02, size_xz.y)
	box.material = mat
	pad.mesh = box
	pad.position = center
	city_root.add_child(pad)


func _build_city_district() -> void:
	# [file, grid_x, grid_z, rot_y_deg, has_box_collider, y_offset]
	var r: float = ROAD_Y_OFFSET
	var tiles: Array[Array] = [
		# North-South main avenue running wall-to-wall from Garage (gz=-2) to South Wall (gz=5)
		["road-straight-lightposts.glb", 0, -1, 0.0, false, r],
		["road-intersection.glb", 0, 0, 0.0, false, r],
		["road-straight.glb", 0, 1, 0.0, false, r],
		["road-straight-lightposts.glb", 0, 2, 0.0, false, r],
		["road-straight.glb", 0, 3, 0.0, false, r],
		["road-straight-lightposts.glb", 0, 4, 0.0, false, r],
		["road-straight.glb", 0, 5, 0.0, false, r],

		# East-West cross boulevard running cleanly across the courtyard (gx=-5..5)
		["road-straight.glb", -5, 0, 90.0, false, r],
		["road-straight-lightposts.glb", -4, 0, 90.0, false, r],
		["road-straight.glb", -3, 0, 90.0, false, r],
		["road-straight.glb", -2, 0, 90.0, false, r],
		["road-straight-lightposts.glb", -1, 0, 90.0, false, r],
		["road-straight-lightposts.glb", 1, 0, 90.0, false, r],
		["road-straight.glb", 2, 0, 90.0, false, r],
		["road-straight.glb", 3, 0, 90.0, false, r],
		["road-straight-lightposts.glb", 4, 0, 90.0, false, r],
		["road-straight.glb", 5, 0, 90.0, false, r],

		# Salim's Garage centerpiece at north end of the avenue (facing +Z)
		["building-garage.glb", 0, -2, 0.0, true, 0.0],

		# Old Town Novara buildings & parks flanking the boulevard
		["building-small-a.glb", -1, -2, 0.0, true, 0.0],
		["building-small-b.glb", 1, -2, 0.0, true, 0.0],
		["building-small-c.glb", -2, -2, 90.0, true, 0.0],
		["building-small-d.glb", 2, -2, -90.0, true, 0.0],
		["pavement-fountain.glb", -1, -1, 0.0, false, r],
		["grass-trees-tall.glb", 1, -1, 0.0, false, r],
		["grass-trees.glb", -2, -1, 45.0, false, r],
		["building-small-b.glb", 2, -1, 180.0, true, 0.0],

		# South-west cafe / shops plaza & south-east park
		["building-small-d.glb", -2, 1, 90.0, true, 0.0],
		["building-small-a.glb", -1, 1, 90.0, true, 0.0],
		["pavement.glb", 1, 1, 0.0, false, r],
		["grass-trees.glb", 1, 2, 90.0, false, r],
		["building-small-c.glb", -2, 2, 0.0, true, 0.0],
		["grass-trees-tall.glb", -1, 2, 0.0, false, r],
		["building-small-a.glb", -3, -1, 90.0, true, 0.0],
		["grass-trees.glb", -3, 1, 0.0, false, r],
		["building-small-d.glb", -1, 3, 0.0, true, 0.0],
		["grass-trees.glb", 1, 3, 180.0, false, r],
	]

	for entry: Array in tiles:
		_spawn_city_tile(
			String(entry[0]),
			int(entry[1]),
			int(entry[2]),
			float(entry[3]),
			bool(entry[4]),
			float(entry[5])
		)

	# Parked neighborhood cars (static props) and roadside cones/crates.
	_spawn_prop_car("taxi.glb", Vector3(-13.5, 0.0, 2.8), 90.0)
	_spawn_prop_car("sedan.glb", Vector3(13.5, 0.0, -2.8), -90.0)
	_spawn_small_prop("cone.glb", Vector3(-4.8, 0.0, -16.5), 1.45)
	_spawn_small_prop("cone.glb", Vector3(4.8, 0.0, -16.5), 1.45)
	_spawn_small_prop("cone.glb", Vector3(-4.8, 0.0, -12.5), 1.45)
	_spawn_small_prop("cone.glb", Vector3(4.8, 0.0, -12.5), 1.45)
	_spawn_small_prop("box.glb", Vector3(5.2, 0.0, -19.2), 1.35)
	_spawn_small_prop("box.glb", Vector3(6.4, 0.0, -18.9), 1.2)


func _spawn_city_tile(file_name: String, gx: int, gz: int, rot_deg: float, solid: bool, y_off: float) -> void:
	var scene: PackedScene = load(CITY_PATH + file_name) as PackedScene
	if scene == null:
		return
	var node: Node3D = scene.instantiate() as Node3D
	node.position = Vector3(float(gx) * TILE_SIZE, y_off, float(gz) * TILE_SIZE)
	node.rotation_degrees = Vector3(0.0, rot_deg, 0.0)
	node.scale = Vector3(TILE_SIZE, TILE_SIZE, TILE_SIZE)
	city_root.add_child(node)

	if solid:
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(float(gx) * TILE_SIZE, 5.2, float(gz) * TILE_SIZE)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		# Full facade bounds so neither player nor camera clips inside buildings.
		box.size = Vector3(TILE_SIZE * 0.98, 10.4, TILE_SIZE * 0.98)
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
	box.size = Vector3(2.2, 1.7, 4.1)
	cs.shape = box
	cs.position = Vector3(0.0, 0.85, 0.0)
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
	var ramp_mat: StandardMaterial3D = _make_pbr_material(
		"concrete_floor_worn_001", Vector3(0.28, 0.28, 0.28), Color(0.95, 0.93, 0.9, 1.0), 0.88, true
	)
	_spawn_wedge_ramp(Vector3(36.0, 0.0, 18.0), 0.0, 7.0, 2.3, 12.0, ramp_mat)
	_spawn_wedge_ramp(Vector3(36.0, 0.0, -20.0), 180.0, 7.0, 2.3, 12.0, ramp_mat)


func _spawn_wedge_ramp(
	pos: Vector3, yaw_deg: float, width: float, height: float, length: float, mat: StandardMaterial3D
) -> void:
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
	st.set_material(mat)
	_add_quad(st, pts[0], pts[4], pts[5], pts[1])
	_add_quad(st, pts[2], pts[3], pts[5], pts[4])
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
