class_name NovaraBuilder
extends RefCounted
## Builds the large 440m x 440m multi-district City of Novara using:
## - Batched Poly Haven 1K PBR meshes (planar world-metre UVs, ~16 total world draw calls!)
## - 5 Distinct Districts: Old Town & Salim's Garage, Downtown Skyline, West Residential,
##   East Grand Central Park, South Industrial Freight Yard + 1.36km Outer Ring Highway
## - Distance-culled gridfall (MIT) street furniture & Google Poly (CC-BY) real trees.
## NOTE: Zero static prop cars — all city vehicles are live drivable RaycastVehicles!

const PBR_DIR: String = "res://src/assets/cc0/polyhaven_pbr/"
const PROPS_DIR: String = "res://src/assets/mit/gridfall_props/"
const TREES_DIR: String = "res://src/assets/cc_by/trees/"

var _root: Node3D
var _mats: Dictionary = {}
var _batches: Dictionary = {}


func build(root: Node3D) -> void:
	_root = root
	_batches.clear()
	_init_materials()
	_build_city_road_network()
	_build_city_sidewalks()
	_build_salim_garage()
	_build_old_town_buildings()
	_build_east_stunt_courtyard()
	NovaraDistricts.build_all(self)
	_flush_batches()
	_place_street_furniture()
	_place_trees()


func get_material(key: String) -> StandardMaterial3D:
	return _mats.get(key) as StandardMaterial3D


func add_box_public(center: Vector3, size: Vector3, mat_key: String, uv_tile_m: float = 4.0, collide: bool = false, yaw_deg: float = 0.0) -> void:
	_add_box(center, size, _mats[mat_key] as StandardMaterial3D, uv_tile_m, collide, yaw_deg)


func add_building_public(center: Vector3, size: Vector3, wall_key: String, awning_key: String) -> void:
	_build_detailed_building(center, size, wall_key, awning_key)


func spawn_ramp_public(pos: Vector3, yaw_deg: float, width: float, height: float, length: float) -> void:
	_spawn_wedge_ramp(pos, yaw_deg, width, height, length)


func add_skyscraper(center: Vector3, size: Vector3, wall_key: String, has_spire: bool) -> void:
	_add_box(center, size, _mats[wall_key] as StandardMaterial3D, 5.0, true)
	var roof_y: float = center.y + size.y * 0.5
	_add_box(Vector3(center.x, roof_y + 0.4, center.z), Vector3(size.x + 0.5, 0.8, size.z + 0.5), _mats["trim"] as StandardMaterial3D, 4.0)
	_add_box(Vector3(center.x, roof_y + 1.8, center.z), Vector3(size.x * 0.62, 2.8, size.z * 0.62), _mats["metal"] as StandardMaterial3D, 3.5)
	if has_spire:
		_add_box(Vector3(center.x, roof_y + 7.2, center.z), Vector3(0.45, 9.0, 0.45), _mats["metal"] as StandardMaterial3D, 2.0)
	# Illuminated lobby band + reflective glass curtain wall strips every 4.2m floor.
	var lobby_y: float = 2.6
	_add_box(Vector3(center.x, lobby_y, center.z + size.z * 0.5 + 0.06), Vector3(size.x * 0.78, 3.8, 0.14), _mats["window_lit"] as StandardMaterial3D, 3.0)
	_add_box(Vector3(center.x, lobby_y, center.z - size.z * 0.5 - 0.06), Vector3(size.x * 0.78, 3.8, 0.14), _mats["window_lit"] as StandardMaterial3D, 3.0)
	var floors: int = int(size.y / 4.2)
	for fl: int in range(1, floors):
		var wy: float = 2.6 + float(fl) * 4.1
		if wy > roof_y - 1.6:
			break
		var w_mat: StandardMaterial3D = _mats["window_lit"] as StandardMaterial3D if (fl % 4 == 0) else _mats["window_glass"] as StandardMaterial3D
		_add_box(Vector3(center.x, wy, center.z + size.z * 0.5 + 0.05), Vector3(size.x * 0.84, 2.1, 0.12), w_mat, 3.5)
		_add_box(Vector3(center.x, wy, center.z - size.z * 0.5 - 0.05), Vector3(size.x * 0.84, 2.1, 0.12), w_mat, 3.5)
		_add_box(Vector3(center.x + size.x * 0.5 + 0.05, wy, center.z), Vector3(0.12, 2.1, size.z * 0.84), w_mat, 3.5)
		_add_box(Vector3(center.x - size.x * 0.5 - 0.05, wy, center.z), Vector3(0.12, 2.1, size.z * 0.84), w_mat, 3.5)


