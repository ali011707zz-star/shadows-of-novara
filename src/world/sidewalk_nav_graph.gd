class_name SidewalkNavGraph
extends RefCounted
## Lightweight Chunk-Partitioned Sidewalk Navigation Graph (Shadows of Novara v0.15.0).
## Inspired by Godot Foundation `navigation_mesh_chunks` (MIT) chunk-border stitching:
## - Builds a pedestrian-only graph locked strictly to real flanking sidewalks (offset rw/2 + 1.55m).
## - Quantizes border nodes onto a shared spatial key so adjacent chunks automatically connect
##   across 256m chunk borders via deterministic portal IDs (zero dead-ends, zero drift!).
## - Marks crosswalk edges explicitly at intersections so NPCs ONLY cross roads at Zebra crosswalks.

const SNAP_GRID_M: float = 2.5
const SIDEWALK_CENTER_OFFSET: float = 1.55
const BORDER_PORTAL_BAND: float = 8.0

# node_id (String) -> { "pos": Vector3, "chunks": Array[Vector2i], "kind": String, "neighbors": Array[String] }
var _nodes: Dictionary = {}
# edge_key ("a|b") -> { "crosswalk": bool, "chunks": Array[Vector2i] }
var _edges: Dictionary = {}
# chunk Vector2i -> Array[String] of node_ids contributed by this chunk
var _chunk_nodes: Dictionary = {}
var _chunk_edges: Dictionary = {}

static func make_node_id(wx: float, wz: float) -> String:
	var gx: int = int(round(wx / SNAP_GRID_M))
	var gz: int = int(round(wz / SNAP_GRID_M))
	return "sw_%d_%d" % [gx, gz]

static func _edge_key(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]

## Registers all real sidewalk walkways & intersection crosswalks for one 256m chunk.
func register_chunk(coord: Vector2i, chunk_data: Dictionary) -> void:
	if _chunk_nodes.has(coord):
		return
	var c_nodes: Array[String] = []
	var c_edges: Array[String] = []
	var min_x: float = float(chunk_data.get("min_x", -2048.0 + float(coord.x) * 256.0))
	var min_z: float = float(chunk_data.get("min_z", -2048.0 + float(coord.y) * 256.0))
	var max_x: float = min_x + 256.0
	var max_z: float = min_z + 256.0

	var roads: Array = chunk_data.get("roads", []) as Array
	for r_var: Variant in roads:
		var r: Array = r_var as Array
		if r.size() < 5:
			continue
		var x1: float = float(r[0])
		var z1: float = float(r[1])
		var x2: float = float(r[2])
		var z2: float = float(r[3])
		var rw: float = float(r[4])
		var dx: float = x2 - x1
		var dz: float = z2 - z1
		var seg_l: float = Vector2(dx, dz).length()
		if seg_l < 2.0:
			continue
		var nx: float = -dz / seg_l
		var nz: float = dx / seg_l
		var off: float = rw * 0.5 + SIDEWALK_CENTER_OFFSET
		for side: float in [-1.0, 1.0]:
			var p1: Vector3 = Vector3(x1 + nx * off * side, 0.11, z1 + nz * off * side)
			var p2: Vector3 = Vector3(x2 + nx * off * side, 0.11, z2 + nz * off * side)
			var k1: String = _classify_border(p1, min_x, max_x, min_z, max_z)
			var k2: String = _classify_border(p2, min_x, max_x, min_z, max_z)
			var id1: String = _add_node(p1, coord, k1, c_nodes)
			var id2: String = _add_node(p2, coord, k2, c_nodes)
			if id1 != id2:
				_add_edge(id1, id2, coord, false, c_edges)

	# Register safe Zebra Crosswalk edges at real 4-way intersections ONLY!
	var inters: Array = chunk_data.get("intersections", []) as Array
	for iv: Variant in inters:
		var it: Array = iv as Array
		if it.size() < 3:
			continue
		var ix: float = float(it[0])
		var iz: float = float(it[1])
		var rw: float = clampf(float(it[2]), 10.0, 22.0)
		var off: float = rw * 0.5 + SIDEWALK_CENTER_OFFSET
		var nw: String = _add_node(Vector3(ix - off, 0.11, iz - off), coord, "corner", c_nodes)
		var ne: String = _add_node(Vector3(ix + off, 0.11, iz - off), coord, "corner", c_nodes)
		var se: String = _add_node(Vector3(ix + off, 0.11, iz + off), coord, "corner", c_nodes)
		var sw: String = _add_node(Vector3(ix - off, 0.11, iz + off), coord, "corner", c_nodes)
		_add_edge(nw, ne, coord, true, c_edges)
		_add_edge(ne, se, coord, true, c_edges)
		_add_edge(se, sw, coord, true, c_edges)
		_add_edge(sw, nw, coord, true, c_edges)
		# Stitch intersection corners to nearby sidewalk nodes within 6m
		for cid: String in [nw, ne, se, sw]:
			_stitch_nearby_sidewalks(cid, coord, 6.5, c_edges)

	# Stitch nearby sidewalk endpoints within 4.5m inside this chunk & across borders
	for nid: String in c_nodes:
		var nd: Dictionary = _nodes.get(nid, {}) as Dictionary
		if not nd.is_empty() and (nd["neighbors"] as Array).size() <= 1:
			_stitch_nearby_sidewalks(nid, coord, 5.2, c_edges)

	_chunk_nodes[coord] = c_nodes
	_chunk_edges[coord] = c_edges

