class_name NovaraBuilder
extends RefCounted
## Builds the expanded 720m x 720m Multi-District City of Novara (7 districts)
## with calm, eye-friendly anti-moire asphalt roads, ZERO z-fighting intersections,
## anisotropic-filtered PBR sidewalks with warm stone curbs, and batched SurfaceTool geometry.

const PBR_DIR: String = "res://src/assets/cc0/polyhaven_pbr/"
const PROPS_DIR: String = "res://src/assets/mit/gridfall_props/"
const TREES_DIR: String = "res://src/assets/cc_by/trees/"
const ASPHALT_SHADER: Shader = preload("res://src/world/eye_friendly_asphalt.gdshader")

const ROAD_AXES: Array[float] = [-280.0, -170.0, -70.0, 0.0, 70.0, 170.0, 280.0]

var _root: Node3D
var _mats: Dictionary = {}
var _batches: Dictionary = {}
var _mesh_cache: Dictionary = {}

func build(parent: Node3D) -> void:
	_root = parent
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


## Builds only the central Salim's Garage Hero Hub & raised forecourt apron cleanly outside
## WorldStreamer chunk (4,4) roads (ROAD_SURFACE_Y = 0.045) to eliminate road z-fighting.
func build_hub_only(parent: Node3D) -> void:
	_root = parent
	_init_materials()
	# Clean unmarked zero-gutter junction cap spanning the 4-chunk corner at (0,0) at exact APRON_SURFACE_Y=0.050.
	_add_top_quad(Vector3(0.0, 0.050, 0.0), 17.6, 17.6, _mats["asphalt"] as Material, 8.0)
	# Smooth short garage driveway linking E-W boulevard (z=-8) into Salim's Garage forecourt apron (z=-10.5)
	_add_top_quad(Vector3(0.0, 0.048, -9.2), 14.0, 3.2, _mats["asphalt"] as Material, 8.0)
	# Raised garage forecourt apron strictly north of the [-8..+8]m boulevard right-of-way.
	_add_box(Vector3(0.0, 0.055, -20.5), Vector3(26.0, 0.11, 20.0), _mats["plaza"] as Material, 4.0, false)
	_add_box(Vector3(0.0, 0.075, -10.55), Vector3(26.4, 0.15, 0.36), _mats["curb"] as Material, 3.0, false)
	_build_salim_garage()
	_flush_batches()
	_place_hero_street_details()

func get_material(key: String) -> Material:
	return _mats.get(key) as Material

func add_box_public(center: Vector3, size: Vector3, mat_key: String, uv_tile_m: float = 5.0, collide: bool = false, yaw_deg: float = 0.0) -> void:
	_add_box(center, size, _mats[mat_key] as Material, uv_tile_m, collide, yaw_deg)

func add_building_public(center: Vector3, size: Vector3, wall_key: String, awning_key: String) -> void:
	_build_detailed_building(center, size, wall_key, awning_key)

func spawn_ramp_public(pos: Vector3, yaw_deg: float, width: float, height: float, length: float) -> void:
	_spawn_wedge_ramp(pos, yaw_deg, width, height, length)

func add_skyscraper(center: Vector3, size: Vector3, wall_key: String, has_spire: bool) -> void:
	_add_box(center, size, _mats[wall_key] as Material, 6.0, true)
	var roof_y: float = center.y + size.y * 0.5
	_add_box(Vector3(center.x, roof_y + 0.4, center.z), Vector3(size.x + 0.5, 0.8, size.z + 0.5), _mats["trim"] as Material, 4.0)
	_add_box(Vector3(center.x, roof_y + 1.8, center.z), Vector3(size.x * 0.62, 2.8, size.z * 0.62), _mats["metal"] as Material, 4.0)
	if has_spire:
		_add_box(Vector3(center.x, roof_y + 7.2, center.z), Vector3(0.45, 9.0, 0.45), _mats["metal"] as Material, 2.0)
	var lobby_y: float = 2.6
	_add_box(Vector3(center.x, lobby_y, center.z + size.z * 0.5 + 0.06), Vector3(size.x * 0.78, 3.8, 0.14), _mats["window_lit"] as Material, 3.0)
	_add_box(Vector3(center.x, lobby_y, center.z - size.z * 0.5 - 0.06), Vector3(size.x * 0.78, 3.8, 0.14), _mats["window_lit"] as Material, 3.0)
	var floors: int = int(size.y / 4.2)
	for fl: int in range(1, floors):
		var wy: float = 2.6 + float(fl) * 4.1
		if wy > roof_y - 1.6:
			break
		var w_mat: Material = _mats["window_lit"] as Material if (fl % 4 == 0) else _mats["window_glass"] as Material
		_add_box(Vector3(center.x, wy, center.z + size.z * 0.5 + 0.05), Vector3(size.x * 0.84, 2.1, 0.12), w_mat, 3.5)
		_add_box(Vector3(center.x, wy, center.z - size.z * 0.5 - 0.05), Vector3(size.x * 0.84, 2.1, 0.12), w_mat, 3.5)
		_add_box(Vector3(center.x + size.x * 0.5 + 0.05, wy, center.z), Vector3(0.12, 2.1, size.z * 0.84), w_mat, 3.5)
		_add_box(Vector3(center.x - size.x * 0.5 - 0.05, wy, center.z), Vector3(0.12, 2.1, size.z * 0.84), w_mat, 3.5)

