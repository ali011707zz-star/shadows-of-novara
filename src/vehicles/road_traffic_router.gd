class_name RoadTrafficRouter
extends RefCounted
## Road-Network Traffic Router, Speed Limits & Intersection Signal Controller (v0.16.0).
## Keeps civilian traffic & police patrols bound to real streamed roads with right-hand
## lane offsets, road-class speed limits, synchronized N-S/E-W traffic signals, and
## road-aligned pursuit routing (so police follow streets instead of cutting through buildings).

const SPEED_LIMITS_KMH: Dictionary = {
	"local": 36.0,
	"secondary": 50.0,
	"primary": 66.0,
	"highway": 92.0,
}

const SIGNAL_CYCLE_SEC: float = 16.0
const SIGNAL_GREEN_SEC: float = 7.2

var _chunk_roads: Dictionary = {}
var _chunk_inters: Dictionary = {}
var _all_roads: Array[Dictionary] = []
var _all_inters: Array[Vector3] = []

static func get_speed_limit_kmh(road_type: String) -> float:
	return float(SPEED_LIMITS_KMH.get(road_type, 50.0))

func register_chunk(coord: Vector2i, chunk_data: Dictionary) -> void:
	if _chunk_roads.has(coord):
		return
	var rlist: Array[Dictionary] = []
	for rv: Variant in (chunk_data.get("roads", []) as Array):
		var r: Array = rv as Array
		if r.size() < 5:
			continue
		var a: Vector3 = Vector3(float(r[0]), 0.08, float(r[1]))
		var b: Vector3 = Vector3(float(r[2]), 0.08, float(r[3]))
		var d2: Vector2 = Vector2(b.x - a.x, b.z - a.z)
		var l: float = d2.length()
		if l < 8.0:
			continue
		rlist.append({
			"a": a, "b": b, "rw": float(r[4]),
			"rtype": String(r[5]) if r.size() > 5 else "secondary",
			"dir": d2 / l, "len": l,
		})
	_chunk_roads[coord] = rlist

	var ilist: Array[Vector3] = []
	for iv: Variant in (chunk_data.get("intersections", []) as Array):
		var it: Array = iv as Array
		if it.size() >= 3:
			ilist.append(Vector3(float(it[0]), float(it[2]), float(it[1])))
	_chunk_inters[coord] = ilist
	_rebuild_flat_cache()

func unregister_chunk(coord: Vector2i) -> void:
	if not _chunk_roads.has(coord):
		return
	_chunk_roads.erase(coord)
	_chunk_inters.erase(coord)
	_rebuild_flat_cache()

func _rebuild_flat_cache() -> void:
	_all_roads.clear()
	for arr_v: Variant in _chunk_roads.values():
		for item: Dictionary in (arr_v as Array):
			_all_roads.append(item)
	_all_inters.clear()
	for iarr_v: Variant in _chunk_inters.values():
		for iv: Vector3 in (iarr_v as Array):
			_all_inters.append(iv)

func get_road_count() -> int:
	return _all_roads.size()

## Deterministic N-S / E-W traffic light phase (true = green for direction `fwd_xz`).
static func is_signal_green(time_sec: float, inter_pos: Vector2, fwd_xz: Vector2) -> bool:
	var phase_offset: float = fmod(absf(inter_pos.x * 0.017 + inter_pos.y * 0.023), SIGNAL_CYCLE_SEC)
	var t: float = fmod(time_sec + phase_offset, SIGNAL_CYCLE_SEC)
	var ns_green: bool = t < SIGNAL_GREEN_SEC
	var ew_green: bool = (t >= SIGNAL_CYCLE_SEC * 0.5) and (t < SIGNAL_CYCLE_SEC * 0.5 + SIGNAL_GREEN_SEC)
	if absf(fwd_xz.y) >= absf(fwd_xz.x):
		return ns_green
	return ew_green

