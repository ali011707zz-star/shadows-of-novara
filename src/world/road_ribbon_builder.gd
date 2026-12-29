class_name RoadRibbonBuilder
extends RefCounted
## Connected Cross-Section Road, Sidewalk, Curb, Curve & Roundabout Ribbon Builder (v0.17.1).
## Chains matching 2-point road segments into continuous miter-joined polylines, suppresses
## curbs/sidewalks inside intersections & crossing roads, layers asphalt cleanly by road class
## to eliminate Z-fighting, uses clean unmarked circular junction pads, and builds border-clipped
## sidewalk colliders across ALL roads (including curves & roundabouts).

const CURB_WIDTH: float = 0.28
const CURB_HEIGHT: float = 0.13
const SIDEWALK_WIDTH: float = 2.60
const SIDEWALK_HEIGHT: float = 0.11
const ROAD_SURFACE_Y: float = 0.045
const ROAD_PRIMARY_Y: float = 0.048
const APRON_SURFACE_Y: float = 0.050

static var _sw_quad_count: int = 0

static func sample_quadratic_curve(p0: Vector3, ctrl: Vector3, p2: Vector3, segments: int = 16) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	var n: int = maxi(segments, 2)
	for i: int in range(n + 1):
		var t: float = float(i) / float(n)
		var omt: float = 1.0 - t
		pts.append((omt * omt) * p0 + (2.0 * omt * t) * ctrl + (t * t) * p2)
	return pts

static func sample_roundabout_ring(center: Vector3, radius: float, segments: int = 28) -> PackedVector3Array:
	var pts: PackedVector3Array = PackedVector3Array()
	var n: int = maxi(segments, 12)
	for i: int in range(n + 1):
		var ang: float = (float(i % n) / float(n)) * TAU
		pts.append(center + Vector3(cos(ang) * radius, 0.0, sin(ang) * radius))
	return pts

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
		"road_mesh": null, "sidewalk_mesh": null, "curb_mesh": null, "collider": null,
		"left_walk_pts": PackedVector3Array(), "right_walk_pts": PackedVector3Array(),
	}
	if centerline.size() < 2:
		return out
	var st_road: SurfaceTool = SurfaceTool.new()
	var st_sw: SurfaceTool = SurfaceTool.new()
	var st_curb: SurfaceTool = SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_sw.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_curb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var empty_inters: Array = []
	var empty_segs: Array = []
	_append_miter_ribbon(st_road, st_sw, st_curb, centerline, road_width, 2.0, ROAD_SURFACE_Y, 0.0, build_left_sidewalk, build_right_sidewalk, 1.0, empty_inters, empty_segs, -1, out["left_walk_pts"] as PackedVector3Array, out["right_walk_pts"] as PackedVector3Array)

	st_road.generate_normals()
	var road_mesh_res: ArrayMesh = st_road.commit()
	var mi_road: MeshInstance3D = _make_mi(ribbon_name + "_Road", road_mesh_res, asphalt_mat, profile, true)
	parent.add_child(mi_road)
	out["road_mesh"] = mi_road

	var sw_mesh_res: ArrayMesh = null
	if build_left_sidewalk or build_right_sidewalk:
		st_sw.generate_normals()
		sw_mesh_res = st_sw.commit()
		var mi_sw: MeshInstance3D = _make_mi(ribbon_name + "_Sidewalk", sw_mesh_res, sidewalk_mat, profile, true)
		parent.add_child(mi_sw)
		out["sidewalk_mesh"] = mi_sw
		st_curb.generate_normals()
		var mi_curb: MeshInstance3D = _make_mi(ribbon_name + "_Curb", st_curb.commit(), curb_mat, profile, true)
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
	return out

static func _make_mi(nm: String, mesh: Mesh, mat: Material, profile: RoadVisibilityProfile, is_ensemble: bool) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if profile != null and is_ensemble:
		profile.apply_road_ensemble(mi)
	return mi