func _init_materials() -> void:
	# Eye-friendly plain asphalt ShaderMaterial (zero gutter border -> seamless match with RoadRibbonBuilder aprons!).
	var asphalt_sh: ShaderMaterial = ShaderMaterial.new()
	asphalt_sh.shader = ASPHALT_SHADER
	asphalt_sh.set_shader_parameter("albedo_tex", load(PBR_DIR + "asphalt_02/asphalt_02_color_1k.jpg") as Texture2D)
	asphalt_sh.set_shader_parameter("normal_tex", load(PBR_DIR + "asphalt_02/asphalt_02_normal_gl_1k.jpg") as Texture2D)
	asphalt_sh.set_shader_parameter("rough_tex", load(PBR_DIR + "asphalt_02/asphalt_02_roughness_1k.jpg") as Texture2D)
	asphalt_sh.set_shader_parameter("base_tint", Color(0.21, 0.22, 0.25))
	asphalt_sh.set_shader_parameter("detail_tile_m", 6.5)
	asphalt_sh.set_shader_parameter("detail_strength", 0.45)
	asphalt_sh.set_shader_parameter("normal_strength", 0.55)
	asphalt_sh.set_shader_parameter("macro_strength", 0.08)
	asphalt_sh.set_shader_parameter("fade_start_m", 28.0)
	asphalt_sh.set_shader_parameter("fade_end_m", 110.0)
	asphalt_sh.set_shader_parameter("roughness_base", 0.80)
	asphalt_sh.set_shader_parameter("markings_enabled", 0.0)
	asphalt_sh.set_shader_parameter("gutter_strength", 0.0)
	_mats["asphalt"] = asphalt_sh

	# Subtle textured warm stone ground base (replaces flat untextured matte desert slab).
	var g_earth: StandardMaterial3D = _load_pbr("concrete_floor_worn_001", Color(0.64, 0.61, 0.54), 0.94, 0.0, false, 0.35)
	g_earth.uv1_scale = Vector3(240.0, 240.0, 240.0)
	_mats["ground_earth"] = g_earth
	# Warm matte stone sidewalks & curbs (toned down so sunlight never blinds the eyes!).
	_mats["sidewalk"] = _load_pbr("concrete_floor_02", Color(0.80, 0.77, 0.71), 0.90, 0.0, false, 0.38)
	_mats["curb"] = _make_simple_mat(Color(0.68, 0.65, 0.60), 0.0, 0.88)
	_mats["plaza"] = _load_pbr("hexagonal_concrete_paving", Color(0.84, 0.80, 0.74), 0.86, 0.0, false, 0.42)
	_mats["ramp"] = _load_pbr("concrete_floor_worn_001", Color(0.76, 0.74, 0.70), 0.90, 0.0, true, 0.25)
	_mats["grass"] = _load_pbr("leafy_grass", Color(0.66, 0.76, 0.56), 0.96, 0.0, false, 0.22)

	# Calm Mediterranean Turquoise Water for Far South Marina & Corniche.
	var water_m: StandardMaterial3D = _make_simple_mat(Color(0.11, 0.42, 0.54), 0.12, 0.24)
	water_m.clearcoat_enabled = true
	water_m.clearcoat = 0.45
	_mats["water"] = water_m

	_mats["wall_beige"] = _load_pbr("beige_wall_001", Color(0.92, 0.87, 0.78), 0.90, 0.0, false, 0.45)
	_mats["wall_plaster"] = _load_pbr("painted_plaster_wall", Color(0.89, 0.84, 0.76), 0.92, 0.0, false, 0.40)
	_mats["wall_brick"] = _load_pbr("red_brick_03", Color(0.86, 0.76, 0.70), 0.92, 0.0, false, 0.48)
	_mats["wall_concrete"] = _load_pbr("concrete_floor_worn_001", Color(0.74, 0.74, 0.73), 0.90, 0.0, false, 0.35)
	_mats["roof"] = _load_pbr("grey_roof_tiles_02", Color(0.76, 0.74, 0.70), 0.92, 0.0, false, 0.40)
	_mats["metal"] = _load_pbr("metal_plate", Color(0.68, 0.70, 0.75), 0.45, 0.68, false, 0.35)
	_mats["window_glass"] = _make_simple_mat(Color(0.10, 0.16, 0.22), 0.82, 0.08)
	var lit: StandardMaterial3D = _make_simple_mat(Color(0.20, 0.18, 0.14), 0.40, 0.16)
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.84, 0.56)
	lit.emission_energy_multiplier = 0.52
	_mats["window_lit"] = lit
	_mats["trim"] = _make_simple_mat(Color(0.76, 0.71, 0.64), 0.0, 0.88)
	_mats["frame"] = _make_simple_mat(Color(0.18, 0.18, 0.19), 0.32, 0.58)
	# Muted, eye-friendly matte road paint markings (no neon glare!).
	_mats["paint_white"] = _make_simple_mat(Color(0.80, 0.80, 0.78), 0.0, 0.92)
	_mats["paint_yellow"] = _make_simple_mat(Color(0.82, 0.67, 0.26), 0.0, 0.90)
	_mats["awning_green"] = _make_simple_mat(Color(0.16, 0.36, 0.27), 0.0, 0.92)
	_mats["awning_red"] = _make_simple_mat(Color(0.52, 0.22, 0.19), 0.0, 0.92)

