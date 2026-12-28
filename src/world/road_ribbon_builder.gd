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