static func build_chunk_road_network(
	parent: Node3D,
	chunk_data: Dictionary,
	asphalt_mat: Material,
	sidewalk_mat: Material,
	curb_mat: Material,
	profile: RoadVisibilityProfile,
	plain_asphalt_mat: Material = null) -> int:
	var roads: Array = chunk_data.get("roads", []) as Array
	var curves: Array = chunk_data.get("curved_roads", []) as Array
	var roundabouts: Array = chunk_data.get("roundabouts", []) as Array
	var inters: Array = chunk_data.get("intersections", []) as Array
	if roads.is_empty() and curves.is_empty() and roundabouts.is_empty():
		return 0

	var apron_mat: Material = plain_asphalt_mat if plain_asphalt_mat != null else asphalt_mat
	var st_road: SurfaceTool = SurfaceTool.new()
	var st_sw: SurfaceTool = SurfaceTool.new()
	var st_curb: SurfaceTool = SurfaceTool.new()
	var st_apron: SurfaceTool = SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_sw.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_curb.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_apron.begin(Mesh.PRIMITIVE_TRIANGLES)

	var chunk_min_x: float = float(chunk_data.get("min_x", -2048.0))
	var chunk_max_x: float = float(chunk_data.get("max_x", 2048.0))
	var chunk_min_z: float = float(chunk_data.get("min_z", -2048.0))
	var chunk_max_z: float = float(chunk_data.get("max_z", 2048.0))

	# 1. Chain matching connected road segments into smooth miter-joined polylines!
	_sw_quad_count = 0
	var chains: Array = _chain_segments(roads)
	var has_road: bool = false
	var has_sw: bool = false
	var has_apron: bool = false
	var dummy_l: PackedVector3Array = PackedVector3Array()
	var dummy_r: PackedVector3Array = PackedVector3Array()

	for ch_idx: int in range(chains.size()):
		var ch: Dictionary = chains[ch_idx] as Dictionary
		var pts: PackedVector3Array = ch["pts"] as PackedVector3Array
		var rw: float = float(ch["width"])
		var rtype_id: float = float(ch["rtype_id"])
		var base_y: float = ROAD_PRIMARY_Y if rtype_id >= 1.5 else (ROAD_SURFACE_Y + (float(ch_idx % 3) * 0.0005))
		var v_start: float = _world_v_start(pts)
		_append_miter_ribbon(st_road, st_sw, st_curb, pts, rw, rtype_id, base_y, v_start, true, true, 1.0, inters, roads, -1, dummy_l, dummy_r)
		has_road = true
		has_sw = true

	# 2. Curved Bezier road ribbons (slightly above local roads to prevent z-fighting)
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
		_append_miter_ribbon(st_road, st_sw, st_curb, cl, rw, rtype_id, ROAD_PRIMARY_Y + 0.001, 0.0, true, true, 1.0, inters, [], -1, dummy_l, dummy_r)
		has_road = true
		has_sw = true

	# 3. Roundabout rings
	for rb_var: Variant in roundabouts:
		var rb: Dictionary = rb_var as Dictionary
		var radius: float = clampf(float(rb.get("radius", 18.0)), 10.0, 32.0)
		var rw: float = clampf(float(rb.get("width", 11.0)), 8.0, 16.0)
		var cl: PackedVector3Array = sample_roundabout_ring(Vector3(float(rb.get("x", 0.0)), 0.0, float(rb.get("z", 0.0))), radius, 28)
		_append_miter_ribbon(st_road, st_sw, st_curb, cl, rw, 1.0, ROAD_PRIMARY_Y + 0.001, 0.0, true, true, 0.85, inters, [], -1, dummy_l, dummy_r)
		has_road = true
		has_sw = true

	# 4. Rounded 12-gon unmarked Intersection Aprons (uses gutter=0 plain asphalt -> ZERO dark boxes!)
	for iv: Variant in inters:
		var it: Array = iv as Array
		if it.size() < 3:
			continue
		var ix: float = float(it[0])
		var iz: float = float(it[1])
		var rad: float = clampf(float(it[2]), 10.0, 22.0) * 0.56 + 1.2
		_append_disc(st_apron, Vector3(ix, APRON_SURFACE_Y, iz), rad, 12, Color(clampf(float(it[2]) / 32.0, 0.0, 1.0), 0.0, 0.0, 1.0))
		has_apron = true

	var created_nodes: int = 0
	if has_road:
		st_road.generate_normals()
		var mr: ArrayMesh = st_road.commit()
		if mr != null and mr.get_surface_count() > 0:
			parent.add_child(_make_mi("Roads", mr, asphalt_mat, profile, true))
			created_nodes += 1
	if has_sw and _sw_quad_count > 0:
		st_sw.generate_normals()
		var ms: ArrayMesh = st_sw.commit()
		if ms != null and ms.get_surface_count() > 0:
			parent.add_child(_make_mi("Sidewalks", ms, sidewalk_mat, profile, true))
			created_nodes += 1
		st_curb.generate_normals()
		var mc: ArrayMesh = st_curb.commit()
		if mc != null and mc.get_surface_count() > 0:
			parent.add_child(_make_mi("RoadCurbs", mc, curb_mat, profile, true))
			created_nodes += 1
	if has_apron:
		st_apron.generate_normals()
		var ma: ArrayMesh = st_apron.commit()
		if ma != null and ma.get_surface_count() > 0:
			parent.add_child(_make_mi("IntersectionAprons", ma, apron_mat, profile, true))
			created_nodes += 1

	# 5. Physical border-clipped SidewalkColliders across ALL chunk roads (skips intersections!)
	created_nodes += _build_sidewalk_colliders(parent, roads, curves, inters, chunk_min_x, chunk_max_x, chunk_min_z, chunk_max_z)
	return created_nodes