func _make_simple_mat(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	return m

func _load_pbr(folder: String, tint: Color, rough: float, metal: float, double_sided: bool = false, norm_scale: float = 0.45) -> StandardMaterial3D:
	var base: String = PBR_DIR + folder + "/" + folder
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = load(base + "_color_1k.jpg") as Texture2D
	var n_tex: Texture2D = load(base + "_normal_gl_1k.jpg") as Texture2D
	if n_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = n_tex
		mat.normal_scale = norm_scale
	var r_tex: Texture2D = load(base + "_roughness_1k.jpg") as Texture2D
	if r_tex != null:
		mat.roughness = rough
		mat.roughness_texture = r_tex
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		mat.roughness = rough
	mat.metallic = metal
	mat.uv1_triplanar = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _get_batch(mat: Material) -> SurfaceTool:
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

func _add_box(center: Vector3, size: Vector3, mat: Material, uv_tile_m: float = 5.0, collide: bool = false, yaw_deg: float = 0.0) -> void:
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

func _add_top_quad(center: Vector3, width_x: float, len_z: float, mat: Material, uv_tile_m: float = 8.0) -> void:
	var st: SurfaceTool = _get_batch(mat)
	var hx: float = width_x * 0.5
	var hz: float = len_z * 0.5
	var t: float = maxf(uv_tile_m, 0.5)
	_quad_uv(
		st,
		Vector3(center.x - hx, center.y, center.z - hz),
		Vector3(center.x + hx, center.y, center.z - hz),
		Vector3(center.x + hx, center.y, center.z + hz),
		Vector3(center.x - hx, center.y, center.z + hz),
		width_x / t,
		len_z / t
	)

func _build_city_road_network() -> void:
	var asphalt: Material = _mats["asphalt"] as Material
	var py: Material = _mats["paint_yellow"] as Material
	var pw: Material = _mats["paint_white"] as Material

	# Build non-overlapping road segments between intersections (ZERO z-fighting anywhere!).
	# 1. Clean Intersection Asphalt Squares at every grid junction (y = 0.012).
	for ix: float in ROAD_AXES:
		for iz: float in ROAD_AXES:
			if absf(ix) < 1.0 and iz < -15.0 and iz > -65.0:
				continue
			var rw_x: float = 16.0 if absf(ix) >= 165.0 else 14.0
			var rw_z: float = 16.0 if absf(iz) >= 165.0 else 14.0
			_add_top_quad(Vector3(ix, 0.012, iz), rw_x + 0.4, rw_z + 0.4, asphalt, 10.0)

	# 2. North-South Road Segments between adjacent East-West axes (cleanly stopped at junctions!).
	for ix: float in ROAD_AXES:
		var rw: float = 16.0 if absf(ix) >= 165.0 else 14.0
		for j: int in range(ROAD_AXES.size() - 1):
			var z0: float = ROAD_AXES[j]
			var z1: float = ROAD_AXES[j + 1]
			# Central Grand Avenue breaks between z=-70 and z=0 because Salim's Garage sits at z=-24.5.
			if absf(ix) < 1.0 and z0 == -70.0 and z1 == 0.0:
				# Short forecourt connector from Main St (z=-7.2) to Garage apron (z=-17.0)
				_add_top_quad(Vector3(0.0, 0.012, -12.0), 14.0, 10.4, asphalt, 10.0)
				continue
			var h0: float = 8.0 if absf(z0) >= 165.0 else 7.0
			var h1: float = 8.0 if absf(z1) >= 165.0 else 7.0
			var seg_start: float = z0 + h0
			var seg_end: float = z1 - h1
			var seg_len: float = seg_end - seg_start
			if seg_len <= 2.0:
				continue
			var seg_mid: float = (seg_start + seg_end) * 0.5
			_add_top_quad(Vector3(ix, 0.012, seg_mid), rw, seg_len + 0.2, asphalt, 10.0)
			# Calm dashed center yellow line + crisp solid white shoulder edge stripes!
			_add_dashed_line_z(ix, seg_start + 3.5, seg_end - 3.5, py, 0.16, 4.5, 4.5)
			var edge_off: float = rw * 0.5 - 0.55
			_add_top_quad(Vector3(ix - edge_off, 0.016, seg_mid), 0.12, seg_len - 4.0, pw, 4.0)
			_add_top_quad(Vector3(ix + edge_off, 0.016, seg_mid), 0.12, seg_len - 4.0, pw, 4.0)

	# 3. East-West Road Segments between adjacent North-South axes.
	for iz: float in ROAD_AXES:
		var rw: float = 16.0 if absf(iz) >= 165.0 else 14.0
		for i: int in range(ROAD_AXES.size() - 1):
			var x0: float = ROAD_AXES[i]
			var x1: float = ROAD_AXES[i + 1]
			var h0: float = 8.0 if absf(x0) >= 165.0 else 7.0
			var h1: float = 8.0 if absf(x1) >= 165.0 else 7.0
			var seg_start: float = x0 + h0
			var seg_end: float = x1 - h1
			var seg_len: float = seg_end - seg_start
			if seg_len <= 2.0:
				continue
			var seg_mid: float = (seg_start + seg_end) * 0.5
			_add_top_quad(Vector3(seg_mid, 0.012, iz), seg_len + 0.2, rw, asphalt, 10.0)
			_add_dashed_line_x(iz, seg_start + 3.5, seg_end - 3.5, py, 0.16, 4.5, 4.5)
			var edge_off: float = rw * 0.5 - 0.55
			_add_top_quad(Vector3(seg_mid, 0.016, iz - edge_off), seg_len - 4.0, 0.12, pw, 4.0)
			_add_top_quad(Vector3(seg_mid, 0.016, iz + edge_off), seg_len - 4.0, 0.12, pw, 4.0)

	# 4. Crisp Pedestrian Zebra Crosswalks at primary downtown & old-town junctions.
	for ix: float in [-70.0, 0.0, 70.0]:
		for iz: float in [-70.0, 0.0, 70.0]:
			for off: float in [-4.0, -2.0, 0.0, 2.0, 4.0]:
				_add_top_quad(Vector3(ix + off, 0.017, iz + 8.6), 0.48, 2.3, pw, 2.0)
				_add_top_quad(Vector3(ix + off, 0.017, iz - 8.6), 0.48, 2.3, pw, 2.0)
				_add_top_quad(Vector3(ix + 8.6, 0.017, iz + off), 2.3, 0.48, pw, 2.0)
				_add_top_quad(Vector3(ix - 8.6, 0.017, iz + off), 2.3, 0.48, pw, 2.0)

func _add_dashed_line_z(x: float, z_start: float, z_end: float, mat: Material, width: float, dash_len: float, gap_len: float) -> void:
	var z: float = z_start
	while z + dash_len <= z_end:
		_add_top_quad(Vector3(x, 0.016, z + dash_len * 0.5), width, dash_len, mat, 4.0)
		z += dash_len + gap_len

func _add_dashed_line_x(z: float, x_start: float, x_end: float, mat: Material, width: float, dash_len: float, gap_len: float) -> void:
	var x: float = x_start
	while x + dash_len <= x_end:
		_add_top_quad(Vector3(x + dash_len * 0.5, 0.016, z), dash_len, width, mat, 4.0)
		x += dash_len + gap_len

func _build_city_sidewalks() -> void:
	var sw: Material = _mats["sidewalk"] as Material
	var curb: Material = _mats["curb"] as Material
	var pl: Material = _mats["plaza"] as Material
	var gr: Material = _mats["grass"] as Material
	# 36 City Block Sidewalk Slabs between the 7x7 Road Grid (warm calm stone + clean curb borders!).
	for i: int in range(ROAD_AXES.size() - 1):
		for j: int in range(ROAD_AXES.size() - 1):
			var x0: float = ROAD_AXES[i] + (8.4 if absf(ROAD_AXES[i]) >= 165.0 else 7.4)
			var x1: float = ROAD_AXES[i + 1] - (8.4 if absf(ROAD_AXES[i + 1]) >= 165.0 else 7.4)
			var z0: float = ROAD_AXES[j] + (8.4 if absf(ROAD_AXES[j]) >= 165.0 else 7.4)
			var z1: float = ROAD_AXES[j + 1] - (8.4 if absf(ROAD_AXES[j + 1]) >= 165.0 else 7.4)
			var sx: float = x1 - x0
			var sz: float = z1 - z0
			var cx: float = (x0 + x1) * 0.5
			var cz: float = (z0 + z1) * 0.5
			if sx > 6.0 and sz > 6.0:
				_add_box(Vector3(cx, 0.06, cz), Vector3(sx, 0.12, sz), sw, 6.5, true)
				# Subtle warm stone curb strip framing the block edge for clear road-vs-sidewalk contrast.
				_add_top_quad(Vector3(cx, 0.124, z0 + 0.35), sx, 0.7, curb, 4.0)
				_add_top_quad(Vector3(cx, 0.124, z1 - 0.35), sx, 0.7, curb, 4.0)
				_add_top_quad(Vector3(x0 + 0.35, 0.124, cz), 0.7, sz, curb, 4.0)
				_add_top_quad(Vector3(x1 - 0.35, 0.124, cz), 0.7, sz, curb, 4.0)
	# Bridge behind Salim's Garage (x in [-7.4..+7.4], z in [-62..-19.5]) so garage stands on solid slab.
	_add_box(Vector3(0.0, 0.06, -40.75), Vector3(14.8, 0.12, 42.5), sw, 6.5, true)
	# Classic Old Town plazas & garage forecourt apron.
	_add_box(Vector3(-18.0, 0.128, -18.0), Vector3(18.0, 0.02, 18.0), pl, 4.0)
	_add_box(Vector3(19.0, 0.128, 19.0), Vector3(16.0, 0.02, 16.0), gr, 5.5)
	_add_box(Vector3(-20.0, 0.128, 28.0), Vector3(16.0, 0.02, 16.0), gr, 5.5)
	_add_box(Vector3(0.0, 0.019, -16.8), Vector3(14.6, 0.02, 5.2), pl, 4.0)

func _build_salim_garage() -> void:
	var wall: Material = _mats["wall_plaster"] as Material
	var trim: Material = _mats["trim"] as Material
	var roof: Material = _mats["roof"] as Material
	var metal: Material = _mats["metal"] as Material
	var dark: Material = _mats["frame"] as Material
	var lit: StandardMaterial3D = StandardMaterial3D.new()
	lit.albedo_color = Color(0.28, 0.23, 0.17)
	lit.roughness = 0.14
	lit.metallic = 0.28
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.78, 0.44)
	lit.emission_energy_multiplier = 0.68
	_add_box(Vector3(0.0, 3.4, -24.5), Vector3(15.2, 6.8, 10.6), wall, 4.5, true)
	_add_box(Vector3(0.0, 6.95, -24.5), Vector3(15.8, 0.42, 11.2), trim, 4.5)
	_add_box(Vector3(0.0, 7.22, -24.5), Vector3(15.4, 0.16, 10.8), roof, 4.5)
	_add_box(Vector3(0.0, 2.05, -19.1), Vector3(7.6, 4.1, 0.22), dark, 2.5)
	# Warm illuminated showroom bay backdrop + rolling shutter header.
	_add_box(Vector3(0.0, 1.85, -19.01), Vector3(6.8, 3.3, 0.12), lit, 2.5)
	_add_box(Vector3(0.0, 3.55, -18.96), Vector3(7.2, 0.72, 0.18), metal, 2.5)
	_add_box(Vector3(-5.6, 3.4, -19.1), Vector3(3.8, 6.8, 0.38), trim, 4.0)
	_add_box(Vector3(5.6, 3.4, -19.1), Vector3(3.8, 6.8, 0.38), trim, 4.0)
	_add_box(Vector3(-5.6, 2.0, -18.88), Vector3(2.4, 2.5, 0.10), lit, 2.0)
	_add_box(Vector3(5.6, 2.0, -18.88), Vector3(2.4, 2.5, 0.10), lit, 2.0)
	_add_box(Vector3(0.0, 4.55, -17.7), Vector3(16.0, 0.34, 3.2), metal, 3.5)
	_add_box(Vector3(0.0, 4.30, -18.7), Vector3(14.4, 0.10, 0.22), lit, 2.0)
	var bay_light: OmniLight3D = OmniLight3D.new()
	bay_light.name = "GarageWarmGlow"
	bay_light.light_color = Color(1.0, 0.80, 0.50)
	bay_light.light_energy = 1.65
	bay_light.omni_range = 14.0
	bay_light.shadow_enabled = false
	bay_light.position = Vector3(0.0, 3.8, -16.8)
	_root.add_child(bay_light)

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
	_add_box(center, size, _mats[wall_key] as Material, 4.8, true)
	var roof_y: float = center.y + size.y * 0.5
	_add_box(Vector3(center.x, roof_y + 0.25, center.z), Vector3(size.x + 0.4, 0.5, size.z + 0.4), _mats["trim"] as Material, 4.0)
	_add_box(Vector3(center.x, roof_y + 0.52, center.z), Vector3(size.x - 0.8, 0.16, size.z - 0.8), _mats["roof"] as Material, 4.5)
	var w_glass: Material = _mats["window_glass"] as Material
	var w_lit: Material = _mats["window_lit"] as Material
	var floors: int = maxi(int(size.y / 3.4), 2)
	for fl: int in range(floors):
		var wy: float = 2.0 + float(fl) * 3.2
		if wy > roof_y - 1.2:
			break
		var wm: Material = w_lit if fl == 0 else w_glass
		_add_box(Vector3(center.x, wy, center.z + size.z * 0.5 + 0.05), Vector3(size.x * 0.72, 1.5, 0.12), wm, 2.5)
		_add_box(Vector3(center.x, wy, center.z - size.z * 0.5 - 0.05), Vector3(size.x * 0.72, 1.5, 0.12), wm, 2.5)
		_add_box(Vector3(center.x + size.x * 0.5 + 0.05, wy, center.z), Vector3(0.12, 1.5, size.z * 0.72), wm, 2.5)
		_add_box(Vector3(center.x - size.x * 0.5 - 0.05, wy, center.z), Vector3(0.12, 1.5, size.z * 0.72), wm, 2.5)
	if not awning_key.is_empty():
		_add_box(Vector3(center.x, 3.2, center.z + size.z * 0.5 + 0.9), Vector3(size.x * 0.65, 0.18, 1.8), _mats[awning_key] as Material, 2.5)

