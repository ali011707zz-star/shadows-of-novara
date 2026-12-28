class_name CityChunkBuilder
extends RefCounted
## Incremental, frame-budgeted builder for a single 256m x 256m Novara city chunk.
## Batches visuals into MultiMeshInstance3D (low draw calls), separates visual meshes from
## StaticBody3D colliders, and supports smooth Bayer-dither fade-in/out transitions.

const FADE_SHADER: Shader = preload("res://src/world/fade_building.gdshader")
const ASPHALT_SHADER: Shader = preload("res://src/world/eye_friendly_asphalt.gdshader")

const STYLE_DEFS: Dictionary = {
	"glass_tower":     [Color(0.28, 0.42, 0.56), Color(0.10, 0.22, 0.34), 0.24, 0.42, 0.85],
	"modern_concrete": [Color(0.68, 0.70, 0.74), Color(0.14, 0.20, 0.26), 0.74, 0.10, 0.45],
	"steel_office":    [Color(0.42, 0.48, 0.56), Color(0.12, 0.20, 0.28), 0.46, 0.36, 0.65],
	"terracotta_shop": [Color(0.78, 0.52, 0.40), Color(0.16, 0.18, 0.22), 0.80, 0.04, 0.38],
	"plaster_warm":    [Color(0.86, 0.80, 0.70), Color(0.15, 0.19, 0.24), 0.82, 0.04, 0.36],
	"sand_apt":        [Color(0.80, 0.73, 0.60), Color(0.14, 0.18, 0.22), 0.84, 0.03, 0.34],
	"industrial_bay":  [Color(0.50, 0.52, 0.55), Color(0.14, 0.16, 0.18), 0.76, 0.22, 0.22],
	"concrete_dark":   [Color(0.38, 0.40, 0.44), Color(0.12, 0.16, 0.20), 0.78, 0.18, 0.28],
}

static var _shared_asphalt_mat: ShaderMaterial = null
static var _shared_sidewalk_mat: StandardMaterial3D = null
static var _shared_lamp_mat: StandardMaterial3D = null
static var _shared_foliage_mat: StandardMaterial3D = null
static var _shared_trunk_mat: StandardMaterial3D = null
static var _shared_awning_mat: StandardMaterial3D = null
static var _shared_bus_mat: StandardMaterial3D = null
static var _unit_box: BoxMesh = null
static var _unit_cyl: CylinderMesh = null
static var _unit_sphere: SphereMesh = null

var coord: Vector2i
var root: Node3D = null
var chunk_data: Dictionary = {}
var fade_materials: Array[ShaderMaterial] = []
var fade_progress: float = 0.0
var is_complete: bool = false

var _stage: int = 0
var _collider_body: StaticBody3D = null
var _bldg_col_idx: int = 0
var _landmark_idx: int = 0
var _ramp_idx: int = 0
var _landmarks_spawned: int = 0
var _vis_range_end: float = 420.0
var _asset_getter: Callable = Callable()

static func _ensure_shared() -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	if _unit_cyl == null:
		_unit_cyl = CylinderMesh.new()
		_unit_cyl.top_radius = 0.5
		_unit_cyl.bottom_radius = 0.5
		_unit_cyl.height = 1.0
		_unit_cyl.radial_segments = 8
	if _unit_sphere == null:
		_unit_sphere = SphereMesh.new()
		_unit_sphere.radius = 0.5
		_unit_sphere.height = 1.0
		_unit_sphere.radial_segments = 8
		_unit_sphere.rings = 5
	if _shared_asphalt_mat == null:
		_shared_asphalt_mat = ShaderMaterial.new()
		_shared_asphalt_mat.shader = ASPHALT_SHADER
	if _shared_sidewalk_mat == null:
		_shared_sidewalk_mat = StandardMaterial3D.new()
		_shared_sidewalk_mat.albedo_color = Color(0.70, 0.68, 0.63)
		_shared_sidewalk_mat.roughness = 0.88
	if _shared_lamp_mat == null:
		_shared_lamp_mat = StandardMaterial3D.new()
		_shared_lamp_mat.albedo_color = Color(0.24, 0.26, 0.30)
		_shared_lamp_mat.metallic = 0.55
		_shared_lamp_mat.roughness = 0.42
	if _shared_foliage_mat == null:
		_shared_foliage_mat = StandardMaterial3D.new()
		_shared_foliage_mat.albedo_color = Color(0.22, 0.46, 0.20)
		_shared_foliage_mat.roughness = 0.86
	if _shared_trunk_mat == null:
		_shared_trunk_mat = StandardMaterial3D.new()
		_shared_trunk_mat.albedo_color = Color(0.34, 0.24, 0.16)
		_shared_trunk_mat.roughness = 0.92
	if _shared_awning_mat == null:
		_shared_awning_mat = StandardMaterial3D.new()
		_shared_awning_mat.albedo_color = Color(0.72, 0.22, 0.18)
		_shared_awning_mat.roughness = 0.72
	if _shared_bus_mat == null:
		_shared_bus_mat = StandardMaterial3D.new()
		_shared_bus_mat.albedo_color = Color(0.18, 0.44, 0.68)
		_shared_bus_mat.roughness = 0.32
		_shared_bus_mat.metallic = 0.35

