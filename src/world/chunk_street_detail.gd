class_name ChunkStreetDetail
extends RefCounted

## Builds AAA mobile street markings (4-way Zebra Crosswalks, Stop Bars, Turn Arrows,
## Storm Drains & Manholes) via batched MultiMeshes, and places real 3D PBR street furniture
## (MIT Gridfall Props: lamps, traffic lights, stop signs, bus shelters, benches, planters,
## hydrants, bollards, trash bins) and real 3D trees (Oak, Elm, Date Palm) per chunk.

const PROPS_DIR: String = "res://src/assets/mit/gridfall_props/"
const TREES_DIR: String = "res://src/assets/cc_by/trees/"
const ARABIC_FONT_PATH: String = "res://src/assets/fonts/IBMPlexSansArabic-SemiBold.ttf"
const DISTRICT_ARABIC_NAMES: Dictionary = {
	"downtown": "وسط المدينة — شارع النور",
	"midtown": "ميدتاون — الجادة المركزية",
	"financial": "الحي المالي — برج نوفارا",
	"old_town": "البلدة القديمة — السوق التراثي",
	"central_park": "الحديقة المركزية",
	"beach_riviera": "كورنيش الريفييرا",
	"yacht_marina": "مرسى اليخوت",
	"airport": "مطار نوفارا الدولي",
	"industrial": "المنطقة الصناعية",
	"drift_harbor": "ميناء الدرفت",
	"race_circuit": "حلبة نوفارا للسباقات",
	"stunt_park": "ساحة الاستعراضات",
	"desert_city": "المدينة الصحراوية",
}

static var _unit_box: BoxMesh = null
static var _unit_cyl: CylinderMesh = null
static var _paint_white_mat: StandardMaterial3D = null
static var _manhole_mat: StandardMaterial3D = null
static var _scene_cache: Dictionary = {}

static func _ensure_shared() -> void:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	if _unit_cyl == null:
		_unit_cyl = CylinderMesh.new()
		_unit_cyl.top_radius = 0.5
		_unit_cyl.bottom_radius = 0.5
		_unit_cyl.height = 1.0
		_unit_cyl.radial_segments = 10
	if _paint_white_mat == null:
		_paint_white_mat = StandardMaterial3D.new()
		_paint_white_mat.albedo_color = Color(0.84, 0.84, 0.81)
		_paint_white_mat.roughness = 0.82
		_paint_white_mat.metallic = 0.0
	if _manhole_mat == null:
		_manhole_mat = StandardMaterial3D.new()
		_manhole_mat.albedo_color = Color(0.20, 0.21, 0.23)
		_manhole_mat.roughness = 0.56
		_manhole_mat.metallic = 0.52

static func _get_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	if ps != null:
		_scene_cache[path] = ps
	return ps

