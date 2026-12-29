class_name CityChunkBuilder
extends RefCounted
## Incremental frame-budgeted builder for one 256m x 256m Novara city chunk (v0.17.1).
## - Globally shared asphalt & style ShaderMaterials (cuts ~140 duplicate binds to 10 total!)
## - Extrudes real concave OpenCities building_polys + matching convex-decomposed colliders
## - Clean plain unmarked asphalt material for circular intersection aprons & hub cap
## - Disables unnecessary triplanar taps on simple PBR materials for Mali-G57 performance

const FADE_SHADER: Shader = preload("res://src/world/fade_building.gdshader")
const ASPHALT_SHADER: Shader = preload("res://src/world/eye_friendly_asphalt.gdshader")
const PBR_DIR: String = "res://src/assets/cc0/polyhaven_pbr/"

const STYLE_DEFS: Dictionary = {
	"glass_tower":     [Color(0.24, 0.39, 0.52), Color(0.06, 0.17, 0.29), 0.18, 0.56, 0.88, "metal_plate"],
	"modern_concrete": [Color(0.80, 0.77, 0.71), Color(0.11, 0.18, 0.26), 0.74, 0.08, 0.52, "concrete_floor_worn_001"],
	"steel_office":    [Color(0.46, 0.52, 0.58), Color(0.08, 0.18, 0.28), 0.34, 0.48, 0.72, "metal_plate"],
	"terracotta_shop": [Color(0.84, 0.68, 0.54), Color(0.13, 0.16, 0.21), 0.82, 0.04, 0.40, "red_brick_03"],
	"plaster_warm":    [Color(0.90, 0.84, 0.74), Color(0.13, 0.17, 0.23), 0.84, 0.03, 0.38, "painted_plaster_wall"],
	"sand_apt":        [Color(0.86, 0.78, 0.65), Color(0.12, 0.16, 0.22), 0.85, 0.03, 0.38, "beige_wall_001"],
	"industrial_bay":  [Color(0.56, 0.58, 0.60), Color(0.11, 0.14, 0.18), 0.76, 0.24, 0.22, "concrete_floor_02"],
	"concrete_dark":   [Color(0.36, 0.39, 0.44), Color(0.10, 0.14, 0.20), 0.72, 0.24, 0.32, "concrete_floor_worn_001"],
}

static var _shared_asphalt_mat: ShaderMaterial = null
static var _shared_asphalt_plain_mat: ShaderMaterial = null
static var _shared_sidewalk_mat: StandardMaterial3D = null
static var _shared_curb_mat: StandardMaterial3D = null
static var _shared_parapet_mat: StandardMaterial3D = null
static var _shared_hvac_mat: StandardMaterial3D = null
static var _shared_balcony_mat: StandardMaterial3D = null
static var _shared_awning_mat: StandardMaterial3D = null
static var _shared_spire_mat: StandardMaterial3D = null
static var _shared_style_mats: Dictionary = {}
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

static func _make_pbr_mat(folder: String, tint: Color, rough: float, metal: float, scale_xy: float, norm_scale: float, triplanar: bool = false) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = triplanar
	m.uv1_world_triplanar = triplanar
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_scale = Vector3(scale_xy, scale_xy, scale_xy)
	var alb: Texture2D = _load_tex("%s%s/%s_color_1k.jpg" % [PBR_DIR, folder, folder])
	var nrm: Texture2D = _load_tex("%s%s/%s_normal_gl_1k.jpg" % [PBR_DIR, folder, folder])
	if alb != null:
		m.albedo_texture = alb
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = norm_scale
	return m

