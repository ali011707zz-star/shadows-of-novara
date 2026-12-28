class_name ChunkLandmarkSpawner
extends RefCounted

## Instantiates real 3D architectural GLB landmarks (cities, bridges, beaches, airport,
## amusement rides, police HQ, hospital, stunt structures) and physics stunt ramps
## inside streamed chunks while respecting Mali-safe frame budgets and visibility culling.

static var _packed_cache: Dictionary = {}
static var _ramp_mat: StandardMaterial3D = null

static func _ensure_ramp_mat() -> void:
	if _ramp_mat == null:
		_ramp_mat = StandardMaterial3D.new()
		_ramp_mat.albedo_color = Color(0.92, 0.56, 0.14)
		_ramp_mat.roughness = 0.62
		_ramp_mat.metallic = 0.15

static func spawn_landmark_item(
	parent: Node3D,
	collider_body: StaticBody3D,
	item: Array,
	vis_end: float,
	asset_getter: Callable = Callable()
) -> int:
	if item.size() < 10:
		return 0
	var res_path: String = String(item[0])
	var px: float = float(item[1])
	var py: float = float(item[2])
	var pz: float = float(item[3])
	var yaw_deg: float = float(item[4])
	var sc: float = float(item[5])
	var ground_snap: bool = int(item[6]) == 1
	var col_w: float = float(item[7])
	var col_h: float = float(item[8])
	var col_d: float = float(item[9])

	var packed: PackedScene = _resolve_packed(res_path, asset_getter)
	if packed == null:
		return 0
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return 0
	inst.position = Vector3(px, py, pz)
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = Vector3.ONE * sc
	var cast_sh: bool = col_w >= 8.0 and col_h >= 6.0
	_configure_meshes(inst, vis_end + 260.0, cast_sh)
	parent.add_child(inst)
	if ground_snap:
		var min_y: float = _compute_local_min_y(inst)
		if min_y < 9999.0 and absf(min_y) > 0.05:
			inst.position.y = py - min_y * sc
	var created: int = 1
	if col_w > 0.5 and col_h > 0.5 and col_d > 0.5 and collider_body != null:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(col_w, col_h, col_d)
		cs.shape = bs
		cs.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(px, py + col_h * 0.5, pz))
		collider_body.add_child(cs)
		created += 1
	return created

static func spawn_stunt_ramp(parent: Node3D, item: Array) -> int:
	if item.size() < 7:
		return 0
	_ensure_ramp_mat()
	var px: float = float(item[0])
	var py: float = float(item[1])
	var pz: float = float(item[2])
	var yaw_deg: float = float(item[3])
	var width: float = float(item[4])
	var height: float = float(item[5])
	var length: float = float(item[6])
	var hw: float = width * 0.5
	var hl: float = length * 0.5
	var pts: PackedVector3Array = PackedVector3Array([
		Vector3(-hw, 0.0, hl), Vector3(hw, 0.0, hl),
		Vector3(-hw, 0.0, -hl), Vector3(hw, 0.0, -hl),
		Vector3(-hw, height, -hl), Vector3(hw, height, -hl),
	])
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "StuntRamp"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(px, py, pz)
	body.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = pts
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_ramp_mat)
	_quad(st, pts[0], pts[4], pts[5], pts[1])
	_quad(st, pts[2], pts[3], pts[5], pts[4])
	st.add_vertex(pts[0]); st.add_vertex(pts[2]); st.add_vertex(pts[4])
	st.add_vertex(pts[1]); st.add_vertex(pts[5]); st.add_vertex(pts[3])
	st.generate_normals()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.visibility_range_end = 520.0
	body.add_child(mi)
	parent.add_child(body)
	return 3

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

static func _resolve_packed(res_path: String, asset_getter: Callable) -> PackedScene:
	if _packed_cache.has(res_path):
		return _packed_cache[res_path] as PackedScene
	var res: Resource = null
	if asset_getter.is_valid():
		res = asset_getter.call(res_path) as Resource
	if res == null and ResourceLoader.exists(res_path):
		res = load(res_path)
	var packed: PackedScene = res as PackedScene
	if packed != null:
		if _packed_cache.size() >= 24:
			var oldest: String = String(_packed_cache.keys()[0])
			_packed_cache.erase(oldest)
		_packed_cache[res_path] = packed
	return packed

static func _configure_meshes(root_node: Node, vis_end: float, cast_shadows: bool = false) -> void:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.visibility_range_end = vis_end
			mi.visibility_range_end_margin = 45.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for ch: Node in cur.get_children():
			stack.append(ch)

static func _compute_local_min_y(root_node: Node3D) -> float:
	var min_y: float = 10000.0
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var aabb: AABB = mi.mesh.get_aabb()
				var y_off: float = mi.position.y + aabb.position.y
				if y_off < min_y:
					min_y = y_off
		for ch: Node in cur.get_children():
			stack.append(ch)
	return min_y