## Registers a custom sidewalk polyline (used by Hub Hero Street and Integration Lab).
func register_polyline(coord: Vector2i, pts: PackedVector3Array, closed: bool = false, crosswalk_indices: PackedInt32Array = PackedInt32Array()) -> Array[String]:
	var c_nodes: Array[String] = _chunk_nodes.get(coord, []) as Array[String]
	var c_edges: Array[String] = _chunk_edges.get(coord, []) as Array[String]
	var ids: Array[String] = []
	for p: Vector3 in pts:
		ids.append(_add_node(p, coord, "sidewalk", c_nodes))
	var cnt: int = ids.size()
	for i: int in range(cnt - 1):
		var is_cw: bool = crosswalk_indices.has(i)
		if ids[i] != ids[i + 1]:
			_add_edge(ids[i], ids[i + 1], coord, is_cw, c_edges)
	if closed and cnt >= 3 and ids[cnt - 1] != ids[0]:
		_add_edge(ids[cnt - 1], ids[0], coord, crosswalk_indices.has(cnt - 1), c_edges)
	_chunk_nodes[coord] = c_nodes
	_chunk_edges[coord] = c_edges
	return ids

func unregister_chunk(coord: Vector2i) -> void:
	if not _chunk_nodes.has(coord):
		return
	var c_edges: Array = _chunk_edges.get(coord, []) as Array
	for ek_var: Variant in c_edges:
		var ek: String = String(ek_var)
		if not _edges.has(ek):
			continue
		var ed: Dictionary = _edges[ek] as Dictionary
		var chs: Array = ed["chunks"] as Array
		chs.erase(coord)
		if chs.is_empty():
			var parts: PackedStringArray = ek.split("|")
			if parts.size() == 2:
				if _nodes.has(parts[0]):
					((_nodes[parts[0]] as Dictionary)["neighbors"] as Array).erase(parts[1])
				if _nodes.has(parts[1]):
					((_nodes[parts[1]] as Dictionary)["neighbors"] as Array).erase(parts[0])
			_edges.erase(ek)
	var c_nodes: Array = _chunk_nodes[coord] as Array
	for nid_var: Variant in c_nodes:
		var nid: String = String(nid_var)
		if not _nodes.has(nid):
			continue
		var nd: Dictionary = _nodes[nid] as Dictionary
		var chs: Array = nd["chunks"] as Array
		chs.erase(coord)
		if chs.is_empty():
			_nodes.erase(nid)
	_chunk_nodes.erase(coord)
	_chunk_edges.erase(coord)

func _classify_border(p: Vector3, min_x: float, max_x: float, min_z: float, max_z: float) -> String:
	if absf(p.x - min_x) <= BORDER_PORTAL_BAND or absf(p.x - max_x) <= BORDER_PORTAL_BAND or absf(p.z - min_z) <= BORDER_PORTAL_BAND or absf(p.z - max_z) <= BORDER_PORTAL_BAND:
		return "portal"
	return "sidewalk"