func _init_materials() -> void:
	_mats["asphalt"] = _load_pbr("asphalt_02", Color(0.92, 0.92, 0.94), 0.94, 0.0)
	_mats["sidewalk"] = _load_pbr("concrete_floor_02", Color(0.98, 0.96, 0.92), 0.90, 0.0)
	_mats["plaza"] = _load_pbr("hexagonal_concrete_paving", Color(1.0, 0.98, 0.94), 0.86, 0.0)
	_mats["ramp"] = _load_pbr("concrete_floor_worn_001", Color(0.94, 0.92, 0.88), 0.88, 0.0, true)
	_mats["grass"] = _load_pbr("leafy_grass", Color(0.95, 0.98, 0.88), 0.96, 0.0)
	_mats["wall_beige"] = _load_pbr("beige_wall_001", Color(1.0, 0.95, 0.86), 0.88, 0.0)
	_mats["wall_plaster"] = _load_pbr("painted_plaster_wall", Color(0.97, 0.91, 0.82), 0.90, 0.0)
	_mats["wall_brick"] = _load_pbr("red_brick_03", Color(0.94, 0.84, 0.78), 0.90, 0.0)
	_mats["wall_concrete"] = _load_pbr("concrete_floor_worn_001", Color(0.84, 0.82, 0.78), 0.88, 0.0)
	_mats["roof"] = _load_pbr("grey_roof_tiles_02", Color(0.86, 0.84, 0.80), 0.92, 0.0)
	_mats["metal"] = _load_pbr("metal_plate", Color(0.76, 0.78, 0.82), 0.42, 0.72)
	_mats["window_glass"] = _make_simple_mat(Color(0.08, 0.14, 0.19), 0.88, 0.06)
	var lit: StandardMaterial3D = _make_simple_mat(Color(0.18, 0.16, 0.13), 0.45, 0.14)
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.84, 0.56)
	lit.emission_energy_multiplier = 0.48
	_mats["window_lit"] = lit
	_mats["trim"] = _make_simple_mat(Color(0.82, 0.76, 0.68), 0.0, 0.85)
	_mats["frame"] = _make_simple_mat(Color(0.18, 0.17, 0.16), 0.35, 0.55)
	_mats["paint_white"] = _make_simple_mat(Color(0.92, 0.91, 0.88), 0.0, 0.88)
	_mats["paint_yellow"] = _make_simple_mat(Color(0.92, 0.74, 0.24), 0.0, 0.86)
	_mats["awning_green"] = _make_simple_mat(Color(0.16, 0.38, 0.28), 0.0, 0.92)
	_mats["awning_red"] = _make_simple_mat(Color(0.56, 0.22, 0.18), 0.0, 0.92)


func _make_simple_mat(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	return m


func _load_pbr(folder: String, tint: Color, rough: float, metal: float, double_sided: bool = false) -> StandardMaterial3D:
	var base: String = PBR_DIR + folder + "/" + folder
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = load(base + "_color_1k.jpg") as Texture2D
	var n_tex: Texture2D = load(base + "_normal_gl_1k.jpg") as Texture2D
	if n_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = n_tex
	var r_tex: Texture2D = load(base + "_roughness_1k.jpg") as Texture2D
	if r_tex != null:
		mat.roughness = rough
		mat.roughness_texture = r_tex
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		mat.roughness = rough
	mat.metallic = metal
	mat.uv1_triplanar = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _get_batch(mat: StandardMaterial3D) -> SurfaceTool:
	var id: int = mat.get_instance_id()
	if not _batches.has(id):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mat)
		_batches[id] = st
	return _batches[id] as SurfaceTool


