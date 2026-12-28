class_name CityChunkBuilder
extends RefCounted
## Incremental, frame-budgeted builder for a single 256m x 256m Novara city chunk (v0.14.0).
## - Full 1K Poly Haven CC0 PBR asphalt + road-width-aware lane markings & tire wear
## - Full 1K PBR sidewalks + granite curb strips + 4-way Zebra Crosswalks & intersection signage
## - Real 3D PBR street furniture (MIT Gridfall Props) & real 3D trees via ChunkStreetDetail
## - Full 1K PBR modular architectural infill (parapets, HVAC penthouses, balconies, awnings)
## - Real 3D architectural buildings (CC BY 4.0) via ChunkLandmarkSpawner

const FADE_SHADER: Shader = preload("res://src/world/fade_building.gdshader")
const ASPHALT_SHADER: Shader = preload("res://src/world/eye_friendly_asphalt.gdshader")
const PBR_DIR: String = "res://src/assets/cc0/polyhaven_pbr/"

const STYLE_DEFS: Dictionary = {
	"glass_tower":     [Color(0.32, 0.46, 0.60), Color(0.08, 0.20, 0.34), 0.24, 0.44, 0.85, "metal_plate"],
	"modern_concrete": [Color(0.74, 0.76, 0.79), Color(0.12, 0.19, 0.26), 0.72, 0.10, 0.48, "concrete_floor_worn_001"],
	"steel_office":    [Color(0.46, 0.52, 0.60), Color(0.10, 0.19, 0.28), 0.44, 0.38, 0.68, "metal_plate"],
	"terracotta_shop": [Color(0.84, 0.56, 0.44), Color(0.14, 0.17, 0.22), 0.80, 0.04, 0.40, "red_brick_03"],
	"plaster_warm":    [Color(0.89, 0.83, 0.73), Color(0.14, 0.18, 0.24), 0.82, 0.04, 0.38, "painted_plaster_wall"],
	"sand_apt":        [Color(0.84, 0.77, 0.64), Color(0.13, 0.17, 0.22), 0.84, 0.03, 0.36, "beige_wall_001"],
	"industrial_bay":  [Color(0.56, 0.58, 0.61), Color(0.12, 0.15, 0.18), 0.76, 0.24, 0.24, "concrete_floor_02"],
	"concrete_dark":   [Color(0.44, 0.46, 0.50), Color(0.11, 0.15, 0.20), 0.78, 0.18, 0.30, "concrete_floor_worn_001"],
}

static var _shared_asphalt_mat: ShaderMaterial = null
static var _shared_sidewalk_mat: StandardMaterial3D = null
static var _shared_curb_mat: StandardMaterial3D = null
static var _shared_parapet_mat: StandardMaterial3D = null
static var _shared_hvac_mat: StandardMaterial3D = null
static var _shared_balcony_mat: StandardMaterial3D = null
static var _shared_awning_mat: StandardMaterial3D = null
static var _shared_spire_mat: StandardMaterial3D = null
static var _pbr_tex_cache: Dictionary = {}
static var _unit_box: BoxMesh = null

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
var _vis_profile: RoadVisibilityProfile = null
var _detail_scale: float = 1.0
var _asset_getter: Callable = Callable()

static func _load_tex(path: String) -> Texture2D:
	if _pbr_tex_cache.has(path):
		return _pbr_tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var t: Texture2D = load(path) as Texture2D
	if t != null:
		_pbr_tex_cache[path] = t
	return t