func _add_node(pos: Vector3, coord: Vector2i, kind: String, c_nodes: Array[String]) -> String:
	var nid: String = make_node_id(pos.x, pos.z)
	if not _nodes.has(nid):
		_nodes[nid] = {
			"pos": pos,
			"chunks": [coord],
			"kind": kind,
			"neighbors": [],
		}
	else:
		var nd: Dictionary = _nodes[nid] as Dictionary
		var chs: Array = nd["chunks"] as Array
		if not chs.has(coord):
			chs.append(coord)
		if kind == "portal" or kind == "corner":
			nd["kind"] = kind
	if not c_nodes.has(nid):
		c_nodes.append(nid)
	return nid

func _add_edge(a: String, b: String, coord: Vector2i, is_crosswalk: bool, c_edges: Array[String]) -> void:
	if a == b or not _nodes.has(a) or not _nodes.has(b):
		return
	var ek: String = _edge_key(a, b)
	if not _edges.has(ek):
		_edges[ek] = {"crosswalk": is_crosswalk, "chunks": [coord]}
	else:
		var ed: Dictionary = _edges[ek] as Dictionary
		if is_crosswalk:
			ed["crosswalk"] = true
		var chs: Array = ed["chunks"] as Array
		if not chs.has(coord):
			chs.append(coord)
	var na: Array = (_nodes[a] as Dictionary)["neighbors"] as Array
	var nb: Array = (_nodes[b] as Dictionary)["neighbors"] as Array
	if not na.has(b):
		na.append(b)
	if not nb.has(a):
		nb.append(a)
	if not c_edges.has(ek):
		c_edges.append(ek)

func _stitch_nearby_sidewalks(nid: String, coord: Vector2i, max_dist: float, c_edges: Array[String]) -> void:
	if not _nodes.has(nid):
		return
	var p: Vector3 = (_nodes[nid] as Dictionary)["pos"] as Vector3
	var gx0: int = int(round(p.x / SNAP_GRID_M))
	var gz0: int = int(round(p.z / SNAP_GRID_M))
	var r_cells: int = int(ceil(max_dist / SNAP_GRID_M))
	var max_sq: float = max_dist * max_dist
	for dx: int in range(-r_cells, r_cells + 1):
		for dz: int in range(-r_cells, r_cells + 1):
			if dx == 0 and dz == 0:
				continue
			var cand: String = "sw_%d_%d" % [gx0 + dx, gz0 + dz]
			if not _nodes.has(cand):
				continue
			var cp: Vector3 = (_nodes[cand] as Dictionary)["pos"] as Vector3
			var dsq: float = Vector2(p.x - cp.x, p.z - cp.z).length_squared()
			if dsq <= max_sq:
				_add_edge(nid, cand, coord, false, c_edges)

func has_node(nid: String) -> bool:
	return _nodes.has(nid)

func get_node_pos(nid: String) -> Vector3:
	if not _nodes.has(nid):
		return Vector3.ZERO
	return (_nodes[nid] as Dictionary)["pos"] as Vector3

func is_crosswalk_edge(a: String, b: String) -> bool:
	var ek: String = _edge_key(a, b)
	if not _edges.has(ek):
		return false
	return bool((_edges[ek] as Dictionary).get("crosswalk", false))

func find_nearest_node(world_pos: Vector3, max_radius: float = 28.0) -> String:
	var gx0: int = int(round(world_pos.x / SNAP_GRID_M))
	var gz0: int = int(round(world_pos.z / SNAP_GRID_M))
	var best_id: String = ""
	var best_sq: float = max_radius * max_radius
	var r_cells: int = mini(int(ceil(max_radius / SNAP_GRID_M)), 12)
	for dx: int in range(-r_cells, r_cells + 1):
		for dz: int in range(-r_cells, r_cells + 1):
			var cand: String = "sw_%d_%d" % [gx0 + dx, gz0 + dz]
			if not _nodes.has(cand):
				continue
			var nd: Dictionary = _nodes[cand] as Dictionary
			if (nd["neighbors"] as Array).is_empty():
				continue
			var cp: Vector3 = nd["pos"] as Vector3
			var dsq: float = Vector2(world_pos.x - cp.x, world_pos.z - cp.z).length_squared()
			if dsq < best_sq:
				best_sq = dsq
				best_id = cand
	return best_id