func _build_east_stunt_courtyard() -> void:
	_add_box(Vector3(42.0, 0.128, 28.0), Vector3(22.0, 0.02, 26.0), _mats["plaza"] as Material, 4.0)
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
	st.set_material(_mats["ramp"] as Material)
	_quad_uv(st, pts[0], pts[4], pts[5], pts[1], width / 4.0, length / 4.0)
	_quad_uv(st, pts[2], pts[3], pts[5], pts[4], width / 4.0, height / 4.0)
	st.set_uv(Vector2(0, 0)); st.add_vertex(pts[0]); st.set_uv(Vector2(2, 0)); st.add_vertex(pts[2]); st.set_uv(Vector2(2, 1)); st.add_vertex(pts[4])
	st.set_uv(Vector2(0, 0)); st.add_vertex(pts[1]); st.set_uv(Vector2(2, 1)); st.add_vertex(pts[5]); st.set_uv(Vector2(2, 0)); st.add_vertex(pts[3])
	st.generate_normals()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	body.add_child(mi)
	_root.add_child(body)

func _place_street_furniture() -> void:
	_spawn_glb(PROPS_DIR + "fountain.glb", Vector3(-18.0, 0.13, -18.0), 1.35, 0.0, 145.0)
	_spawn_glb(PROPS_DIR + "fountain.glb", Vector3(120.0, 0.16, -35.0), 1.70, 0.0, 160.0)
	_spawn_glb(PROPS_DIR + "bus_shelter.glb", Vector3(8.6, 0.12, 24.0), 1.0, -90.0, 130.0)
	_spawn_glb(PROPS_DIR + "bus_shelter.glb", Vector3(-8.6, 0.12, -88.0), 1.0, 90.0, 130.0)
	for ix: float in [-70.0, 0.0, 70.0]:
		for iz: float in [-70.0, 0.0, 70.0]:
			_spawn_glb(PROPS_DIR + "traffic_light.glb", Vector3(ix - 8.2, 0.12, iz + 8.2), 1.0, 0.0, 125.0)
			_spawn_glb(PROPS_DIR + "traffic_light.glb", Vector3(ix + 8.2, 0.12, iz - 8.2), 1.0, 180.0, 125.0)
	for lz: float in [-145.0, -95.0, -45.0, 26.0, 52.0, 110.0, 148.0, 220.0]:
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(-8.2, 0.12, lz), 1.0, 90.0, 115.0)
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(8.2, 0.12, lz), 1.0, -90.0, 115.0)
	for lx: float in [-145.0, -95.0, -32.0, 32.0, 95.0, 145.0, 220.0]:
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(lx, 0.12, -8.2), 1.0, 0.0, 115.0)
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(lx, 0.12, 8.2), 1.0, 180.0, 115.0)
	for bz: float in [-26.0, -44.0, 26.0, 44.0]:
		_spawn_glb(PROPS_DIR + "bench_park.glb", Vector3(114.0, 0.15, bz), 1.0, 90.0, 100.0)
	for bx: float in [-120.0, -40.0, 40.0, 120.0]:
		_spawn_glb(PROPS_DIR + "bench_park.glb", Vector3(bx, 0.26, 286.5), 1.0, 180.0, 110.0)