static func _build_sidewalk_colliders(
	parent: Node3D,
	roads: Array,
	curves: Array,
	inters: Array,
	xmin: float, xmax: float, zmin: float, zmax: float
) -> int:
	var sw_body: StaticBody3D = StaticBody3D.new()
	sw_body.name = "SidewalkColliders"
	sw_body.collision_layer = 1
	sw_body.collision_mask = 0
	var count: int = 0
	for r_var: Variant in roads:
		var r: Array = r_var as Array
		if r.size() < 5:
			continue
		var clipped: Array = _clip_segment_to_rect(float(r[0]), float(r[1]), float(r[2]), float(r[3]), xmin + 0.12, xmax - 0.12, zmin + 0.12, zmax - 0.12)
		if clipped.is_empty():
			continue
		var x1: float = float(clipped[0]); var z1: float = float(clipped[1])
		var x2: float = float(clipped[2]); var z2: float = float(clipped[3])
		var rw: float = float(r[4])
		var dx: float = x2 - x1; var dz: float = z2 - z1
		var seg_len: float = Vector2(dx, dz).length()
		if seg_len < 4.5:
			continue
		# Trim central (0,0) hub intersection corner cleanly so turning cars never clip curb colliders!
		if Vector2(x1, z1).length() < 14.5 and Vector2(x2, z2).length() > 18.0:
			var f1: float = clampf(14.5 / seg_len, 0.0, 0.6)
			x1 += dx * f1; z1 += dz * f1
			dx = x2 - x1; dz = z2 - z1; seg_len = Vector2(dx, dz).length()
		elif Vector2(x2, z2).length() < 14.5 and Vector2(x1, z1).length() > 18.0:
			var f2: float = clampf(14.5 / seg_len, 0.0, 0.6)
			x2 -= dx * f2; z2 -= dz * f2
			dx = x2 - x1; dz = z2 - z1; seg_len = Vector2(dx, dz).length()
		if seg_len < 4.5:
			continue
		var mx: float = 0.5 * (x1 + x2); var mz: float = 0.5 * (z1 + z2)
		if _point_in_any_inter(mx, mz, inters, 1.5) or Vector2(mx, mz + 24.5).length() < 21.0:
			continue
		var ang: float = atan2(dx, dz)
		var nx: float = -dz / seg_len; var nz: float = dx / seg_len
		var off: float = rw * 0.5 + CURB_WIDTH + SIDEWALK_WIDTH * 0.5
		var box_s: BoxShape3D = BoxShape3D.new()
		box_s.size = Vector3(SIDEWALK_WIDTH, SIDEWALK_HEIGHT, maxf(seg_len - 1.2, 1.5))
		for sgn: float in [-1.0, 1.0]:
			var sx: float = mx + nx * off * sgn
			var sz: float = mz + nz * off * sgn
			if _point_in_any_inter(sx, sz, inters, 0.8) or Vector2(sx, sz + 24.5).length() < 21.0 or _hits_other_road(sx, sz, roads, r):
				continue
			var cs: CollisionShape3D = CollisionShape3D.new()
			cs.shape = box_s
			cs.transform = Transform3D(Basis(Vector3.UP, ang), Vector3(sx, SIDEWALK_HEIGHT * 0.5, sz))
			sw_body.add_child(cs)
			count += 1
	# Also provide curved road sidewalk colliders (4 simplified chords per curve)
	for cv_var: Variant in curves:
		var cv: Dictionary = cv_var as Dictionary
		var p0a: Array = cv.get("p0", [0.0, 0.0]) as Array
		var cta: Array = cv.get("ctrl", [0.0, 0.0]) as Array
		var p2a: Array = cv.get("p2", [0.0, 0.0]) as Array
		var rw: float = clampf(float(cv.get("width", 12.0)), 8.0, 24.0)
		var cl: PackedVector3Array = sample_quadratic_curve(Vector3(float(p0a[0]), 0.0, float(p0a[1])), Vector3(float(cta[0]), 0.0, float(cta[1])), Vector3(float(p2a[0]), 0.0, float(p2a[1])), 6)
		var off_c: float = rw * 0.5 + CURB_WIDTH + SIDEWALK_WIDTH * 0.5
		for i: int in range(cl.size() - 1):
			var d: Vector3 = cl[i + 1] - cl[i]
			var seg_l: float = Vector2(d.x, d.z).length()
			if seg_l < 2.0:
				continue
			var box_c: BoxShape3D = BoxShape3D.new()
			box_c.size = Vector3(SIDEWALK_WIDTH, SIDEWALK_HEIGHT, seg_l)
			var mid: Vector3 = (cl[i] + cl[i + 1]) * 0.5
			var nx_c: float = -d.z / seg_l; var nz_c: float = d.x / seg_l
			var ang_c: float = atan2(d.x, d.z)
			for sgn: float in [-1.0, 1.0]:
				var cs: CollisionShape3D = CollisionShape3D.new()
				cs.shape = box_c
				cs.transform = Transform3D(Basis(Vector3.UP, ang_c), Vector3(mid.x + nx_c * off_c * sgn, SIDEWALK_HEIGHT * 0.5, mid.z + nz_c * off_c * sgn))
				sw_body.add_child(cs)
				count += 1
	if count > 0:
		parent.add_child(sw_body)
		return 1
	sw_body.free()
	return 0