func _flush_batches() -> void:
	for key: Variant in _batches.keys():
		var st: SurfaceTool = _batches[key] as SurfaceTool
		st.generate_normals()
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = st.commit()
		_root.add_child(mi)
	_batches.clear()


func _add_box(center: Vector3, size: Vector3, mat: StandardMaterial3D, uv_tile_m: float = 4.0, collide: bool = false, yaw_deg: float = 0.0) -> void:
	var st: SurfaceTool = _get_batch(mat)
	var xform: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), center)
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var t: float = maxf(uv_tile_m, 0.5)
	_quad_uv(st, xform * Vector3(-hx, hy, -hz), xform * Vector3(hx, hy, -hz), xform * Vector3(hx, hy, hz), xform * Vector3(-hx, hy, hz), size.x / t, size.z / t)
	_quad_uv(st, xform * Vector3(-hx, -hy, hz), xform * Vector3(-hx, hy, hz), xform * Vector3(hx, hy, hz), xform * Vector3(hx, -hy, hz), size.x / t, size.y / t)
	_quad_uv(st, xform * Vector3(hx, -hy, -hz), xform * Vector3(hx, hy, -hz), xform * Vector3(-hx, hy, -hz), xform * Vector3(-hx, -hy, -hz), size.x / t, size.y / t)
	_quad_uv(st, xform * Vector3(hx, -hy, hz), xform * Vector3(hx, hy, hz), xform * Vector3(hx, hy, -hz), xform * Vector3(hx, -hy, -hz), size.z / t, size.y / t)
	_quad_uv(st, xform * Vector3(-hx, -hy, -hz), xform * Vector3(-hx, hy, -hz), xform * Vector3(-hx, hy, hz), xform * Vector3(-hx, -hy, hz), size.z / t, size.y / t)
	if collide:
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = center
		body.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size
		cs.shape = box
		body.add_child(cs)
		_root.add_child(body)


func _quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: float, v: float) -> void:
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(u, 0.0)); st.add_vertex(b)
	st.set_uv(Vector2(u, v)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(u, v)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, v)); st.add_vertex(d)


func _build_city_road_network() -> void:
	var asphalt: StandardMaterial3D = _mats["asphalt"] as StandardMaterial3D
	var py: StandardMaterial3D = _mats["paint_yellow"] as StandardMaterial3D
	var pw: StandardMaterial3D = _mats["paint_white"] as StandardMaterial3D
	# 5 North-South Avenues (x = -170, -70, 0 [split at Garage], +70, +170) & 5 East-West Avenues.
	for ax: float in [-170.0, -70.0, 70.0, 170.0]:
		var w: float = 16.0 if absf(ax) > 120.0 else 14.0
		_add_box(Vector3(ax, -0.04, 0.0), Vector3(w, 0.1, 356.0), asphalt, 5.5)
		for sx: float in [-0.20, 0.20]:
			_add_box(Vector3(ax + sx, 0.015, 0.0), Vector3(0.12, 0.01, 326.0), py, 2.0)
	# Central Grand Avenue (x = 0): runs south from Garage forecourt (-15..+177) & north (-70..-177).
	_add_box(Vector3(0.0, -0.04, 81.0), Vector3(13.0, 0.1, 192.0), asphalt, 5.5)
	_add_box(Vector3(0.0, -0.04, -124.0), Vector3(13.0, 0.1, 108.0), asphalt, 5.5)
	for sx: float in [-0.18, 0.18]:
		_add_box(Vector3(sx, 0.015, 88.0), Vector3(0.11, 0.01, 152.0), py, 2.0)
		_add_box(Vector3(sx, 0.015, -122.0), Vector3(0.11, 0.01, 86.0), py, 2.0)
	for az: float in [-170.0, -70.0, 0.0, 70.0, 170.0]:
		var w: float = 16.0 if absf(az) > 120.0 else 14.0
		_add_box(Vector3(0.0, -0.04, az), Vector3(356.0, 0.1, w), asphalt, 5.5)
		for sz: float in [-0.20, 0.20]:
			_add_box(Vector3(0.0, 0.015, az + sz), Vector3(326.0, 0.01, 0.12), py, 2.0)
	# Zebra crosswalks at key Old Town & Boulevard intersections.
	for ix: float in [-70.0, 0.0, 70.0]:
		for iz: float in [-70.0, 0.0, 70.0]:
			for i: int in range(-4, 5):
				var off: float = float(i) * 1.15
				_add_box(Vector3(ix + off, 0.016, iz + 8.0), Vector3(0.45, 0.01, 2.4), pw, 2.0)
				_add_box(Vector3(ix + off, 0.016, iz - 8.0), Vector3(0.45, 0.01, 2.4), pw, 2.0)
				_add_box(Vector3(ix + 8.0, 0.016, iz + off), Vector3(2.4, 0.01, 0.45), pw, 2.0)
				_add_box(Vector3(ix - 8.0, 0.016, iz + off), Vector3(2.4, 0.01, 0.45), pw, 2.0)