static func build_intersections_and_furniture(
	root: Node3D,
	chunk_data: Dictionary,
	vis_end: float,
	detail_scale: float = 1.0,
	profile: RoadVisibilityProfile = null) -> int:
	_ensure_shared()
	var vp: RoadVisibilityProfile = profile if profile != null else RoadVisibilityProfile.for_preset("medium", vis_end)
	var created: int = 0
	var inters: Array = chunk_data.get("intersections", []) as Array
	var props: Array = chunk_data.get("props", []) as Array

	# 1. Batched Zebra Crosswalks, Stop Bars, Turn Arrows & Cast-Iron Manholes at all real intersections!
	var stripe_xfs: Array[Transform3D] = []
	var manhole_xfs: Array[Transform3D] = []
	for iv: Variant in inters:
		var it: Array = iv as Array
		if it.size() < 3:
			continue
		var ix: float = float(it[0])
		var iz: float = float(it[1])
		var rw: float = clampf(float(it[2]), 10.0, 22.0)
		var half_r: float = rw * 0.5
		var off: float = half_r + 1.8
		var stripe_cnt: int = clampi(int(rw / 2.2), 4, 7)
		var step: float = (rw - 2.0) / float(maxi(stripe_cnt - 1, 1))

		# North & South Zebra Crosswalks + Stop Bars
		for s_dir: float in [-1.0, 1.0]:
			var cz: float = iz + s_dir * off
			for k: int in range(stripe_cnt):
				var sx: float = ix - (rw - 2.0) * 0.5 + float(k) * step
				stripe_xfs.append(Transform3D(Basis().scaled(Vector3(0.55, 0.015, 2.8)), Vector3(sx, 0.052, cz)))
			# Thick Stop Bar + directional lane arrow behind crosswalk
			var bar_z: float = iz + s_dir * (off + 2.4)
			stripe_xfs.append(Transform3D(Basis().scaled(Vector3(half_r - 0.8, 0.015, 0.45)), Vector3(ix + s_dir * (half_r * 0.48), 0.052, bar_z)))
			var arr_z: float = iz + s_dir * (off + 5.8)
			stripe_xfs.append(Transform3D(Basis().scaled(Vector3(0.32, 0.015, 2.6)), Vector3(ix + s_dir * (half_r * 0.48), 0.052, arr_z)))
			stripe_xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(35.0)).scaled(Vector3(0.28, 0.015, 1.05)), Vector3(ix + s_dir * (half_r * 0.48) - 0.30, 0.052, arr_z - s_dir * 0.85)))
			stripe_xfs.append(Transform3D(Basis(Vector3.UP, deg_to_rad(-35.0)).scaled(Vector3(0.28, 0.015, 1.05)), Vector3(ix + s_dir * (half_r * 0.48) + 0.30, 0.052, arr_z - s_dir * 0.85)))

		# East & West Zebra Crosswalks + Stop Bars
		for s_dir: float in [-1.0, 1.0]:
			var cx: float = ix + s_dir * off
			for k: int in range(stripe_cnt):
				var sz: float = iz - (rw - 2.0) * 0.5 + float(k) * step
				stripe_xfs.append(Transform3D(Basis().scaled(Vector3(2.8, 0.015, 0.55)), Vector3(cx, 0.052, sz)))
			var bar_x: float = ix + s_dir * (off + 2.4)
			stripe_xfs.append(Transform3D(Basis().scaled(Vector3(0.45, 0.015, half_r - 0.8)), Vector3(bar_x, 0.052, iz - s_dir * (half_r * 0.48))))

		# Cast-iron manhole cover & curb storm drains
		manhole_xfs.append(Transform3D(Basis().scaled(Vector3(0.92, 0.02, 0.92)), Vector3(ix + 1.8, 0.050, iz - 1.6)))
		manhole_xfs.append(Transform3D(Basis().scaled(Vector3(0.68, 0.02, 0.44)), Vector3(ix + half_r - 0.55, 0.050, iz + off + 1.2)))

	if not stripe_xfs.is_empty():
		created += _add_mm(root, "IntersectionMarkings", _unit_box, stripe_xfs, _paint_white_mat, vp.road_markings_end, vp.road_markings_margin)
	if not manhole_xfs.is_empty():
		created += _add_mm(root, "RoadManholes", _unit_cyl, manhole_xfs, _manhole_mat, vp.road_manholes_end, 18.0)

	# 2. Real 3D PBR Traffic Lights & Hydrants at Major Intersections (strictly capped for mobile FPS!)
	var max_inters: int = clampi(int(round(4.0 * detail_scale)), 1, 5)
	for i: int in range(mini(inters.size(), max_inters)):
		var it: Array = inters[i] as Array
		var ix: float = float(it[0])
		var iz: float = float(it[1])
		var half_r: float = clampf(float(it[2]), 10.0, 22.0) * 0.5 + 1.1
		if _spawn_prop(root, PROPS_DIR + "traffic_light.glb", Vector3(ix - half_r, 0.11, iz + half_r), 0.0, 1.0, vp.prop_large_end):
			created += 1
		if _spawn_prop(root, PROPS_DIR + "traffic_light.glb", Vector3(ix + half_r, 0.11, iz - half_r), 180.0, 1.0, vp.prop_large_end):
			created += 1
		if detail_scale >= 0.8 and i % 2 == 0:
			if _spawn_prop(root, PROPS_DIR + "hydrant.glb", Vector3(ix + half_r + 0.6, 0.11, iz + half_r + 1.5), 0.0, 1.0, vp.prop_small_end):
				created += 1

	# 3. Real 3D PBR Street Lamps, Bus Shelters, Planters, Benches & Real 3D Trees (ZERO primitive spheres/cylinders!)
	var max_props: int = clampi(int(round(14.0 * detail_scale)), 4, 18)
	var spawned: int = 0
	var tree_choices: Array[String] = [TREES_DIR + "oak_tree.glb", TREES_DIR + "elm_tree.glb", TREES_DIR + "date_palm.glb"]
	for idx: int in range(props.size()):
		if spawned >= max_props:
			break
		var p: Array = props[idx] as Array
		if p.size() < 4:
			continue
		var kind: String = String(p[0])
		var px: float = float(p[1])
		var pz: float = float(p[2])
		var v: float = float(p[3])
		if kind == "lamp":
			if _spawn_prop(root, PROPS_DIR + "lamp_street.glb", Vector3(px, 0.11, pz), rad_to_deg(v), 1.0, vp.prop_large_end):
				created += 1
				spawned += 1
		elif kind == "tree":
			var use_palm: bool = pz > 520.0 or pz < -1020.0 or (idx % 2 == 0)
			var tpath: String = tree_choices[2] if use_palm else tree_choices[idx % 2]
			var tsc: float = clampf(v, 0.85, 1.12) if use_palm else clampf(v * 0.66, 0.56, 0.76)
			if _spawn_prop(root, tpath, Vector3(px, 0.10, pz), float((idx * 53) % 360), tsc, vp.tree_end):
				created += 1
				spawned += 1
		elif kind == "bus_stop":
			if _spawn_prop(root, PROPS_DIR + "bus_shelter.glb", Vector3(px, 0.11, pz), rad_to_deg(v), 1.0, vp.prop_large_end):
				created += 1
				spawned += 1
			if detail_scale >= 0.8 and _spawn_prop(root, PROPS_DIR + "bench_park.glb", Vector3(px + 2.8, 0.11, pz), rad_to_deg(v), 1.0, vp.prop_small_end):
				created += 1
				spawned += 1
	# 4. Arabic District Street Sign at primary intersection of each chunk (zero-bloat 1 sign/chunk!)
	if not inters.is_empty():
		var it0: Array = inters[0] as Array
		if it0.size() >= 3:
			var dist_id: String = String(chunk_data.get("district", "downtown"))
			var sign_txt: String = String(chunk_data.get("district_ar", DISTRICT_ARABIC_NAMES.get(dist_id, "مدينة نوفارا")))
			var ix0: float = float(it0[0])
			var iz0: float = float(it0[1])
			var off0: float = clampf(float(it0[2]), 10.0, 22.0) * 0.5 + 2.1
			if Vector2(ix0 + off0, iz0 + off0 + 24.5).length() < 50.0:
				return created
			var lbl: Label3D = Label3D.new()
			lbl.name = "DistrictStreetSign"
			lbl.text = sign_txt
			lbl.pixel_size = 0.012
			lbl.font_size = 28
			lbl.modulate = Color(0.96, 0.98, 1.0)
			lbl.outline_modulate = Color(0.05, 0.14, 0.24)
			lbl.outline_size = 8
			lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			lbl.position = Vector3(ix0 + off0, 3.65, iz0 + off0)
			lbl.visibility_range_end = minf(vp.prop_large_end, 130.0)
			lbl.visibility_range_end_margin = 16.0
			if ResourceLoader.exists(ARABIC_FONT_PATH):
				var fnt: Font = load(ARABIC_FONT_PATH) as Font
				if fnt != null:
					lbl.font = fnt
			root.add_child(lbl)
			created += 1

	return created

static func _spawn_prop(root: Node3D, path: String, pos: Vector3, yaw_deg: float, sc: float, vis_end: float) -> bool:
	var ps: PackedScene = _get_scene(path)
	if ps == null:
		return false
	var inst: Node3D = ps.instantiate() as Node3D
	if inst == null:
		return false
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = Vector3.ONE * sc
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.visibility_range_end = vis_end
			mi.visibility_range_end_margin = 20.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for ch: Node in cur.get_children():
			stack.append(ch)
	root.add_child(inst)
	return true

static func _add_mm(root: Node3D, nm: String, mesh: Mesh, xfs: Array[Transform3D], mat: Material, vis_end: float, margin: float = 22.0) -> int:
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
	mmi.visibility_range_end_margin = margin
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	root.add_child(mmi)
	return 1