static func _chain_segments(roads: Array) -> Array:
	var n: int = roads.size()
	var used: PackedByteArray = PackedByteArray()
	used.resize(n)
	var chains: Array = []
	for i: int in range(n):
		if used[i] != 0:
			continue
		var r: Array = roads[i] as Array
		if r.size() < 5:
			used[i] = 1
			continue
		var rw: float = clampf(float(r[4]), 6.0, 28.0)
		var rtype_id: float = _road_type_to_id(String(r[5]) if r.size() > 5 else "secondary")
		var p_a: Vector3 = Vector3(float(r[0]), 0.0, float(r[1]))
		var p_b: Vector3 = Vector3(float(r[2]), 0.0, float(r[3]))
		if p_a.distance_squared_to(p_b) < 2.25:
			used[i] = 1
			continue
		used[i] = 1
		var pts: Array[Vector3] = [p_a, p_b]
		# Extend forward and backward greedily along matching width/class & smooth turn (< 65 deg)
		for dir_pass: int in [0, 1]:
			var growing: bool = true
			while growing and pts.size() < 28:
				growing = false
				var tip: Vector3 = pts[pts.size() - 1]
				var prev: Vector3 = pts[pts.size() - 2]
				var fwd: Vector2 = Vector2(tip.x - prev.x, tip.z - prev.z).normalized()
				var best_j: int = -1
				var best_flip: bool = false
				var best_dot: float = 0.42
				for j: int in range(n):
					if used[j] != 0:
						continue
					var r2: Array = roads[j] as Array
					if r2.size() < 5:
						continue
					if absf(clampf(float(r2[4]), 6.0, 28.0) - rw) > 1.5:
						continue
					var a2: Vector3 = Vector3(float(r2[0]), 0.0, float(r2[1]))
					var b2: Vector3 = Vector3(float(r2[2]), 0.0, float(r2[3]))
					if a2.distance_squared_to(tip) < 0.72:
						var f2: Vector2 = Vector2(b2.x - a2.x, b2.z - a2.z).normalized()
						var dt: float = fwd.dot(f2)
						if dt > best_dot:
							best_dot = dt; best_j = j; best_flip = false
					elif b2.distance_squared_to(tip) < 0.72:
						var f2b: Vector2 = Vector2(a2.x - b2.x, a2.z - b2.z).normalized()
						var dtb: float = fwd.dot(f2b)
						if dtb > best_dot:
							best_dot = dtb; best_j = j; best_flip = true
				if best_j >= 0:
					used[best_j] = 1
					var rn: Array = roads[best_j] as Array
					var nxt_pt: Vector3 = Vector3(float(rn[0]), 0.0, float(rn[1])) if best_flip else Vector3(float(rn[2]), 0.0, float(rn[3]))
					pts.append(nxt_pt)
					growing = true
			if dir_pass == 0:
				pts.reverse()
		chains.append({"pts": PackedVector3Array(pts), "width": rw, "rtype_id": rtype_id})
	return chains