func _init(c: Vector2i, data: Dictionary, vis_end: float = 420.0, asset_getter: Callable = Callable()) -> void:
	_ensure_shared()
	coord = c
	chunk_data = data
	_vis_range_end = vis_end
	_asset_getter = asset_getter
	root = Node3D.new()
	root.name = "Chunk_%d_%d" % [c.x, c.y]

## Advances incremental construction while strictly respecting `node_budget` (<= 50 nodes/frame).
## Returns number of scene nodes created during this step.
func step_build(node_budget: int) -> int:
	if is_complete:
		return 0
	var created: int = 0
	if _stage == 0:
		created += _build_roads_and_sidewalks()
		_stage = 1
		if created >= node_budget:
			return created
	if _stage == 1:
		created += _build_buildings_visuals()
		_stage = 2
		if created >= node_budget:
			return created
	if _stage == 2:
		created += _build_props_visuals()
		_stage = 3
		if created >= node_budget:
			return created
	if _stage == 3:
		created += _build_building_colliders(maxi(node_budget - created, 8))
		if _bldg_col_idx >= (chunk_data.get("buildings", []) as Array).size():
			_stage = 4
		if created >= node_budget:
			return created
	if _stage == 4:
		created += _build_real_landmarks(maxi(node_budget - created, 2))
		if _landmark_idx >= (chunk_data.get("landmarks_3d", []) as Array).size():
			_stage = 5
		if created >= node_budget:
			return created
	if _stage == 5:
		created += _build_stunt_ramps()
		_stage = 6
		is_complete = true
	return created

func _build_roads_and_sidewalks() -> int:
	var roads: Array = chunk_data.get("roads", []) as Array
	if roads.is_empty():
		return 0
	var mm_road: MultiMesh = MultiMesh.new()
	mm_road.transform_format = MultiMesh.TRANSFORM_3D
	mm_road.mesh = _unit_box
	mm_road.instance_count = roads.size()

	var mm_sw: MultiMesh = MultiMesh.new()
	mm_sw.transform_format = MultiMesh.TRANSFORM_3D
	mm_sw.mesh = _unit_box
	mm_sw.instance_count = roads.size() * 2

	for i: int in range(roads.size()):
		var r: Array = roads[i] as Array
		var x1: float = float(r[0])
		var z1: float = float(r[1])
		var x2: float = float(r[2])
		var z2: float = float(r[3])
		var rw: float = float(r[4])
		var dx: float = x2 - x1
		var dz: float = z2 - z1
		var seg_l: float = maxf(Vector2(dx, dz).length(), 1.0) + 3.0
		var ang: float = atan2(dx, dz)
		var mx: float = 0.5 * (x1 + x2)
		var mz: float = 0.5 * (z1 + z2)
		var basis_r: Basis = Basis(Vector3.UP, ang).scaled(Vector3(rw, 0.04, seg_l))
		mm_road.set_instance_transform(i, Transform3D(basis_r, Vector3(mx, 0.025, mz)))

		# Raised curb sidewalks flanking each road segment
		var nx: float = -dz / maxf(Vector2(dx, dz).length(), 0.01)
		var nz: float = dx / maxf(Vector2(dx, dz).length(), 0.01)
		var sw_w: float = 2.4
		var off: float = rw * 0.5 + sw_w * 0.5
		var basis_s: Basis = Basis(Vector3.UP, ang).scaled(Vector3(sw_w, 0.10, seg_l))
		mm_sw.set_instance_transform(i * 2, Transform3D(basis_s, Vector3(mx + nx * off, 0.06, mz + nz * off)))
		mm_sw.set_instance_transform(i * 2 + 1, Transform3D(basis_s, Vector3(mx - nx * off, 0.06, mz - nz * off)))

	var mmi_r: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi_r.name = "RoadsVisual"
	mmi_r.multimesh = mm_road
	mmi_r.material_override = _shared_asphalt_mat
	mmi_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi_r)

	var mmi_s: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi_s.name = "SidewalksVisual"
	mmi_s.multimesh = mm_sw
	mmi_s.material_override = _shared_sidewalk_mat
	mmi_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi_s.visibility_range_end = _vis_range_end * 0.82
	root.add_child(mmi_s)
	return 2