static func _make_asphalt(markings: float, gutter: float) -> ShaderMaterial:
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = ASPHALT_SHADER
	var a_col: Texture2D = _load_tex(PBR_DIR + "asphalt_02/asphalt_02_color_1k.jpg")
	var a_nrm: Texture2D = _load_tex(PBR_DIR + "asphalt_02/asphalt_02_normal_gl_1k.jpg")
	var a_rgh: Texture2D = _load_tex(PBR_DIR + "asphalt_02/asphalt_02_roughness_1k.jpg")
	if a_col != null: sm.set_shader_parameter("albedo_tex", a_col)
	if a_nrm != null: sm.set_shader_parameter("normal_tex", a_nrm)
	if a_rgh != null: sm.set_shader_parameter("rough_tex", a_rgh)
	sm.set_shader_parameter("base_tint", Color(0.21, 0.22, 0.25))
	sm.set_shader_parameter("detail_tile_m", 6.5)
	sm.set_shader_parameter("detail_strength", 0.45)
	sm.set_shader_parameter("normal_strength", 0.55)
	sm.set_shader_parameter("macro_strength", 0.08)
	sm.set_shader_parameter("fade_start_m", 28.0)
	sm.set_shader_parameter("fade_end_m", 110.0)
	sm.set_shader_parameter("roughness_base", 0.80)
	sm.set_shader_parameter("markings_enabled", markings)
	sm.set_shader_parameter("gutter_strength", gutter)
	return sm

static func _ensure_shared() -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	if _shared_asphalt_mat == null:
		_shared_asphalt_mat = _make_asphalt(1.0, 1.0)
	if _shared_asphalt_plain_mat == null:
		_shared_asphalt_plain_mat = _make_asphalt(0.0, 0.0)
	if _shared_sidewalk_mat == null:
		_shared_sidewalk_mat = _make_pbr_mat("hexagonal_concrete_paving", Color(0.80, 0.76, 0.70), 0.88, 0.0, 1.2, 0.38, false)
	if _shared_curb_mat == null:
		_shared_curb_mat = _make_pbr_mat("concrete_floor_02", Color(0.68, 0.65, 0.60), 0.86, 0.0, 1.0, 0.30, false)
	if _shared_parapet_mat == null:
		_shared_parapet_mat = _make_pbr_mat("concrete_floor_worn_001", Color(0.70, 0.68, 0.64), 0.86, 0.04, 1.0, 0.25, false)
	if _shared_hvac_mat == null:
		_shared_hvac_mat = _make_pbr_mat("metal_plate", Color(0.58, 0.61, 0.65), 0.48, 0.50, 1.0, 0.28, false)
	if _shared_balcony_mat == null:
		_shared_balcony_mat = _make_pbr_mat("concrete_floor_02", Color(0.78, 0.76, 0.72), 0.82, 0.08, 1.0, 0.25, false)
	if _shared_awning_mat == null:
		_shared_awning_mat = StandardMaterial3D.new()
		_shared_awning_mat.albedo_color = Color(0.20, 0.22, 0.26)
		_shared_awning_mat.roughness = 0.44
		_shared_awning_mat.metallic = 0.52
	if _shared_spire_mat == null:
		_shared_spire_mat = _make_pbr_mat("metal_plate", Color(0.36, 0.40, 0.46), 0.38, 0.60, 1.0, 0.28, false)

static func _get_shared_style_mat(style_key: String) -> ShaderMaterial:
	if _shared_style_mats.has(style_key):
		return _shared_style_mats[style_key] as ShaderMaterial
	var def: Array = STYLE_DEFS.get(style_key, STYLE_DEFS["plaster_warm"]) as Array
	var smat: ShaderMaterial = ShaderMaterial.new()
	smat.shader = FADE_SHADER
	var pbr_folder: String = String(def[5])
	var w_col: Texture2D = _load_tex("%s%s/%s_color_1k.jpg" % [PBR_DIR, pbr_folder, pbr_folder])
	var w_nrm: Texture2D = _load_tex("%s%s/%s_normal_gl_1k.jpg" % [PBR_DIR, pbr_folder, pbr_folder])
	var w_rgh: Texture2D = _load_tex("%s%s/%s_roughness_1k.jpg" % [PBR_DIR, pbr_folder, pbr_folder])
	if w_col != null: smat.set_shader_parameter("wall_albedo_tex", w_col)
	if w_nrm != null: smat.set_shader_parameter("wall_normal_tex", w_nrm)
	if w_rgh != null: smat.set_shader_parameter("wall_rough_tex", w_rgh)
	smat.set_shader_parameter("use_pbr_textures", 1.0 if w_col != null else 0.0)
	smat.set_shader_parameter("base_color", def[0] as Color)
	smat.set_shader_parameter("window_color", def[1] as Color)
	smat.set_shader_parameter("roughness_val", float(def[2]))
	smat.set_shader_parameter("metallic_val", float(def[3]))
	smat.set_shader_parameter("glass_ratio", float(def[4]))
	_shared_style_mats[style_key] = smat
	return smat