static func _append_miter_ribbon(
	st_road: SurfaceTool,
	st_sw: SurfaceTool,
	st_curb: SurfaceTool,
	centerline: PackedVector3Array,
	road_width: float,
	rtype_id: float,
	road_y: float,
	v_start: float,
	build_left_sw: bool,
	build_right_sw: bool,
	cap_keep: float,
	inters: Array,
	all_roads: Array,
	_skip_idx: int,
	left_walk_out: PackedVector3Array,
	right_walk_out: PackedVector3Array
) -> void:
	var count: int = centerline.size()
	if count < 2:
		return
	var half_w: float = road_width * 0.5
	var v_col: Color = Color(clampf(road_width / 32.0, 0.0, 1.0), clampf(rtype_id / 4.0, 0.0, 1.0), cap_keep, 1.0)
	var cum_len: float = 0.0
	var is_closed: bool = count >= 4 and centerline[0].distance_squared_to(centerline[count - 1]) < 0.25

	var r_l_arr: Array[Vector3] = []
	var r_r_arr: Array[Vector3] = []
	var c_lo_arr: Array[Vector3] = []
	var c_li_arr: Array[Vector3] = []
	var c_ri_arr: Array[Vector3] = []
	var c_ro_arr: Array[Vector3] = []
	var s_lo_arr: Array[Vector3] = []
	var s_ro_arr: Array[Vector3] = []
	var vs: PackedFloat32Array = PackedFloat32Array()

	for i: int in range(count):
		var p: Vector3 = centerline[i]
		if i > 0:
			cum_len += Vector2(p.x - centerline[i - 1].x, p.z - centerline[i - 1].z).length()
		vs.append(v_start + cum_len / 8.0)

		var d_prev: Vector2 = Vector2.ZERO
		var d_next: Vector2 = Vector2.ZERO
		if i > 0:
			d_prev = Vector2(p.x - centerline[i - 1].x, p.z - centerline[i - 1].z).normalized()
		elif is_closed:
			d_prev = Vector2(p.x - centerline[count - 2].x, p.z - centerline[count - 2].z).normalized()
		if i < count - 1:
			d_next = Vector2(centerline[i + 1].x - p.x, centerline[i + 1].z - p.z).normalized()
		elif is_closed:
			d_next = Vector2(centerline[1].x - p.x, centerline[1].z - p.z).normalized()
		if d_prev.length_squared() < 0.1: d_prev = d_next
		if d_next.length_squared() < 0.1: d_next = d_prev
		if d_next.length_squared() < 0.1: d_prev = Vector2(0.0, 1.0); d_next = d_prev

		# True miter join vector clamped at 1.9x to prevent spikes at sharp bends
		var n1: Vector2 = Vector2(-d_prev.y, d_prev.x)
		var n2: Vector2 = Vector2(-d_next.y, d_next.x)
		var miter: Vector2 = n1 + n2
		var mlen: float = miter.length()
		var scale_m: float = 1.0
		if mlen > 0.01:
			miter = miter / mlen
			var denom: float = maxf(miter.dot(n1), 0.52)
			scale_m = minf(1.0 / denom, 1.90)
		else:
			miter = n1

		var ry: float = p.y + road_y
		var cy: float = p.y + CURB_HEIGHT
		var sy: float = p.y + SIDEWALK_HEIGHT
		var rx: float = miter.x * scale_m
		var rz: float = miter.y * scale_m
		var sw_outer: float = half_w + CURB_WIDTH + SIDEWALK_WIDTH
		var cw_outer: float = half_w + CURB_WIDTH

		r_l_arr.append(Vector3(p.x - rx * half_w, ry, p.z - rz * half_w))
		r_r_arr.append(Vector3(p.x + rx * half_w, ry, p.z + rz * half_w))
		c_li_arr.append(Vector3(p.x - rx * half_w, cy, p.z - rz * half_w))
		c_lo_arr.append(Vector3(p.x - rx * cw_outer, cy, p.z - rz * cw_outer))
		c_ri_arr.append(Vector3(p.x + rx * half_w, cy, p.z + rz * half_w))
		c_ro_arr.append(Vector3(p.x + rx * cw_outer, cy, p.z + rz * cw_outer))
		s_lo_arr.append(Vector3(p.x - rx * sw_outer, sy, p.z - rz * sw_outer))
		s_ro_arr.append(Vector3(p.x + rx * sw_outer, sy, p.z + rz * sw_outer))
		if build_left_sw:
			left_walk_out.append(Vector3(p.x - rx * (half_w + CURB_WIDTH + SIDEWALK_WIDTH * 0.5), sy, p.z - rz * (half_w + CURB_WIDTH + SIDEWALK_WIDTH * 0.5)))
		if build_right_sw:
			right_walk_out.append(Vector3(p.x + rx * (half_w + CURB_WIDTH + SIDEWALK_WIDTH * 0.5), sy, p.z + rz * (half_w + CURB_WIDTH + SIDEWALK_WIDTH * 0.5)))

	for i: int in range(1, count):
		_add_colored_quad(st_road, r_l_arr[i - 1], r_r_arr[i - 1], r_r_arr[i], r_l_arr[i], 0.0, 1.0, vs[i - 1], vs[i], v_col)
		# Subdivide long spans (>14m) into ~12m pieces so curb/sidewalk openings cut cleanly at intersections!
		var span_len: float = Vector2(centerline[i].x - centerline[i - 1].x, centerline[i].z - centerline[i - 1].z).length()
		var sub_n: int = clampi(int(ceil(span_len / 12.0)), 1, 24)
		for si: int in range(sub_n):
			var t0: float = float(si) / float(sub_n)
			var t1: float = float(si + 1) / float(sub_n)
			var v0: float = lerpf(vs[i - 1], vs[i], t0)
			var v1: float = lerpf(vs[i - 1], vs[i], t1)
			var l0_s: Vector3 = s_lo_arr[i - 1].lerp(s_lo_arr[i], t0)
			var l1_s: Vector3 = s_lo_arr[i - 1].lerp(s_lo_arr[i], t1)
			var l0_co: Vector3 = c_lo_arr[i - 1].lerp(c_lo_arr[i], t0)
			var l1_co: Vector3 = c_lo_arr[i - 1].lerp(c_lo_arr[i], t1)
			var l0_ci: Vector3 = c_li_arr[i - 1].lerp(c_li_arr[i], t0)
			var l1_ci: Vector3 = c_li_arr[i - 1].lerp(c_li_arr[i], t1)
			var l0_r: Vector3 = r_l_arr[i - 1].lerp(r_l_arr[i], t0)
			var l1_r: Vector3 = r_l_arr[i - 1].lerp(r_l_arr[i], t1)
			var l_mid: Vector3 = (l0_s + l1_s) * 0.5
			if build_left_sw and not _point_in_any_inter(l_mid.x, l_mid.z, inters, 1.0) and not _hits_crossing_road(l_mid.x, l_mid.z, all_roads, centerline[i - 1], centerline[i]):
				_add_quad(st_curb, l0_co, l0_ci, l1_ci, l1_co, 0.0, 0.25, v0, v1)
				_add_quad(st_curb, l0_ci, l0_r, l1_r, l1_ci, 0.0, 0.2, v0, v1)
				_add_quad(st_sw, l0_s, Vector3(l0_co.x, l0_s.y, l0_co.z), Vector3(l1_co.x, l1_s.y, l1_co.z), l1_s, 0.0, 1.0, v0, v1)
				_sw_quad_count += 1

			var r0_s: Vector3 = s_ro_arr[i - 1].lerp(s_ro_arr[i], t0)
			var r1_s: Vector3 = s_ro_arr[i - 1].lerp(s_ro_arr[i], t1)
			var r0_co: Vector3 = c_ro_arr[i - 1].lerp(c_ro_arr[i], t0)
			var r1_co: Vector3 = c_ro_arr[i - 1].lerp(c_ro_arr[i], t1)
			var r0_ci: Vector3 = c_ri_arr[i - 1].lerp(c_ri_arr[i], t0)
			var r1_ci: Vector3 = c_ri_arr[i - 1].lerp(c_ri_arr[i], t1)
			var r0_r: Vector3 = r_r_arr[i - 1].lerp(r_r_arr[i], t0)
			var r1_r: Vector3 = r_r_arr[i - 1].lerp(r_r_arr[i], t1)
			var r_mid: Vector3 = (r0_s + r1_s) * 0.5
			if build_right_sw and not _point_in_any_inter(r_mid.x, r_mid.z, inters, 1.0) and not _hits_crossing_road(r_mid.x, r_mid.z, all_roads, centerline[i - 1], centerline[i]):
				_add_quad(st_curb, r0_ci, r0_co, r1_co, r1_ci, 0.0, 0.25, v0, v1)
				_add_quad(st_curb, r0_r, r0_ci, r1_ci, r1_r, 0.0, 0.2, v0, v1)
				_add_quad(st_sw, Vector3(r0_co.x, r0_s.y, r0_co.z), r0_s, r1_s, Vector3(r1_co.x, r1_s.y, r1_co.z), 0.0, 1.0, v0, v1)
				_sw_quad_count += 1