func _place_trees() -> void:
	var oak: String = TREES_DIR + "oak_tree.glb"
	var palm: String = TREES_DIR + "date_palm.glb"
	var elm: String = TREES_DIR + "elm_tree.glb"
	var tree_spots: Array = [
		[oak, Vector3(18.0, 0.12, 18.0), 1.15],
		[oak, Vector3(-20.0, 0.12, 28.0), 1.10],
		[palm, Vector3(-26.0, 0.12, -16.0), 1.05],
		[oak, Vector3(95.0, 0.14, -48.0), 1.35],
		[oak, Vector3(145.0, 0.14, -22.0), 1.30],
		[palm, Vector3(95.0, 0.14, -20.0), 1.25],
		[elm, Vector3(98.0, 0.14, 24.0), 1.35],
		[palm, Vector3(144.0, 0.14, 48.0), 1.30],
		[oak, Vector3(112.0, 0.14, 44.0), 1.20],
		[palm, Vector3(-120.0, 0.14, -32.0), 1.15],
		[oak, Vector3(-120.0, 0.14, 34.0), 1.20],
		[oak, Vector3(-225.0, 0.14, -24.0), 1.35],
		[palm, Vector3(-225.0, 0.14, 24.0), 1.35],
		[oak, Vector3(225.0, 0.14, -20.0), 1.35],
		[palm, Vector3(225.0, 0.14, 20.0), 1.35],
		[palm, Vector3(-90.0, 0.14, 272.0), 1.35],
		[palm, Vector3(0.0, 0.14, 272.0), 1.35],
		[palm, Vector3(90.0, 0.14, 272.0), 1.35],
	]
	for ts: Array in tree_spots:
		_spawn_glb(String(ts[0]), ts[1] as Vector3, float(ts[2]), randf_range(0.0, 360.0), 175.0)

