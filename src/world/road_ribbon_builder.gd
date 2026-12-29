class_name RoadRibbonBuilder
extends RefCounted
## Connected Cross-Section Road, Sidewalk, Curb, Curve & Roundabout Ribbon Builder (v0.15.0).
## Inspired by TheDuckCow/godot-road-generator (MIT License) cross-section ribbon extrusion.
## Builds continuous, zero-gap road surfaces + flanking curbs + sidewalks + matching colliders
## for straight roads, Bezier curved roads, 4-way intersections, and roundabouts!

const CURB_WIDTH: float = 0.28
const CURB_HEIGHT: float = 0.13
const SIDEWALK_WIDTH: float = 2.60
const SIDEWALK_HEIGHT: float = 0.11
const ROAD_SURFACE_Y: float = 0.045

## Samples a quadratic Bezier spline from p0 -> ctrl -> p2 into an array of world points.
static func sample_quadratic_curve(p0: Vector3, ctrl: Vector3, p2: Vector3, segments: int = 16) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	var n: int = maxi(segments, 2)
	for i: int in range(n + 1):
		var t: float = float(i) / float(n)
		var omt: float = 1.0 - t
		var pt: Vector3 = (omt * omt) * p0 + (2.0 * omt * t) * ctrl + (t * t) * p2
		pts.append(pt)
	return pts

## Samples a closed circular roundabout centerline ring.
static func sample_roundabout_ring(center: Vector3, radius: float, segments: int = 28) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	var n: int = maxi(segments, 12)
	for i: int in range(n + 1):
		var ang: float = (float(i % n) / float(n)) * TAU
		pts.append(center + Vector3(cos(ang) * radius, 0.0, sin(ang) * radius))
	return pts

