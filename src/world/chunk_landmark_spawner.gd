class_name ChunkLandmarkSpawner
extends RefCounted
## Instantiates real 3D architectural GLB landmarks with tight AABB-matched colliders,
## shared night-reactive window/lamp materials (ZERO draw-call overhead!), larger PackedScene
## cache, and Mali-G57 shadow culling.

static var _packed_cache: Dictionary = {}
static var _ramp_mat: StandardMaterial3D = null
static var _night_mats: Dictionary = {}   # instance_id -> [StandardMaterial3D, base_color, is_lamp]
static var _last_night: float = 0.0

static func _ensure_ramp_mat() -> void:
	if _ramp_mat == null:
		_ramp_mat = StandardMaterial3D.new()
		_ramp_mat.albedo_color = Color(0.92, 0.56, 0.14)
		_ramp_mat.roughness = 0.62
		_ramp_mat.metallic = 0.15

## Drives night window & lamp emission across all cached GLB landmark materials in O(unique mats).
static func set_night_factor(night: float) -> void:
	_last_night = clampf(night, 0.0, 1.0)
	for entry_var: Variant in _night_mats.values():
		var entry: Array = entry_var as Array
		var m: StandardMaterial3D = entry[0] as StandardMaterial3D
		if m == null or not is_instance_valid(m):
			continue
		var is_lamp: bool = bool(entry[2])
		m.emission_enabled = _last_night > 0.08 or is_lamp
		if is_lamp:
			m.emission = Color(1.0, 0.85, 0.58)
			m.emission_energy_multiplier = lerpf(0.15, 2.25, _last_night)
		else:
			m.emission = entry[1] as Color
			m.emission_energy_multiplier = lerpf(0.0, 0.20, _last_night)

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
	# Restrict dynamic shadow casting strictly to major landmark silhouettes (cuts mobile draw calls!).
	var cast_sh: bool = col_w >= 12.0 and col_h >= 24.0
	var bounds: AABB = _configure_and_measure(inst, vis_end + 220.0, cast_sh)
	parent.add_child(inst)
	if ground_snap and bounds.size.y > 0.01 and absf(bounds.position.y) > 0.05:
		inst.position.y = py - bounds.position.y * sc

	var created: int = 1
	if col_w > 0.5 and col_h > 0.5 and col_d > 0.5 and collider_body != null:
		# Fit collider tightly to real GLB horizontal AABB when valid (avoids invisible blocking walls!).
		var fw: float = col_w
		var fd: float = col_d
		var fh: float = col_h
		if bounds.size.x > 2.0 and bounds.size.z > 2.0 and bounds.size.y > 2.0:
			fw = clampf(bounds.size.x * sc * 0.90, 3.0, col_w)
			fd = clampf(bounds.size.z * sc * 0.90, 3.0, col_d)
			fh = clampf(bounds.size.y * sc, 3.0, maxf(col_h, 8.0))
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(fw, fh, fd)
		cs.shape = bs
		cs.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(px, py + fh * 0.5, pz))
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
	mi.visibility_range_end = 460.0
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
		if _packed_cache.size() >= 48:
			_packed_cache.erase(_packed_cache.keys()[0])
		_packed_cache[res_path] = packed
	return packed

static func _configure_and_measure(root_node: Node, vis_end: float, cast_shadows: bool) -> AABB:
	var has_bounds: bool = false
	var combined: AABB = AABB()
	var first_shadow_used: bool = false
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.visibility_range_end = vis_end
			mi.visibility_range_end_margin = 40.0
			# Cast shadow from at most the main shell mesh per landmark -> huge Android shadow speedup!
			var do_sh: bool = cast_shadows and not first_shadow_used
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if do_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if do_sh:
				first_shadow_used = true
			if mi.mesh != null:
				var aabb: AABB = mi.mesh.get_aabb()
				var local_bb: AABB = AABB(mi.position + aabb.position, aabb.size)
				combined = local_bb if not has_bounds else combined.merge(local_bb)
				has_bounds = true
				for si: int in range(mi.mesh.get_surface_count()):
					var mat: Material = mi.mesh.surface_get_material(si)
					if mat is StandardMaterial3D:
						_register_night_material(mat as StandardMaterial3D)
		for ch: Node in cur.get_children():
			stack.append(ch)
	return combined

static func _register_night_material(m: StandardMaterial3D) -> void:
	var mid: int = m.get_instance_id()
	if _night_mats.has(mid):
		return
	var nm: String = m.resource_name.to_lower()
	var is_lamp: bool = nm.contains("lamp_glow") or nm.contains("bulb")
	var is_glass: bool = nm.contains("glass") or nm.contains("window")
	if not is_lamp and not is_glass:
		return
	var emit_col: Color = Color(0.92, 0.86, 0.72) if (nm.contains("shop") or nm.contains("front")) else Color(0.56, 0.74, 0.94)
	_night_mats[mid] = [m, emit_col, is_lamp]
	if is_lamp:
		m.emission_enabled = true
		m.emission = Color(1.0, 0.85, 0.58)
		m.emission_energy_multiplier = lerpf(0.15, 2.25, _last_night)
	else:
		m.emission_enabled = _last_night > 0.08
		m.emission = emit_col
		m.emission_energy_multiplier = lerpf(0.0, 0.52, _last_night)