func _spawn_glb(path: String, pos: Vector3, uniform_scale: float, yaw_deg: float, cull_dist: float) -> void:
	var packed: PackedScene = _mesh_cache.get(path) as PackedScene
	if packed == null:
		packed = load(path) as PackedScene
		if packed == null:
			return
		_mesh_cache[path] = packed
	var inst: Node3D = packed.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = Vector3.ONE * uniform_scale
	_apply_cull_and_shadows(inst, cull_dist)
	_root.add_child(inst)

func _apply_cull_and_shadows(node: Node, cull_dist: float) -> void:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.visibility_range_end = cull_dist
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var mat: Material = mi.mesh.surface_get_material(si)
					if mat is StandardMaterial3D and mat.resource_name.to_lower().contains("lamp_glow"):
						mi.set_surface_override_material(si, StreetLightPool.get_bulb_material())
		for ch: Node in cur.get_children():
			stack.append(ch)

## Populates the central Hero Reference Street around Salim's Garage with real 3D PBR street
## furniture (MIT Gridfall Props) and real 3D Oak/Elm/Palm trees.
func _place_hero_street_details() -> void:
	# 4 Corner Traffic Lights at central (0,0) intersection
	_spawn_glb(PROPS_DIR + "traffic_light.glb", Vector3(-8.8, 0.12, 8.8), 1.0, 0.0, 165.0)
	_spawn_glb(PROPS_DIR + "traffic_light.glb", Vector3(8.8, 0.12, -8.8), 1.0, 180.0, 165.0)
	_spawn_glb(PROPS_DIR + "traffic_light.glb", Vector3(8.8, 0.12, 8.8), 1.0, -90.0, 165.0)
	_spawn_glb(PROPS_DIR + "traffic_light.glb", Vector3(-8.8, 0.12, -8.8), 1.0, 90.0, 165.0)
	# Street lamps lining North/South & East/West hero boulevards + register with StreetLightPool
	var hero_lamps: Array[Vector3] = []
	for lz: float in [-44.0, -24.0, 24.0, 44.0]:
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(-9.0, 0.12, lz), 1.0, 90.0, 160.0)
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(9.0, 0.12, lz), 1.0, -90.0, 160.0)
		hero_lamps.append(Vector3(-9.0, 0.12, lz))
		hero_lamps.append(Vector3(9.0, 0.12, lz))
	for lx: float in [-44.0, -24.0, 24.0, 44.0]:
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(lx, 0.12, -9.0), 1.0, 0.0, 160.0)
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(lx, 0.12, 9.0), 1.0, 180.0, 160.0)
		hero_lamps.append(Vector3(lx, 0.12, -9.0))
		hero_lamps.append(Vector3(lx, 0.12, 9.0))
	var lp: StreetLightPool = StreetLightPool.get_instance()
	if lp != null:
		lp.register_group("hero_hub", hero_lamps)
	# Bus shelter, park benches, planters, hydrants, bollards & trash bins
	_spawn_glb(PROPS_DIR + "bus_shelter.glb", Vector3(10.0, 0.12, 20.0), 1.0, -90.0, 155.0)
	_spawn_glb(PROPS_DIR + "bench_park.glb", Vector3(10.2, 0.12, 26.5), 1.0, -90.0, 130.0)
	_spawn_glb(PROPS_DIR + "trash_bin.glb", Vector3(9.8, 0.12, 14.5), 1.0, 0.0, 110.0)
	_spawn_glb(PROPS_DIR + "hydrant.glb", Vector3(-9.4, 0.12, 14.0), 1.0, 0.0, 115.0)
	_spawn_glb(PROPS_DIR + "hydrant.glb", Vector3(15.0, 0.12, -9.4), 1.0, 90.0, 115.0)
	_spawn_glb(PROPS_DIR + "utility_box.glb", Vector3(-11.0, 0.12, -14.0), 1.0, 0.0, 120.0)
	_spawn_glb(PROPS_DIR + "planter_box.glb", Vector3(-13.5, 0.12, -11.0), 1.0, 0.0, 130.0)
	_spawn_glb(PROPS_DIR + "planter_box.glb", Vector3(13.5, 0.12, -11.0), 1.0, 0.0, 130.0)
	_spawn_glb(PROPS_DIR + "planter_round.glb", Vector3(12.0, 0.12, 12.0), 1.0, 0.0, 130.0)
	for bx: float in [-11.5, -10.0, 10.0, 11.5]:
		_spawn_glb(PROPS_DIR + "bollard.glb", Vector3(bx, 0.12, -8.8), 1.0, 0.0, 105.0)
	# Clean Date Palms framing the Hero Reference Street (no oversized faceted crowns near spawn).
	_spawn_glb(TREES_DIR + "date_palm.glb", Vector3(15.5, 0.10, 15.5), 0.98, 20.0, 210.0)
	_spawn_glb(TREES_DIR + "date_palm.glb", Vector3(-16.5, 0.10, 17.0), 0.94, 140.0, 210.0)
	_spawn_glb(TREES_DIR + "date_palm.glb", Vector3(-22.0, 0.10, -14.0), 1.08, 65.0, 210.0)
	_spawn_glb(TREES_DIR + "date_palm.glb", Vector3(22.0, 0.10, -14.0), 1.08, 225.0, 210.0)
	_spawn_glb(TREES_DIR + "date_palm.glb", Vector3(16.0, 0.10, 38.0), 1.04, 95.0, 210.0)
	_spawn_glb(TREES_DIR + "date_palm.glb", Vector3(-16.0, 0.10, 38.0), 1.00, 280.0, 210.0)