## Extrudes a connected road ribbon + flanking granite curbs + raised sidewalks along `centerline`
## and builds matching StaticBody3D trimesh collision shapes so driving & walking never dip or jitter.
## Returns Dictionary with visual MeshInstance3D nodes + generated sidewalk polyline arrays.
static func build_connected_ribbon(
	parent: Node3D,
	ribbon_name: String,
	centerline: PackedVector3Array,
	road_width: float,
	asphalt_mat: Material,
	sidewalk_mat: Material,
	curb_mat: Material,
	build_left_sidewalk: bool = true,
	build_right_sidewalk: bool = true,
	build_collider: bool = true,
	profile: RoadVisibilityProfile = null) -> Dictionary:
	var out: Dictionary = {
		"road_mesh": null,
		"sidewalk_mesh": null,
		"curb_mesh": null,
		"collider": null,
		"left_walk_pts": PackedVector3Array(),
		"right_walk_pts": PackedVector3Array(),
	}
	if centerline.size() < 2:
		return out

	var half_w: float = road_width * 0.5
	var st_road: SurfaceTool = SurfaceTool.new()
	var st_sw: SurfaceTool = SurfaceTool.new()
	var st_curb: SurfaceTool = SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_sw.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_curb.begin(Mesh.PRIMITIVE_TRIANGLES)

	var left_walk: PackedVector3Array = PackedVector3Array()
	var right_walk: PackedVector3Array = PackedVector3Array()
	var cum_len: float = 0.0
	var prev_r_l: Vector3
	var prev_r_r: Vector3
	var prev_c_li: Vector3
	var prev_c_lo: Vector3
	var prev_c_ri: Vector3
	var prev_c_ro: Vector3
	var prev_s_lo: Vector3
	var prev_s_ro: Vector3
	var prev_v: float = 0.0

	for i: int in range(centerline.size()):
		var p: Vector3 = centerline[i]
		var fwd: Vector3
		if i == 0:
			fwd = (centerline[1] - p)
		elif i == centerline.size() - 1:
			fwd = (p - centerline[i - 1])
		else:
			fwd = (centerline[i + 1] - centerline[i - 1])
		fwd.y = 0.0
		if fwd.length_squared() < 1e-6:
			fwd = Vector3.FORWARD
		fwd = fwd.normalized()
		var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)

		if i > 0:
			cum_len += Vector2(p.x - centerline[i - 1].x, p.z - centerline[i - 1].z).length()
		var v_coord: float = cum_len / 8.0

		var ry: float = p.y + ROAD_SURFACE_Y
		var cy: float = p.y + CURB_HEIGHT
		var sy: float = p.y + SIDEWALK_HEIGHT

		var r_l: Vector3 = Vector3(p.x - right.x * half_w, ry, p.z - right.z * half_w)
		var r_r: Vector3 = Vector3(p.x + right.x * half_w, ry, p.z + right.z * half_w)

		var c_li: Vector3 = Vector3(p.x - right.x * half_w, cy, p.z - right.z * half_w)
		var c_lo: Vector3 = Vector3(p.x - right.x * (half_w + CURB_WIDTH), cy, p.z - right.z * (half_w + CURB_WIDTH))
		var c_ri: Vector3 = Vector3(p.x + right.x * half_w, cy, p.z + right.z * half_w)
		var c_ro: Vector3 = Vector3(p.x + right.x * (half_w + CURB_WIDTH), cy, p.z + right.z * (half_w + CURB_WIDTH))

		var s_lo: Vector3 = Vector3(p.x - right.x * (half_w + CURB_WIDTH + SIDEWALK_WIDTH), sy, p.z - right.z * (half_w + CURB_WIDTH + SIDEWALK_WIDTH))
		var s_ro: Vector3 = Vector3(p.x + right.x * (half_w + CURB_WIDTH + SIDEWALK_WIDTH), sy, p.z + right.z * (half_w + CURB_WIDTH + SIDEWALK_WIDTH))

		if build_left_sidewalk:
			var lw_off: float = half_w + CURB_WIDTH + SIDEWALK_WIDTH * 0.5
			left_walk.append(Vector3(p.x - right.x * lw_off, sy, p.z - right.z * lw_off))
		if build_right_sidewalk:
			var rw_off: float = half_w + CURB_WIDTH + SIDEWALK_WIDTH * 0.5
			right_walk.append(Vector3(p.x + right.x * rw_off, sy, p.z + right.z * rw_off))

		if i > 0:
			# Road top deck
			_add_quad(st_road, prev_r_l, prev_r_r, r_r, r_l, 0.0, 1.0, prev_v, v_coord)
			# Left curb (top + vertical road-facing bevel face) & sidewalk deck
			if build_left_sidewalk:
				_add_quad(st_curb, prev_c_lo, prev_c_li, c_li, c_lo, 0.0, 0.25, prev_v, v_coord)
				_add_quad(st_curb, prev_c_li, prev_r_l, r_l, c_li, 0.0, 0.2, prev_v, v_coord)
				_add_quad(st_sw, prev_s_lo, Vector3(prev_c_lo.x, prev_s_lo.y, prev_c_lo.z), Vector3(c_lo.x, s_lo.y, c_lo.z), s_lo, 0.0, 1.0, prev_v, v_coord)
			# Right curb & sidewalk deck
			if build_right_sidewalk:
				_add_quad(st_curb, prev_c_ri, prev_c_ro, c_ro, c_ri, 0.0, 0.25, prev_v, v_coord)
				_add_quad(st_curb, prev_r_r, prev_c_ri, c_ri, r_r, 0.0, 0.2, prev_v, v_coord)
				_add_quad(st_sw, Vector3(prev_c_ro.x, prev_s_ro.y, prev_c_ro.z), prev_s_ro, s_ro, Vector3(c_ro.x, s_ro.y, c_ro.z), 0.0, 1.0, prev_v, v_coord)

		prev_r_l = r_l; prev_r_r = r_r
		prev_c_li = c_li; prev_c_lo = c_lo; prev_c_ri = c_ri; prev_c_ro = c_ro
		prev_s_lo = s_lo; prev_s_ro = s_ro; prev_v = v_coord

	st_road.generate_normals()
	var road_mesh_res: ArrayMesh = st_road.commit()
	var mi_road: MeshInstance3D = MeshInstance3D.new()
	mi_road.name = ribbon_name + "_Road"
	mi_road.mesh = road_mesh_res
	mi_road.material_override = asphalt_mat
	mi_road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if profile != null:
		profile.apply_road_ensemble(mi_road)
	parent.add_child(mi_road)
	out["road_mesh"] = mi_road

	var sw_mesh_res: ArrayMesh = null
	if build_left_sidewalk or build_right_sidewalk:
		st_sw.generate_normals()
		sw_mesh_res = st_sw.commit()
		var mi_sw: MeshInstance3D = MeshInstance3D.new()
		mi_sw.name = ribbon_name + "_Sidewalk"
		mi_sw.mesh = sw_mesh_res
		mi_sw.material_override = sidewalk_mat
		mi_sw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if profile != null:
			profile.apply_road_ensemble(mi_sw)
		parent.add_child(mi_sw)
		out["sidewalk_mesh"] = mi_sw

		st_curb.generate_normals()
		var mi_curb: MeshInstance3D = MeshInstance3D.new()
		mi_curb.name = ribbon_name + "_Curb"
		mi_curb.mesh = st_curb.commit()
		mi_curb.material_override = curb_mat
		mi_curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if profile != null:
			profile.apply_road_ensemble(mi_curb)
		parent.add_child(mi_curb)
		out["curb_mesh"] = mi_curb

	if build_collider:
		var body: StaticBody3D = StaticBody3D.new()
		body.name = ribbon_name + "_Collider"
		body.collision_layer = 1
		body.collision_mask = 0
		var cs_r: CollisionShape3D = CollisionShape3D.new()
		cs_r.shape = road_mesh_res.create_trimesh_shape()
		body.add_child(cs_r)
		if sw_mesh_res != null:
			var cs_s: CollisionShape3D = CollisionShape3D.new()
			cs_s.shape = sw_mesh_res.create_trimesh_shape()
			body.add_child(cs_s)
		parent.add_child(body)
		out["collider"] = body

	out["left_walk_pts"] = left_walk
	out["right_walk_pts"] = right_walk
	return out

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: float, u1: float, v0: float, v1: float) -> void:
	# Clockwise winding viewed from +Y so generated normals face +Y up (Godot front-face)
	st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
	st.set_uv(Vector2(u0, v1)); st.add_vertex(d)
	st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
	st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
	st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
	st.set_uv(Vector2(u1, v0)); st.add_vertex(b)