static func _append_disc(st: SurfaceTool, center: Vector3, radius: float, segs: int, col: Color) -> void:
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var p0: Vector3 = center + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1: Vector3 = center + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		st.set_color(col); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(center)
		st.set_color(col); st.set_uv(Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5)); st.add_vertex(p0)
		st.set_color(col); st.set_uv(Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5)); st.add_vertex(p1)

static func _point_in_any_inter(px: float, pz: float, inters: Array, pad: float) -> bool:
	# Central 4-chunk corner intersection (0,0) sits on chunk borders outside interior inters[] lists!
	var hr0: float = 10.5 + pad
	if px * px + pz * pz < hr0 * hr0:
		return true
	for iv: Variant in inters:
		var it: Array = iv as Array
		if it.size() < 3:
			continue
		var r: float = clampf(float(it[2]), 10.0, 22.0) * 0.55 + pad
		var dx: float = px - float(it[0])
		var dz: float = pz - float(it[1])
		if dx * dx + dz * dz < r * r:
			return true
	return false

static func _hits_crossing_road(px: float, pz: float, roads: Array, own_a: Vector3, own_b: Vector3) -> bool:
	if roads.is_empty():
		return false
	for r_var: Variant in roads:
		var r: Array = r_var as Array
		if r.size() < 5:
			continue
		var x0: float = float(r[0]); var z0: float = float(r[1])
		var x1: float = float(r[2]); var z1: float = float(r[3])
		var rw: float = float(r[4])
		# Skip only the exact parent segment owning (own_a -> own_b)
		if (Vector2(x0 - own_a.x, z0 - own_a.z).length_squared() < 1.0 and Vector2(x1 - own_b.x, z1 - own_b.z).length_squared() < 1.0):
			continue
		if (Vector2(x1 - own_a.x, z1 - own_a.z).length_squared() < 1.0 and Vector2(x0 - own_b.x, z0 - own_b.z).length_squared() < 1.0):
			continue
		var d2: Vector2 = Vector2(x1 - x0, z1 - z0)
		var l2: float = d2.length_squared()
		if l2 < 1.0:
			continue
		var t: float = clampf(((px - x0) * d2.x + (pz - z0) * d2.y) / l2, 0.0, 1.0)
		var qx: float = x0 + t * d2.x; var qz: float = z0 + t * d2.y
		var hr: float = rw * 0.5 + 0.55
		if (px - qx) * (px - qx) + (pz - qz) * (pz - qz) < hr * hr:
			return true
	return false