func _build_buildings_visuals() -> int:
	var bldgs: Array = chunk_data.get("buildings", []) as Array
	if bldgs.is_empty():
		return 0
	var by_style: Dictionary = {}
	var awnings: Array[Transform3D] = []
	var spires: Array[Transform3D] = []

	for b_var: Variant in bldgs:
		var b: Array = b_var as Array
		var cx: float = float(b[0])
		var cz: float = float(b[1])
		var bw: float = float(b[2])
		var bd: float = float(b[3])
		var bh: float = float(b[4])
		var ang: float = float(b[5])
		var style: String = String(b[6])
		var has_awning: int = int(b[8])
		var roof_type: int = int(b[9])
		if not by_style.has(style):
			by_style[style] = []
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, -ang).scaled(Vector3(bw, bh, bd)), Vector3(cx, bh * 0.5, cz))
		(by_style[style] as Array).append(xf)
		if has_awning == 1:
			var a_xf: Transform3D = Transform3D(Basis(Vector3.UP, -ang).scaled(Vector3(bw + 1.4, 0.35, bd + 1.4)), Vector3(cx, 3.35, cz))
			awnings.append(a_xf)
		if roof_type == 2:
			var s_xf: Transform3D = Transform3D(Basis(Vector3.UP, -ang).scaled(Vector3(bw * 0.35, 7.5, bd * 0.35)), Vector3(cx, bh + 3.75, cz))
			spires.append(s_xf)

	var created: int = 0
	for style_key: String in by_style.keys():
		var xfs: Array = by_style[style_key] as Array
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _unit_box
		mm.instance_count = xfs.size()
		for i: int in range(xfs.size()):
			mm.set_instance_transform(i, xfs[i] as Transform3D)

		var def: Array = STYLE_DEFS.get(style_key, STYLE_DEFS["plaster_warm"]) as Array
		var smat: ShaderMaterial = ShaderMaterial.new()
		smat.shader = FADE_SHADER
		smat.set_shader_parameter("base_color", def[0] as Color)
		smat.set_shader_parameter("window_color", def[1] as Color)
		smat.set_shader_parameter("roughness_val", float(def[2]))
		smat.set_shader_parameter("metallic_val", float(def[3]))
		smat.set_shader_parameter("glass_ratio", float(def[4]))
		smat.set_shader_parameter("fade_alpha", 0.0)
		smat.set_shader_parameter("dist_fade_start", _vis_range_end * 0.72)
		smat.set_shader_parameter("dist_fade_end", _vis_range_end)
		fade_materials.append(smat)

		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "Bldgs_%s" % style_key
		mmi.multimesh = mm
		mmi.material_override = smat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.visibility_range_end = _vis_range_end + 40.0
		root.add_child(mmi)
		created += 1

	if not awnings.is_empty():
		var mm_a: MultiMesh = MultiMesh.new()
		mm_a.transform_format = MultiMesh.TRANSFORM_3D
		mm_a.mesh = _unit_box
		mm_a.instance_count = awnings.size()
		for i: int in range(awnings.size()):
			mm_a.set_instance_transform(i, awnings[i])
		var mmi_a: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi_a.name = "ShopAwnings"
		mmi_a.multimesh = mm_a
		mmi_a.material_override = _shared_awning_mat
		mmi_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi_a.visibility_range_end = 190.0
		root.add_child(mmi_a)
		created += 1

	if not spires.is_empty():
		var mm_sp: MultiMesh = MultiMesh.new()
		mm_sp.transform_format = MultiMesh.TRANSFORM_3D
		mm_sp.mesh = _unit_box
		mm_sp.instance_count = spires.size()
		for i: int in range(spires.size()):
			mm_sp.set_instance_transform(i, spires[i])
		var mmi_sp: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi_sp.name = "RoofSpires"
		mmi_sp.multimesh = mm_sp
		mmi_sp.material_override = _shared_lamp_mat
		mmi_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi_sp.visibility_range_end = _vis_range_end
		root.add_child(mmi_sp)
		created += 1

	return created