## Batched Production Chunk Road Network Builder (v0.16.0).
## Replaces flat MultiMesh boxes in real CityChunkBuilder with connected ArrayMesh ribbons
## for straight streets, Bezier curved roads, roundabouts, intersection aprons, curbs,
## sidewalks, and border-clipped non-overlapping physical SidewalkColliders!
static func build_chunk_road_network(
	parent: Node3D,
	chunk_data: Dictionary,
	asphalt_mat: Material,
	sidewalk_mat: Material,
	curb_mat: Material,
	profile: RoadVisibilityProfile) -> int:
	var roads: Array = chunk_data.get("roads", []) as Array
	var curves: Array = chunk_data.get("curved_roads", []) as Array
	var roundabouts: Array = chunk_data.get("roundabouts", []) as Array
	var inters: Array = chunk_data.get("intersections", []) as Array
	if roads.is_empty() and curves.is_empty() and roundabouts.is_empty():
		return 0

	var st_road: SurfaceTool = SurfaceTool.new()
	var st_sw: SurfaceTool = SurfaceTool.new()
	var st_curb: SurfaceTool = SurfaceTool.new()
	var st_apron: SurfaceTool = SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_sw.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_curb.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_apron.begin(Mesh.PRIMITIVE_TRIANGLES)

	var has_road: bool = false
	var has_sw: bool = false
	var has_apron: bool = false

	# Chunk bounds for exact border-clipped sidewalk colliders (no overlapping neighbor shapes!)
	var chunk_min_x: float = float(chunk_data.get("min_x", -2048.0))
	var chunk_max_x: float = float(chunk_data.get("max_x", 2048.0))
	var chunk_min_z: float = float(chunk_data.get("min_z", -2048.0))
	var chunk_max_z: float = float(chunk_data.get("max_z", 2048.0))

	# 1. Straight road ribbons (continuous world-arc UV so lane dashes match seamlessly across 256m borders!)
	for r_var: Variant in roads:
		var r: Array = r_var as Array
		if r.size() < 5:
			continue
		var a: Vector3 = Vector3(float(r[0]), 0.0, float(r[1]))
		var b: Vector3 = Vector3(float(r[2]), 0.0, float(r[3]))
		var rw: float = clampf(float(r[4]), 6.0, 28.0)
		var rtype_str: String = String(r[5]) if r.size() > 5 else "secondary"
		var rtype_id: float = _road_type_to_id(rtype_str)
		var seg_vec: Vector2 = Vector2(b.x - a.x, b.z - a.z)
		var seg_len: float = seg_vec.length()
		if seg_len < 1.5:
			continue
		var dir2: Vector2 = seg_vec / seg_len
		# Extend road deck slightly (0.45m) on each end to eliminate micro-seams at chunk borders
		var ext_a: Vector3 = Vector3(a.x - dir2.x * 0.45, 0.0, a.z - dir2.y * 0.45)
		var ext_b: Vector3 = Vector3(b.x + dir2.x * 0.45, 0.0, b.z + dir2.y * 0.45)
		var world_v_start: float = (ext_a.x * dir2.x + ext_a.z * dir2.y) / 8.0
		var cl: PackedVector3Array = PackedVector3Array([ext_a, ext_b])
		_append_ribbon_to_tools(st_road, st_sw, st_curb, cl, rw, rtype_id, world_v_start, true, true, 1.0)
		has_road = true
		has_sw = true

	# 2. Curved Bezier road ribbons
	for cv_var: Variant in curves:
		var cv: Dictionary = cv_var as Dictionary
		var p0a: Array = cv.get("p0", [0.0, 0.0]) as Array
		var cta: Array = cv.get("ctrl", [0.0, 0.0]) as Array
		var p2a: Array = cv.get("p2", [0.0, 0.0]) as Array
		var rw: float = clampf(float(cv.get("width", 12.0)), 8.0, 24.0)
		var segs: int = clampi(int(cv.get("segments", 14)), 8, 24)
		var rtype_id: float = _road_type_to_id(String(cv.get("road_type", "primary")))
		var cl: PackedVector3Array = sample_quadratic_curve(
			Vector3(float(p0a[0]), 0.0, float(p0a[1])),
			Vector3(float(cta[0]), 0.0, float(cta[1])),
			Vector3(float(p2a[0]), 0.0, float(p2a[1])),
			segs
		)
		_append_ribbon_to_tools(st_road, st_sw, st_curb, cl, rw, rtype_id, 0.0, true, true, 1.0)
		has_road = true
		has_sw = true

	# 3. Urban Roundabout rings + decorative curb island
	for rb_var: Variant in roundabouts:
		var rb: Dictionary = rb_var as Dictionary
		var cx: float = float(rb.get("x", 0.0))
		var cz: float = float(rb.get("z", 0.0))
		var radius: float = clampf(float(rb.get("radius", 18.0)), 10.0, 32.0)
		var rw: float = clampf(float(rb.get("width", 11.0)), 8.0, 16.0)
		var cl: PackedVector3Array = sample_roundabout_ring(Vector3(cx, 0.0, cz), radius, 28)
		_append_ribbon_to_tools(st_road, st_sw, st_curb, cl, rw, 1.0, 0.0, true, true, 0.85)
		has_road = true
		has_sw = true

	# 4. Intersection corner asphalt aprons (cap_keep = 0.0 -> clean unmarked asphalt junction deck)
	for iv: Variant in inters:
		var it: Array = iv as Array
		if it.size() < 3:
			continue
		var ix: float = float(it[0])
		var iz: float = float(it[1])
		var irw: float = clampf(float(it[2]), 10.0, 22.0) + 0.2
		var hr: float = irw * 0.5
		var ay: float = ROAD_SURFACE_Y + 0.004
		var col_ap: Color = Color(clampf(irw / 32.0, 0.0, 1.0), 0.0, 0.0, 1.0)
		_add_colored_quad(
			st_apron,
			Vector3(ix - hr, ay, iz - hr),
			Vector3(ix + hr, ay, iz - hr),
			Vector3(ix + hr, ay, iz + hr),
			Vector3(ix - hr, ay, iz + hr),
			0.0, 1.0, 0.0, 1.0, col_ap
		)
		has_apron = true

	var created_nodes: int = 0
	if has_road:
		st_road.generate_normals()
		var mi_r: MeshInstance3D = MeshInstance3D.new()
		mi_r.name = "Roads"
		mi_r.mesh = st_road.commit()
		mi_r.material_override = asphalt_mat
		mi_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if profile != null:
			profile.apply_road_ensemble(mi_r)
		parent.add_child(mi_r)
		created_nodes += 1

	if has_sw:
		st_sw.generate_normals()
		var mi_s: MeshInstance3D = MeshInstance3D.new()
		mi_s.name = "Sidewalks"
		mi_s.mesh = st_sw.commit()
		mi_s.material_override = sidewalk_mat
		mi_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if profile != null:
			profile.apply_road_ensemble(mi_s)
		parent.add_child(mi_s)
		created_nodes += 1

		st_curb.generate_normals()
		var mi_c: MeshInstance3D = MeshInstance3D.new()
		mi_c.name = "RoadCurbs"
		mi_c.mesh = st_curb.commit()
		mi_c.material_override = curb_mat
		mi_c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if profile != null:
			profile.apply_road_ensemble(mi_c)
		parent.add_child(mi_c)
		created_nodes += 1

	if has_apron:
		st_apron.generate_normals()
		var mi_ap: MeshInstance3D = MeshInstance3D.new()
		mi_ap.name = "IntersectionAprons"
		mi_ap.mesh = st_apron.commit()
		mi_ap.material_override = asphalt_mat
		mi_ap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if profile != null:
			profile.apply_road_ensemble(mi_ap)
		parent.add_child(mi_ap)
		created_nodes += 1

	# 5. Physical border-clipped SidewalkColliders (y=0.11m top deck, zero chunk-border overlap!)
	var sw_body: StaticBody3D = StaticBody3D.new()
	sw_body.name = "SidewalkColliders"
	sw_body.collision_layer = 1
	sw_body.collision_mask = 0
	var max_sw_cols: int = mini(roads.size(), 28)
	var sw_shapes_added: int = 0
	for i: int in range(max_sw_cols):
		var r: Array = roads[i] as Array
		if r.size() < 5:
			continue
		var clipped: Array = _clip_segment_to_rect(
			float(r[0]), float(r[1]), float(r[2]), float(r[3]),
			chunk_min_x + 0.15, chunk_max_x - 0.15, chunk_min_z + 0.15, chunk_max_z - 0.15
		)
		if clipped.is_empty():
			continue
		var x1: float = float(clipped[0])
		var z1: float = float(clipped[1])
		var x2: float = float(clipped[2])
		var z2: float = float(clipped[3])
		var rw: float = float(r[4])
		var dx: float = x2 - x1
		var dz: float = z2 - z1
		var seg_raw: float = Vector2(dx, dz).length()
		if seg_raw < 3.0:
			continue
		var mx: float = 0.5 * (x1 + x2)
		var mz: float = 0.5 * (z1 + z2)
		var ang: float = atan2(dx, dz)
		var nx: float = -dz / seg_raw
		var nz: float = dx / seg_raw
		var off: float = rw * 0.5 + CURB_WIDTH + SIDEWALK_WIDTH * 0.5
		var box_s: BoxShape3D = BoxShape3D.new()
		box_s.size = Vector3(SIDEWALK_WIDTH, SIDEWALK_HEIGHT, maxf(seg_raw - 0.25, 1.0))
		for sgn: float in [-1.0, 1.0]:
			var cs: CollisionShape3D = CollisionShape3D.new()
			cs.shape = box_s
			cs.transform = Transform3D(Basis(Vector3.UP, ang), Vector3(mx + nx * off * sgn, SIDEWALK_HEIGHT * 0.5, mz + nz * off * sgn))
			sw_body.add_child(cs)
			sw_shapes_added += 1
	if sw_shapes_added > 0:
		parent.add_child(sw_body)
		created_nodes += 1
	return created_nodes