## Chooses the next connected sidewalk node, preferring forward continuation and respecting
## crosswalk-only street crossings!
func pick_next_node(cur_id: String, prev_id: String, allow_crosswalk: bool = true, seed_val: int = 0) -> String:
	if not _nodes.has(cur_id):
		return ""
	var neighs: Array = (_nodes[cur_id] as Dictionary)["neighbors"] as Array
	if neighs.is_empty():
		return ""
	var cur_pos: Vector3 = (_nodes[cur_id] as Dictionary)["pos"] as Vector3
	var fwd: Vector2 = Vector2.ZERO
	if _nodes.has(prev_id):
		var pp: Vector3 = (_nodes[prev_id] as Dictionary)["pos"] as Vector3
		var dv: Vector2 = Vector2(cur_pos.x - pp.x, cur_pos.z - pp.z)
		if dv.length_squared() > 0.01:
			fwd = dv.normalized()
	var cands: Array[String] = []
	for n_var: Variant in neighs:
		var nid: String = String(n_var)
		if nid == prev_id or not _nodes.has(nid):
			continue
		if not allow_crosswalk and is_crosswalk_edge(cur_id, nid):
			continue
		cands.append(nid)
	if cands.is_empty():
		return prev_id if _nodes.has(prev_id) else String(neighs[0])
	# Prefer straight-ahead sidewalk continuation (realistic pedestrian walking flow)
	if fwd.length_squared() > 0.1 and cands.size() > 1:
		var best: String = cands[0]
		var best_score: float = -10.0
		for i: int in range(cands.size()):
			var cid: String = cands[i]
			var cp: Vector3 = (_nodes[cid] as Dictionary)["pos"] as Vector3
			var dir2: Vector2 = Vector2(cp.x - cur_pos.x, cp.z - cur_pos.z).normalized()
			var cw_penalty: float = -0.35 if is_crosswalk_edge(cur_id, cid) else 0.0
			var jitter: float = float((seed_val + i * 7) % 10) * 0.04
			var sc: float = fwd.dot(dir2) + cw_penalty + jitter
			if sc > best_score:
				best_score = sc
				best = cid
		return best
	return cands[absi(seed_val) % cands.size()]

func get_stats() -> Dictionary:
	var portal_count: int = 0
	for nd_var: Variant in _nodes.values():
		var nd: Dictionary = nd_var as Dictionary
		if String(nd.get("kind", "")) == "portal" or (nd["chunks"] as Array).size() > 1:
			portal_count += 1
	var cw_count: int = 0
	for ed_var: Variant in _edges.values():
		if bool((ed_var as Dictionary).get("crosswalk", false)):
			cw_count += 1
	return {
		"chunks": _chunk_nodes.size(),
		"nodes": _nodes.size(),
		"edges": _edges.size(),
		"portals": portal_count,
		"crosswalks": cw_count,
	}


## Returns loaded sidewalk node IDs inside ring [min_dist..max_dist] around `center` for dynamic crowd pooling.
func pick_spawn_nodes_in_ring(center: Vector3, min_dist: float, max_dist: float, max_count: int = 12) -> Array[String]:
	var out: Array[String] = []
	var min_sq: float = min_dist * min_dist
	var max_sq: float = max_dist * max_dist
	for nid_v: Variant in _nodes.keys():
		var nid: String = String(nid_v)
		var nd: Dictionary = _nodes[nid] as Dictionary
		if nd.is_empty() or (nd.get("neighbors", []) as Array).is_empty():
			continue
		var npos: Vector3 = nd["pos"] as Vector3
		var dx: float = npos.x - center.x
		var dz: float = npos.z - center.z
		var d2: float = dx * dx + dz * dz
		if d2 >= min_sq and d2 <= max_sq:
			out.append(nid)
			if out.size() >= max_count * 4:
				break
	return out

func get_node_count() -> int:
	return _nodes.size()