static func get_shared_asphalt_material() -> ShaderMaterial:
	_ensure_shared()
	return _shared_asphalt_mat

static func get_shared_plain_asphalt_material() -> ShaderMaterial:
	_ensure_shared()
	return _shared_asphalt_plain_mat

static func set_global_night_emission(level: float) -> void:
	for sm_var: Variant in _shared_style_mats.values():
		var sm: ShaderMaterial = sm_var as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("night_emission", level)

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
	var preset_name: String = "high" if detail_scale >= 0.90 else ("low" if detail_scale <= 0.55 else "medium")
	_vis_profile = RoadVisibilityProfile.for_preset(preset_name, _vis_range_end)
	root = Node3D.new()
	root.name = "Chunk_%d_%d" % [c.x, c.y]

func step_build(node_budget: int) -> int:
	if is_complete:
		return 0
	var created: int = 0
	if _stage == 0:
		created += _build_roads_and_sidewalks()
		_stage = 1
		if created >= node_budget: return created
	if _stage == 1:
		created += _build_buildings_visuals()
		_stage = 2
		return created
	if _stage == 2:
		created += _build_props_visuals()
		_stage = 3
		return created
	if _stage == 3:
		created += _build_building_colliders(maxi(node_budget - created, 4))
		if _bldg_col_idx >= (chunk_data.get("buildings", []) as Array).size():
			_stage = 4
		if created >= node_budget: return created
	if _stage == 4:
		created += _build_real_landmarks(maxi(node_budget - created, 2))
		if _landmark_idx >= (chunk_data.get("landmarks_3d", []) as Array).size():
			_stage = 5
		if created >= node_budget: return created
	if _stage == 5:
		created += _build_stunt_ramps()
		_stage = 6
		is_complete = true
	return created

func _build_roads_and_sidewalks() -> int:
	return RoadRibbonBuilder.build_chunk_road_network(
		root, chunk_data, _shared_asphalt_mat, _shared_sidewalk_mat, _shared_curb_mat, _vis_profile, _shared_asphalt_plain_mat
	)