static func _hits_other_road(px: float, pz: float, roads: Array, own_r: Array) -> bool:
	for r_var: Variant in roads:
		var r: Array = r_var as Array
		if r == own_r or r.size() < 5:
			continue
		var x0: float = float(r[0]); var z0: float = float(r[1])
		var x1: float = float(r[2]); var z1: float = float(r[3])
		var d2: Vector2 = Vector2(x1 - x0, z1 - z0)
		var l2: float = d2.length_squared()
		if l2 < 1.0:
			continue
		var t: float = clampf(((px - x0) * d2.x + (pz - z0) * d2.y) / l2, 0.0, 1.0)
		var qx: float = x0 + t * d2.x; var qz: float = z0 + t * d2.y
		var hr: float = float(r[4]) * 0.5 + 0.8
		if (px - qx) * (px - qx) + (pz - qz) * (pz - qz) < hr * hr:
			return true
	return false

static func _world_v_start(pts: PackedVector3Array) -> float:
	if pts.size() < 2:
		return 0.0
	var dir2: Vector2 = Vector2(pts[1].x - pts[0].x, pts[1].z - pts[0].z).normalized()
	return (pts[0].x * dir2.x + pts[0].z * dir2.y) / 8.0

static func _road_type_to_id(rtype: String) -> float:
	match rtype:
		"highway": return 3.0
		"primary": return 2.0
		"secondary": return 1.0
		_: return 0.0

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: float, u1: float, v0: float, v1: float) -> void:
	st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
	st.set_uv(Vector2(u0, v1)); st.add_vertex(d)
	st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
	st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
	st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
	st.set_uv(Vector2(u1, v0)); st.add_vertex(b)