func _build_city_sidewalks() -> void:
	var sw: StandardMaterial3D = _mats["sidewalk"] as StandardMaterial3D
	var pl: StandardMaterial3D = _mats["plaza"] as StandardMaterial3D
	var gr: StandardMaterial3D = _mats["grass"] as StandardMaterial3D
	# Build all 16 city block sidewalk slabs cleanly inside the road grid!
	var x_spans: Array = [[-161.0, -78.0], [-62.0, -7.5], [7.5, 62.0], [78.0, 161.0]]
	var z_spans: Array = [[-161.0, -78.0], [-62.0, -7.5], [7.5, 62.0], [78.0, 161.0]]
	for xs: Array in x_spans:
		for zs: Array in z_spans:
			var cx: float = (float(xs[0]) + float(xs[1])) * 0.5
			var cz: float = (float(zs[0]) + float(zs[1])) * 0.5
			var sx: float = float(xs[1]) - float(xs[0])
			var sz: float = float(zs[1]) - float(zs[0])
			# Keep Salim's Garage north bay pad connected cleanly.
			_add_box(Vector3(cx, 0.06, cz), Vector3(sx, 0.12, sz), sw, 4.8, true)
	# Bridge behind Salim's Garage (x in [-7.5..+7.5], z in [-62..-19.5]) so garage stands on solid slab.
	_add_box(Vector3(0.0, 0.06, -40.75), Vector3(15.0, 0.12, 42.5), sw, 4.8, true)
	# Classic Old Town plazas & garage forecourt.
	_add_box(Vector3(-18.0, 0.125, -18.0), Vector3(18.0, 0.02, 18.0), pl, 3.2)
	_add_box(Vector3(19.0, 0.125, 19.0), Vector3(16.0, 0.02, 16.0), gr, 4.0)
	_add_box(Vector3(-20.0, 0.125, 28.0), Vector3(16.0, 0.02, 16.0), gr, 4.0)
	_add_box(Vector3(0.0, 0.015, -16.8), Vector3(15.0, 0.03, 5.2), pl, 3.0)