func _build_buildings_visuals() -> int:
	var bldgs: Array = chunk_data.get("buildings", []) as Array
	if bldgs.is_empty():
		return 0
	var polys_map: Dictionary = chunk_data.get("building_polys", {}) as Dictionary
	var by_style: Dictionary = {}
	var poly_st_by_style: Dictionary = {}
	var st_poly_parapets: SurfaceTool = SurfaceTool.new()
	var has_poly_parapets: bool = false
	var parapets: Array[Transform3D] = []
	var hvacs: Array[Transform3D] = []
	var balconies: Array[Transform3D] = []
	var awnings: Array[Transform3D] = []
	var spires: Array[Transform3D] = []
	var podiums: Array[Transform3D] = []
	var setbacks: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	var fins: Array[Transform3D] = []

	for b_idx: int in range(bldgs.size()):
		var b: Array = bldgs[b_idx] as Array
		var cx: float = float(b[0]); var cz: float = float(b[1])
		var bw: float = float(b[2]); var bd: float = float(b[3])
		var bh: float = float(b[4]); var ang: float = float(b[5])
		var style: String = String(b[6])
		var has_awning: int = int(b[8]) if b.size() > 8 else 0
		var roof_type: int = int(b[9]) if b.size() > 9 else 0

		var poly_key: String = str(b_idx)
		if polys_map.has(poly_key):
			var poly_pts: PackedVector2Array = BuildingPolyExtruder.parse_poly(polys_map[poly_key] as Array)
			if poly_pts.size() >= 3:
				if not poly_st_by_style.has(style):
					var pst: SurfaceTool = SurfaceTool.new()
					pst.begin(Mesh.PRIMITIVE_TRIANGLES)
					poly_st_by_style[style] = pst
				var seed_v: float = fposmod(absf(cx * 0.13 + cz * 0.29) + 0.07, 0.99)
				if BuildingPolyExtruder.append_extruded_polygon(poly_st_by_style[style] as SurfaceTool, cx, cz, poly_pts, bh, seed_v):
					if not has_poly_parapets:
						st_poly_parapets.begin(Mesh.PRIMITIVE_TRIANGLES)
						has_poly_parapets = true
					BuildingPolyExtruder.append_polygon_parapet(st_poly_parapets, cx, cz, poly_pts, bh)
					continue

		if not by_style.has(style):
			by_style[style] = []
		var rot_b: Basis = Basis(Vector3.UP, -ang)
		(by_style[style] as Array).append(Transform3D(rot_b.scaled(Vector3(bw, bh, bd)), Vector3(cx, bh * 0.5, cz)))
		parapets.append(Transform3D(rot_b.scaled(Vector3(bw + 0.55, 0.58, bd + 0.55)), Vector3(cx, bh + 0.24, cz)))
		DubaiArchitecture.collect_tower_tiers(cx, cz, bw, bd, bh, rot_b, style, roof_type, _detail_scale, podiums, setbacks, crowns, fins, spires, parapets)

		if bh >= 10.0 and bw >= 7.0 and bd >= 7.0:
			var off_local: Vector3 = rot_b * Vector3(bw * 0.14, 0.0, -bd * 0.12)
			var ph_h: float = 2.1 if bh >= 18.0 else 1.35
			hvacs.append(Transform3D(rot_b.scaled(Vector3(clampf(bw * 0.34, 2.4, 7.5), ph_h, clampf(bd * 0.30, 2.2, 6.5))), Vector3(cx + off_local.x, bh + 0.45 + ph_h * 0.5, cz + off_local.z)))
		if _detail_scale >= 0.72 and bh >= 9.0 and bh <= 38.0 and (style == "plaster_warm" or style == "sand_apt" or style == "terracotta_shop"):
			var floors: int = mini(int(bh / 3.8), 5)
			var balc_w: float = clampf(bw * 0.46, 2.8, 7.2)
			for fl: int in range(1, floors):
				var by_y: float = float(fl) * 3.6 + 0.55
				if by_y > bh - 1.8: break
				var f_off: Vector3 = rot_b * Vector3(0.0, 0.0, bd * 0.5 + 0.52)
				balconies.append(Transform3D(rot_b.scaled(Vector3(balc_w, 0.90, 1.10)), Vector3(cx + f_off.x, by_y, cz + f_off.z)))
		if has_awning == 1:
			awnings.append(Transform3D(rot_b.scaled(Vector3(bw + 1.4, 0.32, bd + 1.4)), Vector3(cx, 3.65, cz)))

	var created: int = 0
	var cast_bldg_sh: bool = _detail_scale >= 0.65
	for style_key: String in by_style.keys():
		var xfs: Array = by_style[style_key] as Array
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _unit_box
		mm.instance_count = xfs.size()
		for i: int in range(xfs.size()):
			mm.set_instance_transform(i, xfs[i] as Transform3D)
		var smat: ShaderMaterial = _get_shared_style_mat(style_key)
		if not fade_materials.has(smat):
			fade_materials.append(smat)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "Bldgs_%s" % style_key
		mmi.multimesh = mm
		mmi.material_override = smat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_bldg_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vis_profile.apply_range(mmi, _vis_profile.building_detail_end, 30.0)
		root.add_child(mmi)
		created += 1

	for style_p: String in poly_st_by_style.keys():
		var pst: SurfaceTool = poly_st_by_style[style_p] as SurfaceTool
		var mi_p: MeshInstance3D = MeshInstance3D.new()
		mi_p.name = "PolyBldgs_%s" % style_p
		mi_p.mesh = pst.commit()
		var smat_p: ShaderMaterial = _get_shared_style_mat(style_p)
		mi_p.material_override = smat_p
		mi_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_bldg_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vis_profile.apply_range(mi_p, _vis_profile.building_detail_end, 30.0)
		root.add_child(mi_p)
		created += 1

	if has_poly_parapets:
		var mi_pp: MeshInstance3D = MeshInstance3D.new()
		mi_pp.name = "PolyRoofParapets"
		mi_pp.mesh = st_poly_parapets.commit()
		mi_pp.material_override = _shared_parapet_mat
		mi_pp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vis_profile.apply_range(mi_pp, _vis_profile.building_parapet_end, 24.0)
		root.add_child(mi_pp)
		created += 1

	if not podiums.is_empty(): created += _add_mm("TowerPodiums", _unit_box, podiums, _shared_parapet_mat, _vis_profile.building_detail_end)
	if not setbacks.is_empty(): created += _add_mm("TowerSetbacks", _unit_box, setbacks, _shared_spire_mat, _vis_profile.building_detail_end)
	if not crowns.is_empty(): created += _add_mm("TowerCrowns", _unit_box, crowns, _shared_hvac_mat, _vis_profile.building_detail_end)
	if not fins.is_empty(): created += _add_mm("TowerFins", _unit_box, fins, _shared_spire_mat, _vis_profile.building_balcony_end)
	if not parapets.is_empty(): created += _add_mm("RoofParapets", _unit_box, parapets, _shared_parapet_mat, _vis_profile.building_parapet_end)
	if not hvacs.is_empty(): created += _add_mm("RoofHVACUnits", _unit_box, hvacs, _shared_hvac_mat, _vis_profile.building_hvac_end)
	if not balconies.is_empty(): created += _add_mm("BuildingBalconies", _unit_box, balconies, _shared_balcony_mat, _vis_profile.building_balcony_end)
	if not awnings.is_empty(): created += _add_mm("ShopAwnings", _unit_box, awnings, _shared_awning_mat, _vis_profile.building_awning_end)
	if not spires.is_empty(): created += _add_mm("RoofSpires", _unit_box, spires, _shared_spire_mat, _vis_profile.building_detail_end)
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
	var lp_key: String = "chunk_%d_%d" % [coord.x, coord.y]
	return ChunkStreetDetail.build_intersections_and_furniture(root, chunk_data, _vis_range_end, _detail_scale, _vis_profile, lp_key)

func _build_building_colliders(budget: int) -> int:
	var bldgs: Array = chunk_data.get("buildings", []) as Array
	if bldgs.is_empty():
		return 0
	var polys_map: Dictionary = chunk_data.get("building_polys", {}) as Dictionary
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
		var pk: String = str(_bldg_col_idx)
		if polys_map.has(pk):
			var poly_pts: PackedVector2Array = BuildingPolyExtruder.parse_poly(polys_map[pk] as Array)
			var added_poly: int = BuildingPolyExtruder.add_polygon_colliders(_collider_body, float(b[0]), float(b[1]), poly_pts, float(b[4]))
			if added_poly > 0:
				created += added_poly
				_bldg_col_idx += 1
				continue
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

func set_night_emission(level: float) -> void:
	set_global_night_emission(level)

func set_visibility_end(vis_end: float) -> void:
	_vis_range_end = vis_end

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