func _build_props_visuals() -> int:
	var props: Array = chunk_data.get("props", []) as Array
	if props.is_empty():
		return 0
	var lamp_xfs: Array[Transform3D] = []
	var trunk_xfs: Array[Transform3D] = []
	var crown_xfs: Array[Transform3D] = []
	var bus_xfs: Array[Transform3D] = []

	for p_var: Variant in props:
		var p: Array = p_var as Array
		var kind: String = String(p[0])
		var px: float = float(p[1])
		var pz: float = float(p[2])
		var v: float = float(p[3])
		if kind == "lamp" or kind == "traffic_light":
			lamp_xfs.append(Transform3D(Basis().scaled(Vector3(0.22, 6.2, 0.22)), Vector3(px, 3.1, pz)))
		elif kind == "tree":
			var sc: float = clampf(v, 0.85, 1.35)
			trunk_xfs.append(Transform3D(Basis().scaled(Vector3(0.45 * sc, 2.8 * sc, 0.45 * sc)), Vector3(px, 1.4 * sc, pz)))
			crown_xfs.append(Transform3D(Basis().scaled(Vector3(3.6 * sc, 3.8 * sc, 3.6 * sc)), Vector3(px, 4.1 * sc, pz)))
		elif kind == "bus_stop":
			bus_xfs.append(Transform3D(Basis(Vector3.UP, v).scaled(Vector3(1.8, 2.6, 4.4)), Vector3(px, 1.3, pz)))

	var created: int = 0
	if not lamp_xfs.is_empty():
		created += _add_prop_mm("StreetLamps", _unit_cyl, lamp_xfs, _shared_lamp_mat, 180.0)
	if not trunk_xfs.is_empty():
		created += _add_prop_mm("TreeTrunks", _unit_cyl, trunk_xfs, _shared_trunk_mat, 220.0)
		created += _add_prop_mm("TreeCrowns", _unit_sphere, crown_xfs, _shared_foliage_mat, 240.0)
	if not bus_xfs.is_empty():
		created += _add_prop_mm("BusStops", _unit_box, bus_xfs, _shared_bus_mat, 190.0)
	return created

func _add_prop_mm(nm: String, mesh: Mesh, xfs: Array[Transform3D], mat: Material, vis_end: float) -> int:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i: int in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = vis_end
	root.add_child(mmi)
	return 1

func _build_building_colliders(budget: int) -> int:
	var bldgs: Array = chunk_data.get("buildings", []) as Array
	if bldgs.is_empty():
		return 0
	var created: int = 0
	if _collider_body == null:
		_collider_body = StaticBody3D.new()
		_collider_body.name = "ChunkBuildingColliders"
		_collider_body.collision_layer = 1
		_collider_body.collision_mask = 0
		root.add_child(_collider_body)
		created += 1

	var limit: int = mini(_bldg_col_idx + maxi(budget, 1), bldgs.size())
	while _bldg_col_idx < limit:
		var b: Array = bldgs[_bldg_col_idx] as Array
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(float(b[2]), float(b[4]), float(b[3]))
		cs.shape = bs
		cs.transform = Transform3D(Basis(Vector3.UP, -float(b[5])), Vector3(float(b[0]), float(b[4]) * 0.5, float(b[1])))
		_collider_body.add_child(cs)
		_bldg_col_idx += 1
		created += 1
	return created

func set_fade_alpha(alpha: float) -> void:
	fade_progress = clampf(alpha, 0.0, 1.0)
	for sm: ShaderMaterial in fade_materials:
		sm.set_shader_parameter("fade_alpha", fade_progress)

func set_night_emission(level: float) -> void:
	for sm: ShaderMaterial in fade_materials:
		sm.set_shader_parameter("night_emission", level)

func set_visibility_end(vis_end: float) -> void:
	_vis_range_end = vis_end
	for sm: ShaderMaterial in fade_materials:
		sm.set_shader_parameter("dist_fade_start", vis_end * 0.72)
		sm.set_shader_parameter("dist_fade_end", vis_end)

func _build_real_landmarks(budget: int) -> int:
	var items: Array = chunk_data.get("landmarks_3d", []) as Array
	if items.is_empty():
		return 0
	var created: int = 0
	if _collider_body == null:
		_collider_body = StaticBody3D.new()
		_collider_body.name = "ChunkBuildingColliders"
		_collider_body.collision_layer = 1
		_collider_body.collision_mask = 0
		root.add_child(_collider_body)
		created += 1
	var max_items: int = maxi(mini(budget / 2, 3), 1)
	var limit: int = mini(_landmark_idx + max_items, items.size())
	while _landmark_idx < limit:
		var n: int = ChunkLandmarkSpawner.spawn_landmark_item(root, _collider_body, items[_landmark_idx] as Array, _vis_range_end, _asset_getter)
		if n > 0:
			_landmarks_spawned += 1
			created += n
		_landmark_idx += 1
	return created

func _build_stunt_ramps() -> int:
	var ramps: Array = chunk_data.get("ramps", []) as Array
	var created: int = 0
	while _ramp_idx < ramps.size():
		created += ChunkLandmarkSpawner.spawn_stunt_ramp(root, ramps[_ramp_idx] as Array)
		_ramp_idx += 1
	return created

func get_landmark_count() -> int:
	return _landmarks_spawned