func should_stop_for_signal(pos: Vector3, fwd: Vector3, time_sec: float) -> bool:
	var fwd2: Vector2 = Vector2(fwd.x, fwd.z)
	if fwd2.length_squared() < 0.01:
		return false
	fwd2 = fwd2.normalized()
	for iv: Vector3 in _all_inters:
		var ix: float = iv.x
		var irw: float = iv.y
		var iz: float = iv.z
		var rel: Vector2 = Vector2(ix - pos.x, iz - pos.z)
		var dist: float = rel.length()
		var stop_outer: float = irw * 0.5 + 11.5
		var stop_inner: float = irw * 0.5 + 3.2
		if dist < stop_outer and dist > stop_inner:
			var align: float = rel.normalized().dot(fwd2)
			if align > 0.78:
				if not is_signal_green(time_sec, Vector2(ix, iz), fwd2):
					return true
	return false

func get_local_speed_limit(pos: Vector3, fallback_kmh: float = 50.0) -> float:
	var best_d2: float = 36.0 * 36.0
	var best_lim: float = fallback_kmh
	for r: Dictionary in _all_roads:
		var a: Vector3 = r["a"] as Vector3
		var b: Vector3 = r["b"] as Vector3
		var mx: float = 0.5 * (a.x + b.x)
		var mz: float = 0.5 * (a.z + b.z)
		var d2: float = (pos.x - mx) * (pos.x - mx) + (pos.z - mz) * (pos.z - mz)
		if d2 < best_d2:
			best_d2 = d2
			best_lim = get_speed_limit_kmh(String(r["rtype"]))
	return best_lim

func pick_pursuit_waypoint(police_pos: Vector3, target_pos: Vector3) -> Vector3:
	var direct_dist: float = Vector2(target_pos.x - police_pos.x, target_pos.z - police_pos.z).length()
	if direct_dist < 42.0 or _all_roads.is_empty():
		return target_pos
	var best_pt: Vector3 = target_pos
	var best_score: float = 1e12
	for r: Dictionary in _all_roads:
		var a: Vector3 = r["a"] as Vector3
		var b: Vector3 = r["b"] as Vector3
		var rw: float = float(r["rw"])
		var d_dir: Vector2 = r["dir"] as Vector2
		var right_lane: Vector3 = Vector3(-d_dir.y, 0.0, d_dir.x) * (rw * 0.24)
		for cand_raw: Vector3 in [a, b]:
			var cand: Vector3 = cand_raw + right_lane
			var d_from_p: float = Vector2(cand.x - police_pos.x, cand.z - police_pos.z).length()
			if d_from_p < 14.0 or d_from_p > 125.0:
				continue
			var d_to_t: float = Vector2(cand.x - target_pos.x, cand.z - target_pos.z).length()
			if d_to_t >= direct_dist - 4.0:
				continue
			var sc: float = d_to_t + d_from_p * 0.42
			if sc < best_score:
				best_score = sc
				best_pt = cand
	return best_pt

func pick_road_spawn_point(viewer_pos: Vector3, min_dist: float, max_dist: float, seed_val: int) -> Dictionary:
	var cands: Array[Dictionary] = []
	for r: Dictionary in _all_roads:
		var a: Vector3 = r["a"] as Vector3
		var b: Vector3 = r["b"] as Vector3
		var rw: float = float(r["rw"])
		if rw < 9.0:
			continue
		var mid: Vector3 = (a + b) * 0.5
		var d: float = Vector2(mid.x - viewer_pos.x, mid.z - viewer_pos.z).length()
		if d >= min_dist and d <= max_dist:
			var d2: Vector2 = r["dir"] as Vector2
			var lane_off: Vector3 = Vector3(-d2.y, 0.0, d2.x) * (rw * 0.25)
			cands.append({
				"pos": Vector3(mid.x + lane_off.x, 0.08, mid.z + lane_off.z),
				"yaw_deg": rad_to_deg(atan2(-d2.x, -d2.y)),
				"road_type": String(r["rtype"]),
			})
	if cands.is_empty():
		var ang: float = float((seed_val * 67) % 360) * 0.0174533
		var dist: float = clampf((min_dist + max_dist) * 0.5, 115.0, 165.0)
		return {
			"pos": Vector3(viewer_pos.x + cos(ang) * dist, 0.08, viewer_pos.z + sin(ang) * dist),
			"yaw_deg": rad_to_deg(ang + PI),
			"road_type": "primary",
		}
	return cands[absi(seed_val) % cands.size()]