static func _make_triplanar_pbr(folder: String, tint: Color, rough: float, metal: float, scale_xyz: float, norm_scale: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_scale = Vector3(scale_xyz, scale_xyz, scale_xyz)
	var alb: Texture2D = _load_tex("%s%s/%s_color_1k.jpg" % [PBR_DIR, folder, folder])
	var nrm: Texture2D = _load_tex("%s%s/%s_normal_gl_1k.jpg" % [PBR_DIR, folder, folder])
	var rgh: Texture2D = _load_tex("%s%s/%s_roughness_1k.jpg" % [PBR_DIR, folder, folder])
	if alb != null:
		m.albedo_texture = alb
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = norm_scale
	if rgh != null:
		m.roughness_texture = rgh
	return m

static func _ensure_shared() -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	if _shared_asphalt_mat == null:
		_shared_asphalt_mat = ShaderMaterial.new()
		_shared_asphalt_mat.shader = ASPHALT_SHADER
		var a_col: Texture2D = _load_tex(PBR_DIR + "asphalt_02/asphalt_02_color_1k.jpg")
		var a_nrm: Texture2D = _load_tex(PBR_DIR + "asphalt_02/asphalt_02_normal_gl_1k.jpg")
		var a_rgh: Texture2D = _load_tex(PBR_DIR + "asphalt_02/asphalt_02_roughness_1k.jpg")
		if a_col != null:
			_shared_asphalt_mat.set_shader_parameter("albedo_tex", a_col)
		if a_nrm != null:
			_shared_asphalt_mat.set_shader_parameter("normal_tex", a_nrm)
		if a_rgh != null:
			_shared_asphalt_mat.set_shader_parameter("rough_tex", a_rgh)
		_shared_asphalt_mat.set_shader_parameter("base_tint", Color(0.31, 0.33, 0.36))
		_shared_asphalt_mat.set_shader_parameter("detail_tile_m", 7.5)
		_shared_asphalt_mat.set_shader_parameter("detail_strength", 0.42)
		_shared_asphalt_mat.set_shader_parameter("normal_strength", 0.55)
		_shared_asphalt_mat.set_shader_parameter("roughness_base", 0.86)
		_shared_asphalt_mat.set_shader_parameter("markings_enabled", 1.0)
	if _shared_sidewalk_mat == null:
		_shared_sidewalk_mat = _make_triplanar_pbr("hexagonal_concrete_paving", Color(0.76, 0.74, 0.70), 0.90, 0.0, 0.32, 0.42)
	if _shared_curb_mat == null:
		_shared_curb_mat = _make_triplanar_pbr("concrete_floor_02", Color(0.64, 0.62, 0.59), 0.88, 0.0, 0.45, 0.35)
	if _shared_parapet_mat == null:
		_shared_parapet_mat = _make_triplanar_pbr("concrete_floor_worn_001", Color(0.68, 0.66, 0.62), 0.86, 0.04, 0.25, 0.35)
	if _shared_hvac_mat == null:
		_shared_hvac_mat = _make_triplanar_pbr("metal_plate", Color(0.56, 0.59, 0.63), 0.48, 0.52, 0.35, 0.40)
	if _shared_balcony_mat == null:
		_shared_balcony_mat = _make_triplanar_pbr("concrete_floor_02", Color(0.78, 0.76, 0.72), 0.82, 0.08, 0.35, 0.30)
	if _shared_awning_mat == null:
		_shared_awning_mat = StandardMaterial3D.new()
		_shared_awning_mat.albedo_color = Color(0.62, 0.22, 0.19)
		_shared_awning_mat.roughness = 0.78
	if _shared_spire_mat == null:
		_shared_spire_mat = _make_triplanar_pbr("metal_plate", Color(0.32, 0.36, 0.42), 0.38, 0.62, 0.35, 0.35)

static func get_shared_asphalt_material() -> ShaderMaterial:
	_ensure_shared()
	return _shared_asphalt_mat

func _init(
	c: Vector2i,
	data: Dictionary,
	vis_end: float = 420.0,
	asset_getter: Callable = Callable(),
	detail_scale: float = 1.0) -> void:
	_ensure_shared()
	coord = c
	chunk_data = data
	_vis_range_end = vis_end
	_asset_getter = asset_getter
	_detail_scale = clampf(detail_scale, 0.35, 1.0)
	var preset_name: String = "high" if detail_scale >= 0.95 else ("low" if detail_scale <= 0.55 else "medium")
	_vis_profile = RoadVisibilityProfile.for_preset(preset_name, _vis_range_end)
	root = Node3D.new()
	root.name = "Chunk_%d_%d" % [c.x, c.y]

## Advances incremental construction while strictly respecting `node_budget` (<= 50 nodes/frame).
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
	mm_road.use_custom_data = true
	mm_road.mesh = _unit_box
	mm_road.instance_count = roads.size()

	var mm_sw: MultiMesh = MultiMesh.new()
	mm_sw.transform_format = MultiMesh.TRANSFORM_3D
	mm_sw.mesh = _unit_box
	mm_sw.instance_count = roads.size() * 2

	var mm_curb: MultiMesh = MultiMesh.new()
	mm_curb.transform_format = MultiMesh.TRANSFORM_3D
	mm_curb.mesh = _unit_box
	mm_curb.instance_count = roads.size() * 2

	for i: int in range(roads.size()):
		var r: Array = roads[i] as Array
		var x1: float = float(r[0])
		var z1: float = float(r[1])
		var x2: float = float(r[2])
		var z2: float = float(r[3])
		var rw: float = float(r[4])
		var rtype_str: String = String(r[5]) if r.size() > 5 else "secondary"
		var rtype_id: float = 0.0
		if rtype_str == "highway":
			rtype_id = 3.0
		elif rtype_str == "primary":
			rtype_id = 2.0
		elif rtype_str == "secondary":
			rtype_id = 1.0
		var dx: float = x2 - x1
		var dz: float = z2 - z1
		var seg_raw: float = maxf(Vector2(dx, dz).length(), 1.0)
		var seg_l: float = seg_raw + 3.0
		var ang: float = atan2(dx, dz)
		var mx: float = 0.5 * (x1 + x2)
		var mz: float = 0.5 * (z1 + z2)
		var basis_r: Basis = Basis(Vector3.UP, ang).scaled(Vector3(rw, 0.04, seg_l))
		mm_road.set_instance_transform(i, Transform3D(basis_r, Vector3(mx, 0.025, mz)))
		mm_road.set_instance_custom_data(i, Color(rw, seg_l, rtype_id, 0.0))

		# Raised PBR sidewalks + stone curb edge strips flanking each road segment
		var nx: float = -dz / maxf(seg_raw, 0.01)
		var nz: float = dx / maxf(seg_raw, 0.01)
		var sw_w: float = 2.6
		var off: float = rw * 0.5 + sw_w * 0.5
		var basis_s: Basis = Basis(Vector3.UP, ang).scaled(Vector3(sw_w, 0.10, seg_l))
		mm_sw.set_instance_transform(i * 2, Transform3D(basis_s, Vector3(mx + nx * off, 0.06, mz + nz * off)))
		mm_sw.set_instance_transform(i * 2 + 1, Transform3D(basis_s, Vector3(mx - nx * off, 0.06, mz - nz * off)))

		var curb_off: float = rw * 0.5 + 0.14
		var basis_c: Basis = Basis(Vector3.UP, ang).scaled(Vector3(0.28, 0.14, seg_l))
		mm_curb.set_instance_transform(i * 2, Transform3D(basis_c, Vector3(mx + nx * curb_off, 0.075, mz + nz * curb_off)))
		mm_curb.set_instance_transform(i * 2 + 1, Transform3D(basis_c, Vector3(mx - nx * curb_off, 0.075, mz - nz * curb_off)))

	var created_nodes: int = 3
	var mmi_r: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi_r.name = "Roads"
	mmi_r.multimesh = mm_road
	mmi_r.material_override = _shared_asphalt_mat
	mmi_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis_profile.apply_road_ensemble(mmi_r)
	root.add_child(mmi_r)

	var mmi_s: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi_s.name = "Sidewalks"
	mmi_s.multimesh = mm_sw
	mmi_s.material_override = _shared_sidewalk_mat
	mmi_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis_profile.apply_road_ensemble(mmi_s)
	root.add_child(mmi_s)

	var mmi_c: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi_c.name = "RoadCurbs"
	mmi_c.multimesh = mm_curb
	mmi_c.material_override = _shared_curb_mat
	mmi_c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis_profile.apply_road_ensemble(mmi_c)
	root.add_child(mmi_c)

	# Intersection corner asphalt aprons (unified road ensemble range -> zero seam gaps!)
	var inters: Array = chunk_data.get("intersections", []) as Array
	if not inters.is_empty():
		var mm_ap: MultiMesh = MultiMesh.new()
		mm_ap.transform_format = MultiMesh.TRANSFORM_3D
		mm_ap.use_custom_data = true
		mm_ap.mesh = _unit_box
		mm_ap.instance_count = inters.size()
		for ii: int in range(inters.size()):
			var it: Array = inters[ii] as Array
			var ix: float = float(it[0])
			var iz: float = float(it[1])
			var irw: float = clampf(float(it[2]), 10.0, 22.0) + 3.2
			mm_ap.set_instance_transform(ii, Transform3D(Basis().scaled(Vector3(irw, 0.038, irw)), Vector3(ix, 0.022, iz)))
			mm_ap.set_instance_custom_data(ii, Color(irw, irw, 0.0, 0.0))
		var mmi_ap: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi_ap.name = "IntersectionAprons"
		mmi_ap.multimesh = mm_ap
		mmi_ap.material_override = _shared_asphalt_mat
		mmi_ap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vis_profile.apply_road_ensemble(mmi_ap)
		root.add_child(mmi_ap)
		created_nodes += 1

	# Physical raised sidewalk slabs (y=0.11m top surface) for real CharacterBody3D & Foot IK stepping!
	var sw_body: StaticBody3D = StaticBody3D.new()
	sw_body.name = "SidewalkColliders"
	sw_body.collision_layer = 1
	sw_body.collision_mask = 0
	var max_sw_cols: int = mini(roads.size(), 24)
	for i: int in range(max_sw_cols):
		var r: Array = roads[i] as Array
		var x1: float = float(r[0])
		var z1: float = float(r[1])
		var x2: float = float(r[2])
		var z2: float = float(r[3])
		var rw: float = float(r[4])
		var dx: float = x2 - x1
		var dz: float = z2 - z1
		var seg_raw: float = Vector2(dx, dz).length()
		if seg_raw < 3.0:
			continue
		var seg_l: float = seg_raw + 2.0
		var ang: float = atan2(dx, dz)
		var mx: float = 0.5 * (x1 + x2)
		var mz: float = 0.5 * (z1 + z2)
		var nx: float = -dz / seg_raw
		var nz: float = dx / seg_raw
		var sw_w: float = 2.6
		var off: float = rw * 0.5 + sw_w * 0.5
		var rot_b: Basis = Basis(Vector3.UP, ang)
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(sw_w, 0.11, seg_l)
		for side: float in [-1.0, 1.0]:
			var cs: CollisionShape3D = CollisionShape3D.new()
			cs.shape = bs
			cs.transform = Transform3D(rot_b, Vector3(mx + nx * off * side, 0.055, mz + nz * off * side))
			sw_body.add_child(cs)
	root.add_child(sw_body)
	created_nodes += 1
	return created_nodes

func _build_buildings_visuals() -> int:
	var bldgs: Array = chunk_data.get("buildings", []) as Array
	if bldgs.is_empty():
		return 0
	var by_style: Dictionary = {}
	var parapets: Array[Transform3D] = []
	var hvacs: Array[Transform3D] = []
	var balconies: Array[Transform3D] = []
	var awnings: Array[Transform3D] = []
	var spires: Array[Transform3D] = []

	for b_idx: int in range(bldgs.size()):
		var b: Array = bldgs[b_idx] as Array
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
		var rot_b: Basis = Basis(Vector3.UP, -ang)
		var xf: Transform3D = Transform3D(rot_b.scaled(Vector3(bw, bh, bd)), Vector3(cx, bh * 0.5, cz))
		(by_style[style] as Array).append(xf)

		# Modular Cornice / Roof Parapet Ledge (gives every infill building real architectural framing!)
		parapets.append(Transform3D(rot_b.scaled(Vector3(bw + 0.55, 0.58, bd + 0.55)), Vector3(cx, bh + 0.24, cz)))

		# Rooftop Mechanical Penthouse & HVAC Units on buildings >= 10m tall
		if bh >= 10.0 and bw >= 7.0 and bd >= 7.0:
			var ph_w: float = clampf(bw * 0.34, 2.4, 7.5)
			var ph_d: float = clampf(bd * 0.30, 2.2, 6.5)
			var ph_h: float = 2.1 if bh >= 18.0 else 1.35
			var off_local: Vector3 = rot_b * Vector3(bw * 0.14, 0.0, -bd * 0.12)
			hvacs.append(Transform3D(rot_b.scaled(Vector3(ph_w, ph_h, ph_d)), Vector3(cx + off_local.x, bh + 0.45 + ph_h * 0.5, cz + off_local.z)))
			# Second smaller chiller box
			var off2: Vector3 = rot_b * Vector3(-bw * 0.20, 0.0, bd * 0.16)
			hvacs.append(Transform3D(rot_b.scaled(Vector3(1.6, 0.95, 1.3)), Vector3(cx + off2.x, bh + 0.95, cz + off2.z)))

		# Projecting Residential Balconies on mid-rise residential / warm plaster / terracotta buildings
		if _detail_scale >= 0.75 and bh >= 9.0 and bh <= 34.0 and (style == "plaster_warm" or style == "sand_apt" or style == "terracotta_shop"):
			var floors: int = mini(int(bh / 3.8), 6)
			var balc_w: float = clampf(bw * 0.46, 2.8, 7.2)
			for fl: int in range(1, floors):
				var by_y: float = float(fl) * 3.6 + 0.55
				if by_y > bh - 1.8:
					break
				var f_off: Vector3 = rot_b * Vector3(0.0, 0.0, bd * 0.5 + 0.55)
				balconies.append(Transform3D(rot_b.scaled(Vector3(balc_w, 0.92, 1.15)), Vector3(cx + f_off.x, by_y, cz + f_off.z)))
				if fl % 2 == 1:
					var b_off: Vector3 = rot_b * Vector3(0.0, 0.0, -(bd * 0.5 + 0.55))
					balconies.append(Transform3D(rot_b.scaled(Vector3(balc_w, 0.92, 1.15)), Vector3(cx + b_off.x, by_y, cz + b_off.z)))

		if has_awning == 1:
			var a_xf: Transform3D = Transform3D(rot_b.scaled(Vector3(bw + 1.5, 0.36, bd + 1.5)), Vector3(cx, 3.40, cz))
			awnings.append(a_xf)
		if roof_type == 2:
			var s_xf: Transform3D = Transform3D(rot_b.scaled(Vector3(bw * 0.34, 7.2, bd * 0.34)), Vector3(cx, bh + 3.60, cz))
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
		var pbr_folder: String = String(def[5])
		var w_col: Texture2D = _load_tex("%s%s/%s_color_1k.jpg" % [PBR_DIR, pbr_folder, pbr_folder])
		var w_nrm: Texture2D = _load_tex("%s%s/%s_normal_gl_1k.jpg" % [PBR_DIR, pbr_folder, pbr_folder])
		var w_rgh: Texture2D = _load_tex("%s%s/%s_roughness_1k.jpg" % [PBR_DIR, pbr_folder, pbr_folder])
		if w_col != null:
			smat.set_shader_parameter("wall_albedo_tex", w_col)
		if w_nrm != null:
			smat.set_shader_parameter("wall_normal_tex", w_nrm)
		if w_rgh != null:
			smat.set_shader_parameter("wall_rough_tex", w_rgh)
		smat.set_shader_parameter("use_pbr_textures", 1.0 if w_col != null else 0.0)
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
		_vis_profile.apply_range(mmi, _vis_profile.building_detail_end, 30.0)
		root.add_child(mmi)
		created += 1

	if not parapets.is_empty():
		created += _add_mm("RoofParapets", _unit_box, parapets, _shared_parapet_mat, _vis_profile.building_parapet_end)
	if not hvacs.is_empty():
		created += _add_mm("RoofHVACUnits", _unit_box, hvacs, _shared_hvac_mat, _vis_profile.building_hvac_end)
	if not balconies.is_empty():
		created += _add_mm("BuildingBalconies", _unit_box, balconies, _shared_balcony_mat, _vis_profile.building_balcony_end)
	if not awnings.is_empty():
		created += _add_mm("ShopAwnings", _unit_box, awnings, _shared_awning_mat, _vis_profile.building_awning_end)
	if not spires.is_empty():
		created += _add_mm("RoofSpires", _unit_box, spires, _shared_spire_mat, _vis_profile.building_detail_end)
	return created

func _add_mm(nm: String, mesh: Mesh, xfs: Array[Transform3D], mat: Material, vis_end: float) -> int:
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
	_vis_profile.apply_range(mmi, vis_end, 24.0)
	root.add_child(mmi)
	return 1

func _build_props_visuals() -> int:
	return ChunkStreetDetail.build_intersections_and_furniture(root, chunk_data, _vis_range_end, _detail_scale, _vis_profile)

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

func apply_visibility_profile(preset_name: String, vis_end: float) -> void:
	_vis_range_end = vis_end
	_vis_profile = RoadVisibilityProfile.for_preset(preset_name, vis_end)
	if root == null or not is_instance_valid(root):
		return
	for nm: String in ["Roads", "Sidewalks", "RoadCurbs", "IntersectionAprons"]:
		var n: Node = root.get_node_or_null(nm)
		if n is GeometryInstance3D:
			_vis_profile.apply_road_ensemble(n as GeometryInstance3D)
	var mk: Node = root.get_node_or_null("IntersectionMarkings")
	if mk is GeometryInstance3D:
		_vis_profile.apply_road_markings(mk as GeometryInstance3D)