func _build_salim_garage() -> void:
	var brick: StandardMaterial3D = _mats["wall_brick"] as StandardMaterial3D
	var conc: StandardMaterial3D = _mats["wall_concrete"] as StandardMaterial3D
	var metal: StandardMaterial3D = _mats["metal"] as StandardMaterial3D
	var roof: StandardMaterial3D = _mats["roof"] as StandardMaterial3D
	var dark: StandardMaterial3D = _mats["frame"] as StandardMaterial3D
	_add_box(Vector3(0.0, 3.4, -24.5), Vector3(15.2, 6.8, 10.6), conc, 4.0, true)
	_add_box(Vector3(0.0, 6.95, -24.5), Vector3(15.6, 0.35, 11.0), roof, 4.0)
	_add_box(Vector3(0.0, 2.0, -19.1), Vector3(7.4, 4.0, 0.2), dark, 2.0)
	_add_box(Vector3(0.0, 2.75, -19.02), Vector3(7.0, 2.5, 0.12), metal, 2.5)
	_add_box(Vector3(-5.6, 3.4, -19.1), Vector3(3.8, 6.8, 0.35), brick, 3.5)
	_add_box(Vector3(5.6, 3.4, -19.1), Vector3(3.8, 6.8, 0.35), brick, 3.5)
	_add_box(Vector3(0.0, 4.45, -17.9), Vector3(15.8, 0.28, 2.8), metal, 3.0)
	_add_box(Vector3(0.0, 4.0, -18.8), Vector3(5.8, 0.12, 0.18), _mats["window_lit"] as StandardMaterial3D, 2.0)


func _build_old_town_buildings() -> void:
	var specs: Array = [
		[Vector3(-19.0, 6.0, -35.0), Vector3(15.0, 12.0, 11.0), "wall_beige", "awning_green"],
		[Vector3(19.0, 5.5, -24.0), Vector3(14.0, 11.0, 12.0), "wall_plaster", "awning_red"],
		[Vector3(40.0, 7.0, -40.0), Vector3(18.0, 14.0, 14.0), "wall_beige", ""],
		[Vector3(-42.0, 6.5, -20.0), Vector3(14.0, 13.0, 15.0), "wall_brick", "awning_green"],
		[Vector3(-19.0, 5.0, 14.0), Vector3(14.0, 10.0, 10.0), "wall_plaster", "awning_red"],
		[Vector3(-44.0, 7.5, 16.0), Vector3(15.0, 15.0, 13.0), "wall_beige", ""],
		[Vector3(-18.0, 6.0, 46.0), Vector3(16.0, 12.0, 12.0), "wall_brick", "awning_green"],
		[Vector3(18.0, 5.5, 46.0), Vector3(14.0, 11.0, 11.0), "wall_plaster", "awning_red"],
		[Vector3(46.0, 7.5, -18.0), Vector3(14.0, 15.0, 14.0), "wall_beige", ""],
		[Vector3(-46.0, 6.5, 44.0), Vector3(14.0, 13.0, 14.0), "wall_concrete", ""],
		[Vector3(0.0, 7.0, -48.0), Vector3(16.0, 14.0, 12.0), "wall_plaster", "awning_green"],
	]
	for sp: Array in specs:
		_build_detailed_building(sp[0] as Vector3, sp[1] as Vector3, String(sp[2]), String(sp[3]))


func _build_detailed_building(center: Vector3, size: Vector3, wall_key: String, awning_key: String) -> void:
	_add_box(center, size, _mats[wall_key] as StandardMaterial3D, 4.2, true)
	var roof_y: float = center.y + size.y * 0.5
	_add_box(Vector3(center.x, roof_y + 0.25, center.z), Vector3(size.x + 0.4, 0.5, size.z + 0.4), _mats["trim"] as StandardMaterial3D, 3.5)
	_add_box(Vector3(center.x, roof_y + 0.52, center.z), Vector3(size.x - 0.8, 0.16, size.z - 0.8), _mats["roof"] as StandardMaterial3D, 4.0)
	var w_glass: StandardMaterial3D = _mats["window_glass"] as StandardMaterial3D
	var w_lit: StandardMaterial3D = _mats["window_lit"] as StandardMaterial3D
	var floors: int = maxi(int(size.y / 3.4), 2)
	for fl: int in range(floors):
		var wy: float = 2.0 + float(fl) * 3.2
		if wy > roof_y - 1.2:
			break
		var wm: StandardMaterial3D = w_lit if fl == 0 else w_glass
		_add_box(Vector3(center.x, wy, center.z + size.z * 0.5 + 0.05), Vector3(size.x * 0.72, 1.5, 0.12), wm, 2.5)
		_add_box(Vector3(center.x, wy, center.z - size.z * 0.5 - 0.05), Vector3(size.x * 0.72, 1.5, 0.12), wm, 2.5)
		_add_box(Vector3(center.x + size.x * 0.5 + 0.05, wy, center.z), Vector3(0.12, 1.5, size.z * 0.72), wm, 2.5)
		_add_box(Vector3(center.x - size.x * 0.5 - 0.05, wy, center.z), Vector3(0.12, 1.5, size.z * 0.72), wm, 2.5)
	if not awning_key.is_empty():
		_add_box(Vector3(center.x, 3.2, center.z + size.z * 0.5 + 0.9), Vector3(size.x * 0.65, 0.18, 1.8), _mats[awning_key] as StandardMaterial3D, 2.0)