static func _road_type_to_id(rtype: String) -> float:
	match rtype:
		"highway":
			return 3.0
		"primary":
			return 2.0
		"secondary":
			return 1.0
		_:
			return 0.0

static func _append_ribbon_to_tools(
	st_road: SurfaceTool,
	st_sw: SurfaceTool,
	st_curb: SurfaceTool,
	centerline: PackedVector3Array,
	road_width: float,
	rtype_id: float,
	v_start: float,
	build_left_sw: bool,
	build_right_sw: bool,
	cap_keep: float) -> void:
	if centerline.size() < 2:
		return
	var half_w: float = road_width * 0.5
	var v_col: Color = Color(clampf(road_width / 32.0, 0.0, 1.0), clampf(rtype_id / 4.0, 0.0, 1.0), cap_keep, 1.0)
	var cum_len: float = 0.0
	var prev_r_l: Vector3
	var prev_r_r: Vector3
	var prev_c_li: Vector3
	var prev_c_lo: Vector3
	var prev_c_ri: Vector3
	var prev_c_ro: Vector3
	var prev_s_lo: Vector3
	var prev_s_ro: Vector3
	var prev_v: float = v_start
	for i: int in range(centerline.size()):
		var p: Vector3 = centerline[i]
		var fwd: Vector3
		if i == 0:
			fwd = centerline[1] - p
		elif i == centerline.size() - 1:
			fwd = p - centerline[i - 1]
		else:
			fwd = centerline[i + 1] - centerline[i - 1]
		fwd.y = 0.0
		if fwd.length_squared() < 1e-6:
			fwd = Vector3.FORWARD
		fwd = fwd.normalized()
		var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
		if i > 0:
			cum_len += Vector2(p.x - centerline[i - 1].x, p.z - centerline[i - 1].z).length()
		var v_coord: float = v_start + cum_len / 8.0
		var ry: float = p.y + ROAD_SURFACE_Y
		var cy: float = p.y + CURB_HEIGHT
		var sy: float = p.y + SIDEWALK_HEIGHT
		var r_l: Vector3 = Vector3(p.x - right.x * half_w, ry, p.z - right.z * half_w)
		var r_r: Vector3 = Vector3(p.x + right.x * half_w, ry, p.z + right.z * half_w)
		var c_li: Vector3 = Vector3(p.x - right.x * half_w, cy, p.z - right.z * half_w)
		var c_lo: Vector3 = Vector3(p.x - right.x * (half_w + CURB_WIDTH), cy, p.z - right.z * (half_w + CURB_WIDTH))
		var c_ri: Vector3 = Vector3(p.x + right.x * half_w, cy, p.z + right.z * half_w)
		var c_ro: Vector3 = Vector3(p.x + right.x * (half_w + CURB_WIDTH), cy, p.z + right.z * (half_w + CURB_WIDTH))
		var s_lo: Vector3 = Vector3(p.x - right.x * (half_w + CURB_WIDTH + SIDEWALK_WIDTH), sy, p.z - right.z * (half_w + CURB_WIDTH + SIDEWALK_WIDTH))
		var s_ro: Vector3 = Vector3(p.x + right.x * (half_w + CURB_WIDTH + SIDEWALK_WIDTH), sy, p.z + right.z * (half_w + CURB_WIDTH + SIDEWALK_WIDTH))
		if i > 0:
			_add_colored_quad(st_road, prev_r_l, prev_r_r, r_r, r_l, 0.0, 1.0, prev_v, v_coord, v_col)
			if build_left_sw:
				_add_quad(st_curb, prev_c_lo, prev_c_li, c_li, c_lo, 0.0, 0.25, prev_v, v_coord)
				_add_quad(st_curb, prev_c_li, prev_r_l, r_l, c_li, 0.0, 0.2, prev_v, v_coord)
				_add_quad(st_sw, prev_s_lo, Vector3(prev_c_lo.x, prev_s_lo.y, prev_c_lo.z), Vector3(c_lo.x, s_lo.y, c_lo.z), s_lo, 0.0, 1.0, prev_v, v_coord)
			if build_right_sw:
				_add_quad(st_curb, prev_c_ri, prev_c_ro, c_ro, c_ri, 0.0, 0.25, prev_v, v_coord)
				_add_quad(st_curb, prev_r_r, prev_c_ri, c_ri, r_r, 0.0, 0.2, prev_v, v_coord)
				_add_quad(st_sw, Vector3(prev_c_ro.x, prev_s_ro.y, prev_c_ro.z), prev_s_ro, s_ro, Vector3(c_ro.x, s_ro.y, c_ro.z), 0.0, 1.0, prev_v, v_coord)
		prev_r_l = r_l; prev_r_r = r_r
		prev_c_li = c_li; prev_c_lo = c_lo; prev_c_ri = c_ri; prev_c_ro = c_ro
		prev_s_lo = s_lo; prev_s_ro = s_ro; prev_v = v_coord

