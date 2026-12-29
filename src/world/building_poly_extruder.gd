class_name BuildingPolyExtruder
extends RefCounted
## Extrudes real concave/irregular OpenCities building footprints into batched SurfaceTool
## meshes + matching convex-decomposed physics shapes (Shadows of Novara v0.17.1).
## Prevents inflated OBB BoxShape3D colliders from blocking alleys & plazas!

static func parse_poly(poly_arr: Array) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var n: int = poly_arr.size()
	var i: int = 0
	while i + 1 < n:
		pts.append(Vector2(float(poly_arr[i]), float(poly_arr[i + 1])))
		i += 2
	if pts.size() >= 3 and pts[0].distance_squared_to(pts[pts.size() - 1]) < 0.04:
		pts.remove_at(pts.size() - 1)
	if pts.size() >= 3 and _signed_area(pts) < 0.0:
		pts.reverse()
	return pts

## Signed area in XZ plane (positive = CCW when viewed from +Y if x=east, y=south).
static func _signed_area(pts: PackedVector2Array) -> float:
	var area: float = 0.0
	var n: int = pts.size()
	for i: int in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		area += a.x * b.y - b.x * a.y
	return 0.5 * area

## Appends walls + triangulated concave roof into `st` (world-space coords).
## Encodes building seed in VERTEX COLOR.r so fade_building.gdshader keeps per-building variation!
static func append_extruded_polygon(
	st: SurfaceTool,
	cx: float,
	cz: float,
	poly_local: PackedVector2Array,
	height: float,
	seed_val: float
) -> bool:
	if poly_local.size() < 3 or height <= 0.5:
		return false
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(poly_local)
	if tris.is_empty():
		return false

	var vcol: Color = Color(seed_val, 0.0, 0.0, 1.0)
	var n: int = poly_local.size()

	# 1. Outer vertical walls (front-facing outward, UV scaled in meters!)
	# With positive signed area in (x, z) screen coords (+x right, +z down), edge a->b has
	# outward normal (dz, -dx) in XZ. Wind triangle (a0, b0, b1, a1) so cross product points out!
	for i: int in range(n):
		var pa: Vector2 = poly_local[i]
		var pb: Vector2 = poly_local[(i + 1) % n]
		var edge: Vector2 = pb - pa
		var edge_len: float = edge.length()
		if edge_len < 0.25:
			continue
		var nrm_xz: Vector2 = Vector2(edge.y, -edge.x) / edge_len
		var norm: Vector3 = Vector3(nrm_xz.x, 0.0, nrm_xz.y)
		var a0: Vector3 = Vector3(cx + pa.x, 0.0, cz + pa.y)
		var b0: Vector3 = Vector3(cx + pb.x, 0.0, cz + pb.y)
		var a1: Vector3 = Vector3(cx + pa.x, height, cz + pa.y)
		var b1: Vector3 = Vector3(cx + pb.x, height, cz + pb.y)
		st.set_color(vcol); st.set_normal(norm); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a0)
		st.set_color(vcol); st.set_normal(norm); st.set_uv(Vector2(edge_len / 6.0, height / 6.0)); st.add_vertex(b1)
		st.set_color(vcol); st.set_normal(norm); st.set_uv(Vector2(edge_len / 6.0, 0.0)); st.add_vertex(b0)
		st.set_color(vcol); st.set_normal(norm); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a0)
		st.set_color(vcol); st.set_normal(norm); st.set_uv(Vector2(0.0, height / 6.0)); st.add_vertex(a1)
		st.set_color(vcol); st.set_normal(norm); st.set_uv(Vector2(edge_len / 6.0, height / 6.0)); st.add_vertex(b1)

	# 2. Concave roof cap at y = height (facing +Y up)
	var up: Vector3 = Vector3.UP
	var ti: int = 0
	while ti + 2 < tris.size():
		var p0: Vector2 = poly_local[tris[ti]]
		var p1: Vector2 = poly_local[tris[ti + 1]]
		var p2: Vector2 = poly_local[tris[ti + 2]]
		# Enforce +Y winding in Godot right-handed coords
		st.set_color(vcol); st.set_normal(up); st.set_uv(p0 / 6.0); st.add_vertex(Vector3(cx + p0.x, height, cz + p0.y))
		st.set_color(vcol); st.set_normal(up); st.set_uv(p1 / 6.0); st.add_vertex(Vector3(cx + p1.x, height, cz + p1.y))
		st.set_color(vcol); st.set_normal(up); st.set_uv(p2 / 6.0); st.add_vertex(Vector3(cx + p2.x, height, cz + p2.y))
		ti += 3
	return true