func _build_east_stunt_courtyard() -> void:
	_add_box(Vector3(42.0, 0.125, 28.0), Vector3(22.0, 0.02, 26.0), _mats["plaza"] as StandardMaterial3D, 3.2)
	_spawn_wedge_ramp(Vector3(42.0, 0.13, 28.0), 0.0, 6.8, 2.2, 11.5)


func _spawn_wedge_ramp(pos: Vector3, yaw_deg: float, width: float, height: float, length: float) -> void:
	var hw: float = width * 0.5
	var hl: float = length * 0.5
	var pts: PackedVector3Array = PackedVector3Array([
		Vector3(-hw, 0.0, hl), Vector3(hw, 0.0, hl),
		Vector3(-hw, 0.0, -hl), Vector3(hw, 0.0, -hl),
		Vector3(-hw, height, -hl), Vector3(hw, height, -hl),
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
	st.set_material(_mats["ramp"] as StandardMaterial3D)
	_quad_uv(st, pts[0], pts[4], pts[5], pts[1], width / 3.5, length / 3.5)
	_quad_uv(st, pts[2], pts[3], pts[5], pts[4], width / 3.5, height / 3.5)
	st.set_uv(Vector2(0, 0)); st.add_vertex(pts[0]); st.set_uv(Vector2(2, 0)); st.add_vertex(pts[2]); st.set_uv(Vector2(2, 1)); st.add_vertex(pts[4])
	st.set_uv(Vector2(0, 0)); st.add_vertex(pts[1]); st.set_uv(Vector2(2, 1)); st.add_vertex(pts[5]); st.set_uv(Vector2(2, 0)); st.add_vertex(pts[3])
	st.generate_normals()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	body.add_child(mi)
	_root.add_child(body)


func _place_street_furniture() -> void:
	# Landmarks: Old Town Plaza Fountain + Central Park Grand Fountain.
	_spawn_glb(PROPS_DIR + "fountain.glb", Vector3(-18.0, 0.13, -18.0), 1.35, 0.0, 145.0)
	_spawn_glb(PROPS_DIR + "fountain.glb", Vector3(120.0, 0.16, -35.0), 1.70, 0.0, 160.0)
	_spawn_glb(PROPS_DIR + "bus_shelter.glb", Vector3(8.6, 0.12, 24.0), 1.0, -90.0, 130.0)
	_spawn_glb(PROPS_DIR + "bus_shelter.glb", Vector3(-8.6, 0.12, -88.0), 1.0, 90.0, 130.0)
	# Traffic lights at central & downtown intersections.
	for ix: float in [-70.0, 0.0, 70.0]:
		for iz: float in [-70.0, 0.0, 70.0]:
			_spawn_glb(PROPS_DIR + "traffic_light.glb", Vector3(ix - 8.2, 0.12, iz + 8.2), 1.0, 0.0, 130.0)
			_spawn_glb(PROPS_DIR + "traffic_light.glb", Vector3(ix + 8.2, 0.12, iz - 8.2), 1.0, 180.0, 130.0)
	# Streetlamps along Grand Avenue, Old Town Main St, Downtown Blvd & Ring Highway.
	for d: float in [-135.0, -95.0, -35.0, 35.0, 95.0, 135.0]:
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(d, 0.12, -8.2), 1.0, 0.0, 135.0)
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(d, 0.12, 8.2), 1.0, 180.0, 135.0)
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(-78.5, 0.12, d), 1.0, 90.0, 135.0)
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(78.5, 0.12, d), 1.0, -90.0, 135.0)
	for b_pos: Vector3 in [Vector3(-12.5, 0.13, -18.0), Vector3(-23.5, 0.13, -18.0), Vector3(112.0, 0.16, -35.0), Vector3(128.0, 0.16, -35.0)]:
		_spawn_glb(PROPS_DIR + "bench_park.glb", b_pos, 1.0, 90.0, 110.0)