static func _add_colored_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: float, u1: float, v0: float, v1: float, col: Color) -> void:
	st.set_color(col); st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
	st.set_color(col); st.set_uv(Vector2(u0, v1)); st.add_vertex(d)
	st.set_color(col); st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
	st.set_color(col); st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
	st.set_color(col); st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
	st.set_color(col); st.set_uv(Vector2(u1, v0)); st.add_vertex(b)

## Liang-Barsky 2D segment clipping against chunk rect [x_min..x_max, z_min..z_max].
static func _clip_segment_to_rect(x1: float, z1: float, x2: float, z2: float, xmin: float, xmax: float, zmin: float, zmax: float) -> Array:
	var dx: float = x2 - x1
	var dz: float = z2 - z1
	var t0: float = 0.0
	var t1: float = 1.0
	var p_arr: Array[float] = [-dx, dx, -dz, dz]
	var q_arr: Array[float] = [x1 - xmin, xmax - x1, z1 - zmin, zmax - z1]
	for k: int in range(4):
		var p: float = p_arr[k]
		var q: float = q_arr[k]
		if absf(p) < 1e-6:
			if q < 0.0:
				return []
		else:
			var t: float = q / p
			if p < 0.0:
				if t > t1:
					return []
				if t > t0:
					t0 = t
			else:
				if t < t0:
					return []
				if t < t1:
					t1 = t
	return [x1 + t0 * dx, z1 + t0 * dz, x1 + t1 * dx, z1 + t1 * dz]