static func _add_colored_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: float, u1: float, v0: float, v1: float, col: Color) -> void:
	st.set_color(col); st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
	st.set_color(col); st.set_uv(Vector2(u0, v1)); st.add_vertex(d)
	st.set_color(col); st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
	st.set_color(col); st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
	st.set_color(col); st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
	st.set_color(col); st.set_uv(Vector2(u1, v0)); st.add_vertex(b)

static func _clip_segment_to_rect(x1: float, z1: float, x2: float, z2: float, xmin: float, xmax: float, zmin: float, zmax: float) -> Array:
	var dx: float = x2 - x1; var dz: float = z2 - z1
	var t0: float = 0.0; var t1: float = 1.0
	var p_arr: Array[float] = [-dx, dx, -dz, dz]
	var q_arr: Array[float] = [x1 - xmin, xmax - x1, z1 - zmin, zmax - z1]
	for k: int in range(4):
		var p: float = p_arr[k]; var q: float = q_arr[k]
		if absf(p) < 1e-6:
			if q < 0.0: return []
		else:
			var t: float = q / p
			if p < 0.0:
				if t > t1: return []
				if t > t0: t0 = t
			else:
				if t < t0: return []
				if t < t1: t1 = t
	return [x1 + t0 * dx, z1 + t0 * dz, x1 + t1 * dx, z1 + t1 * dz]