func _place_trees() -> void:
	# Date palms lining Main St, Downtown Blvd, Residential West & Outer Ring.
	var palms: Array = [
		[Vector3(-10.5, 0.12, 16.0), 1.15, 20.0],
		[Vector3(10.5, 0.12, 16.0), 1.20, 110.0],
		[Vector3(-28.0, 0.12, -9.5), 1.15, 40.0],
		[Vector3(28.0, 0.12, -9.5), 1.25, 195.0],
		[Vector3(-82.0, 0.12, -25.0), 1.22, 65.0],
		[Vector3(-82.0, 0.12, 25.0), 1.18, 145.0],
		[Vector3(-40.0, 0.12, -80.0), 1.25, 30.0],
		[Vector3(40.0, 0.12, -80.0), 1.25, 210.0],
		[Vector3(-158.0, 0.12, -90.0), 1.25, 80.0],
		[Vector3(158.0, 0.12, -90.0), 1.25, 170.0],
		[Vector3(-158.0, 0.12, 90.0), 1.25, 15.0],
		[Vector3(158.0, 0.12, 90.0), 1.25, 255.0],
	]
	for p: Array in palms:
		_spawn_glb(TREES_DIR + "date_palm.glb", p[0] as Vector3, float(p[1]), float(p[2]), 185.0)
	# Lush Oak & Elm groves in Old Town parks & East Grand Central Park.
	var park_trees: Array = [
		["oak_tree.glb", Vector3(19.0, 0.12, 20.0), 0.85, 35.0],
		["elm_tree.glb", Vector3(-18.5, 0.12, 27.0), 0.82, 120.0],
		["oak_tree.glb", Vector3(96.0, 0.14, -46.0), 1.05, 15.0],
		["elm_tree.glb", Vector3(142.0, 0.14, -20.0), 1.00, 95.0],
		["oak_tree.glb", Vector3(98.0, 0.14, -20.0), 0.95, 210.0],
		["elm_tree.glb", Vector3(104.0, 0.14, 22.0), 1.02, 55.0],
		["oak_tree.glb", Vector3(138.0, 0.14, 48.0), 1.08, 175.0],
		["elm_tree.glb", Vector3(100.0, 0.14, 48.0), 0.96, 300.0],
		["oak_tree.glb", Vector3(-120.0, 0.14, -32.0), 0.90, 45.0],
		["elm_tree.glb", Vector3(-120.0, 0.14, 34.0), 0.90, 160.0],
	]
	for t: Array in park_trees:
		_spawn_glb(TREES_DIR + String(t[0]), t[1] as Vector3, float(t[2]), float(t[3]), 175.0)


func _spawn_glb(path: String, pos: Vector3, s: float, yaw_deg: float, cull_dist: float = 150.0) -> void:
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		return
	var node: Node3D = ps.instantiate() as Node3D
	node.position = pos
	node.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	node.scale = Vector3(s, s, s)
	for child: Node in node.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = child as GeometryInstance3D
		gi.visibility_range_end = cull_dist
		gi.visibility_range_end_margin = 12.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_root.add_child(node)