## Adds exact convex-decomposed collision shapes matching a concave footprint!
## Returns number of CollisionShape3D nodes created.
static func add_polygon_colliders(
	body: StaticBody3D,
	cx: float,
	cz: float,
	poly_local: PackedVector2Array,
	height: float
) -> int:
	if poly_local.size() < 3 or height <= 0.5:
		return 0
	var pieces: Array[PackedVector2Array] = Geometry2D.decompose_polygon_in_convex(poly_local)
	if pieces.is_empty():
		return 0
	# Cap decomposition pieces per building to keep physics shapes lightweight on mobile.
	var max_pieces: int = mini(pieces.size(), 4)
	var created: int = 0
	for pi: int in range(max_pieces):
		var part: PackedVector2Array = pieces[pi]
		if part.size() < 3:
			continue
		var pts3: PackedVector3Array = PackedVector3Array()
		for p: Vector2 in part:
			pts3.append(Vector3(p.x, 0.0, p.y))
			pts3.append(Vector3(p.x, height, p.y))
		var sh: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		sh.points = pts3
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = sh
		cs.position = Vector3(cx, 0.0, cz)
		body.add_child(cs)
		created += 1
	return created

## Appends a thin roof parapet ring around a real polygon footprint (frames non-rectangular roofs!).
static func append_polygon_parapet(
	st: SurfaceTool,
	cx: float,
	cz: float,
	poly_local: PackedVector2Array,
	height: float
) -> void:
	var n: int = poly_local.size()
	if n < 3:
		return
	var ph: float = 0.55
	for i: int in range(n):
		var pa: Vector2 = poly_local[i]
		var pb: Vector2 = poly_local[(i + 1) % n]
		var edge: Vector2 = pb - pa
		var ln: float = edge.length()
		if ln < 0.4:
			continue
		var out_n: Vector2 = Vector2(edge.y, -edge.x) / ln
		var off_out: Vector2 = out_n * 0.25
		var a0: Vector3 = Vector3(cx + pa.x + off_out.x, height, cz + pa.y + off_out.y)
		var b0: Vector3 = Vector3(cx + pb.x + off_out.x, height, cz + pb.y + off_out.y)
		var a1: Vector3 = Vector3(cx + pa.x + off_out.x, height + ph, cz + pa.y + off_out.y)
		var b1: Vector3 = Vector3(cx + pb.x + off_out.x, height + ph, cz + pb.y + off_out.y)
		var nrm: Vector3 = Vector3(out_n.x, 0.0, out_n.y)
		st.set_normal(nrm); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a0)
		st.set_normal(nrm); st.set_uv(Vector2(ln / 4.0, 0.2)); st.add_vertex(b1)
		st.set_normal(nrm); st.set_uv(Vector2(ln / 4.0, 0.0)); st.add_vertex(b0)
		st.set_normal(nrm); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a0)
		st.set_normal(nrm); st.set_uv(Vector2(0.0, 0.2)); st.add_vertex(a1)
		st.set_normal(nrm); st.set_uv(Vector2(ln / 4.0, 0.2)); st.add_vertex(b1)
		# Top ledge cap
		var inner_a: Vector3 = Vector3(cx + pa.x - off_out.x, height + ph, cz + pa.y - off_out.y)
		var inner_b: Vector3 = Vector3(cx + pb.x - off_out.x, height + ph, cz + pb.y - off_out.y)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(ln / 4.0, 0.2)); st.add_vertex(inner_b)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(ln / 4.0, 0.0)); st.add_vertex(b1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, 0.2)); st.add_vertex(inner_a)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(ln / 4.0, 0.2)); st.add_vertex(inner_b)
