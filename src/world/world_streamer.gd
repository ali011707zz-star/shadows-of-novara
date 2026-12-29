class_name WorldStreamer
extends Node3D
## Dynamic 2x2 km Open-World Chunk Streaming Manager for Shadows of Novara.
## - Partitions the 2048m x 2048m Berlin-inspired Novara city into 8x8 (256m) chunks.
## - Prioritizes loading chunks ahead of player velocity & heading direction.
## - Uses ResourceLoader.load_threaded_request() for async heavy asset preloading.
## - Strictly budgets Main-Thread node instantiation & freeing (<= 45 nodes/frame).
## - Guarantees player's current chunk is NEVER unloaded and no chunk is loaded twice.
## - Persists parked vehicle state independently of chunk lifecycle (WorldStateRegistry).

const MANIFEST_PATH: String = "res://src/world/data/city_manifest.json"
const CHUNK_DIR: String = "res://src/world/data/chunks"
const MAX_NODES_PER_FRAME: int = 45
const FADE_IN_SPEED: float = 2.4

@export var chunk_size: float = 256.0
@export var load_radius_chunks: int = 2
@export var unload_margin_chunks: int = 0
@export var visibility_range_end: float = 360.0

var grid_dim: int = 8
var half_world: float = 1024.0
var manifest: Dictionary = {}

var _hlod: CityHLOD = null
var sidewalk_graph: SidewalkNavGraph = SidewalkNavGraph.new()
var traffic_router: RoadTrafficRouter = RoadTrafficRouter.new()
var _pending_hlod_mask: Dictionary = {}
var _chunks_root: Node3D = null
var _loaded_chunks: Dictionary = {}       # Vector2i -> CityChunkBuilder
var _building_chunks: Dictionary = {}     # Vector2i -> CityChunkBuilder
var _load_queue: Array[Vector2i] = []
var _unload_queue: Array[Vector2i] = []
var _current_chunk: Vector2i = Vector2i(4, 4)
var _last_viewer_pos: Vector3 = Vector3.ZERO
var _viewer_vel: Vector3 = Vector3.ZERO
var _night_emission: float = 0.12
var _detail_scale: float = 0.85

# Async ResourceLoader.load_threaded_request() tracking for heavy GLB / scene assets
var _threaded_pending: Array[String] = []
var _threaded_loaded: Dictionary = {}     # path -> Resource

# Persistent WorldStateRegistry: survives chunk unload/reload cycles!
# slot_id (String) -> { "pos": Vector3, "rot_y": float, "archetype": String, "health": float, "moved": bool }
var _parked_state_registry: Dictionary = {}
var _chunk_parked_nodes: Dictionary = {}  # Vector2i -> Array[String] (slot_ids currently active)
var _active_slot_vehicles: Dictionary = {} # slot_id -> Node3D

var _total_loads: int = 0
var _total_unloads: int = 0
var _duplicate_load_attempts: int = 0
var _last_frame_nodes_created: int = 0
var _vehicle_spawn_cb: Callable = Callable()

func setup(vehicle_spawn_cb: Callable = Callable()) -> void:
	_vehicle_spawn_cb = vehicle_spawn_cb
	_chunks_root = Node3D.new()
	_chunks_root.name = "StreamedChunks"
	add_child(_chunks_root)

	if FileAccess.file_exists(MANIFEST_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
		if parsed is Dictionary:
			manifest = parsed as Dictionary
			chunk_size = float(manifest.get("chunk_size", 256.0))
			grid_dim = int(manifest.get("grid_dim", 8))
			half_world = float(manifest.get("half_world", 1024.0))

	_hlod = CityHLOD.new()
	_hlod.name = "CityHLOD"
	add_child(_hlod)
	_hlod.build()

	# Pre-warm central hub chunks synchronously so initial frame around Salim's Garage is instant & complete!
	ensure_area_loaded(Vector3.ZERO, true)

	# Kick off non-blocking background threaded loading of core vehicle & citizen GLBs via ResourceLoader!
	request_threaded_asset("res://src/assets/cc_by/vinish_vehicles/police-pursuit-saloon.glb")
	request_threaded_asset("res://src/assets/cc_by/vinish_vehicles/city-taxi.glb")
	request_threaded_asset("res://src/assets/cc_by/vinish_vehicles/luxury-suv.glb")
	request_threaded_asset("res://src/assets/cc_by/vinish_vehicles/ambulance-van.glb")

func request_threaded_asset(res_path: String) -> void:
	if _threaded_loaded.has(res_path) or _threaded_pending.has(res_path):
		return
	if not ResourceLoader.exists(res_path):
		return
	var err: Error = ResourceLoader.load_threaded_request(res_path)
	if err == OK:
		_threaded_pending.append(res_path)

func get_threaded_asset(res_path: String) -> Resource:
	if _threaded_loaded.has(res_path):
		return _threaded_loaded[res_path] as Resource
	if _threaded_pending.has(res_path):
		var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(res_path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res: Resource = ResourceLoader.load_threaded_get(res_path)
			_threaded_loaded[res_path] = res
			_threaded_pending.erase(res_path)
			return res
	return null

func world_to_chunk(world_pos: Vector3) -> Vector2i:
	var cx: int = clampi(int(floor((world_pos.x + half_world) / chunk_size)), 0, grid_dim - 1)
	var cz: int = clampi(int(floor((world_pos.z + half_world) / chunk_size)), 0, grid_dim - 1)
	return Vector2i(cx, cz)

func chunk_center_world(c: Vector2i) -> Vector3:
	return Vector3(
		-half_world + (float(c.x) + 0.5) * chunk_size,
		0.0,
		-half_world + (float(c.y) + 0.5) * chunk_size
	)

func is_chunk_loaded(cx: int, cz: int) -> bool:
	return _loaded_chunks.has(Vector2i(cx, cz))

func get_loaded_chunk_count() -> int:
	return _loaded_chunks.size()

func get_building_chunk_count() -> int:
	return _building_chunks.size()

func get_current_chunk() -> Vector2i:
	return _current_chunk

func get_active_chunk_coords() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k: Variant in _loaded_chunks.keys():
		out.append(k as Vector2i)
	return out

func get_manifest() -> Dictionary:
	return manifest


func get_streaming_stats() -> Dictionary:
	return {
		"loaded_chunks": _loaded_chunks.size(),
		"building_chunks": _building_chunks.size(),
		"queued_loads": _load_queue.size(),
		"queued_unloads": _unload_queue.size(),
		"current_chunk": _current_chunk,
		"total_loads": _total_loads,
		"total_unloads": _total_unloads,
		"duplicate_load_attempts": _duplicate_load_attempts,
		"threaded_loaded": _threaded_loaded.size(),
		"threaded_pending": _threaded_pending.size(),
		"last_frame_nodes": _last_frame_nodes_created,
		"persisted_vehicles": _parked_state_registry.size(),
	}

func apply_quality_preset(radius: int, vis_end: float, detail_scale: float = 0.85, water_quality: float = 1.0) -> void:
	load_radius_chunks = clampi(radius, 1, 3)
	visibility_range_end = clampf(vis_end, 220.0, 560.0)
	_detail_scale = clampf(detail_scale, 0.35, 1.0)
	for b_var: Variant in _loaded_chunks.values():
		var cb: CityChunkBuilder = b_var as CityChunkBuilder
		if cb != null:
			cb.set_visibility_end(visibility_range_end)
	if _hlod != null:
		_hlod.set_visibility_distance(0.0, 2650.0)
		_hlod.set_water_quality(water_quality)

	var pname: String = "high" if _detail_scale >= 0.95 else ("low" if _detail_scale <= 0.55 else "medium")
	for cb_var: Variant in _loaded_chunks.values():
		var cb: CityChunkBuilder = cb_var as CityChunkBuilder
		if cb != null:
			cb.apply_visibility_profile(pname, visibility_range_end)
func set_night_emission(level: float) -> void:
	_night_emission = level
	for b_var: Variant in _loaded_chunks.values():
		var cb: CityChunkBuilder = b_var as CityChunkBuilder
		if cb != null:
			cb.set_night_emission(level)

func set_night_factor(night: float) -> void:
	if _hlod != null:
		_hlod.set_night_factor(night)

func get_hlod() -> CityHLOD:
	return _hlod

func get_district_at(world_pos: Vector3) -> String:
	var x: float = world_pos.x
	var z: float = world_pos.z
	if z > 1100.0:
		return "مدينة الشاطئ والملاهي"
	if x > 1020.0 and z < 360.0:
		return "مطار نوفارا الدولي"
	if x > 1020.0 and z >= 360.0:
		return "ميناء الدريفت ومارينا اليخوت"
	if x < -1020.0 and z < -80.0:
		return "حلبة سباق نوفارا الكبرى"
	if x < -1020.0 and z >= -80.0:
		return "حديقة القفز والستنت"
	if z < -1020.0:
		return "المدينة الصحراوية والأهرامات"
	if z > 520.0:
		return "الجسور الكبرى والكورنيش"
	if x < -420.0 and z < -180.0:
		return "ضواحي نوفارا الهادئة"
	if x > 420.0 and z > -140.0:
		return "المنطقة الصناعية — الميناء"
	if x > 140.0 and z < -280.0:
		return "حديقة نوفارا الكبرى"
	if absf(x) < 320.0 and z < -60.0:
		return "وسط المدينة — أبراج نوفارا"
	if x >= 100.0 and absf(z) <= 320.0:
		return "الحي التجاري والمول الفاخر"
	return "الحي السكني — المرجان"

## Synchronously ensures the destination chunk and its immediate 4-neighbors are 100% loaded
## before Fast Travel teleports the player or vehicle!
func ensure_area_loaded(world_pos: Vector3, center_only: bool = false) -> void:
	var center_c: Vector2i = world_to_chunk(world_pos)
	_current_chunk = center_c
	var immediate: Array[Vector2i] = [center_c]
	if not center_only:
		for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nc: Vector2i = center_c + off
			if nc.x >= 0 and nc.x < grid_dim and nc.y >= 0 and nc.y < grid_dim:
				immediate.append(nc)
	for c: Vector2i in immediate:
		if _loaded_chunks.has(c):
			continue
		var cb: CityChunkBuilder = _building_chunks.get(c, null) as CityChunkBuilder
		if cb == null:
			cb = _start_chunk_builder(c)
		if cb != null:
			while not cb.is_complete:
				cb.step_build(MAX_NODES_PER_FRAME)
			cb.set_fade_alpha(1.0)
			_finalize_chunk(c, cb)
	# Also prune far chunks beyond radius + margin right away so memory stays bounded after Fast Travel!
	_refresh_chunk_queues(world_pos, Vector3.ZERO)
	while not _unload_queue.is_empty():
		var uc: Vector2i = _unload_queue.pop_front()
		if uc != _current_chunk:
			_unload_chunk_now(uc)

## Saves or updates persistent parked vehicle state so unloading/reloading a chunk keeps state!
func record_parked_vehicle_state(slot_id: String, world_pos: Vector3, rot_y: float, archetype: String, health: float) -> void:
	_parked_state_registry[slot_id] = {
		"pos": world_pos,
		"rot_y": rot_y,
		"archetype": archetype,
		"health": health,
		"moved": true,
	}

func get_parked_vehicle_state(slot_id: String) -> Dictionary:
	return _parked_state_registry.get(slot_id, {}) as Dictionary

## Snaps any world XZ coordinate cleanly onto the nearest real 2x2 km city road centerline.
func snap_to_nearest_road(world_pos: Vector3) -> Vector3:
	var roads: Array = manifest.get("map_roads", []) as Array
	var lim: float = half_world - 80.0
	var best_pt: Vector3 = Vector3(clampf(world_pos.x, -lim, lim), 0.05, clampf(world_pos.z, -lim, lim))
	var best_d2: float = 1e18
	for r_var: Variant in roads:
		var r: Array = r_var as Array
		var a: Vector2 = Vector2(float(r[0]), float(r[1]))
		var b: Vector2 = Vector2(float(r[2]), float(r[3]))
		var ab: Vector2 = b - a
		var l2: float = ab.length_squared()
		if l2 < 1.0:
			continue
		var p: Vector2 = Vector2(world_pos.x, world_pos.z)
		var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
		var q: Vector2 = a + ab * t
		var d2: float = p.distance_squared_to(q)
		if d2 < best_d2:
			best_d2 = d2
			best_pt = Vector3(q.x, 0.05, q.y)
	return best_pt

func _process(delta: float) -> void:
	_poll_threaded_loader()

	var viewer: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	if viewer != null and is_instance_valid(viewer):
		var vpos: Vector3 = viewer.global_position
		if delta > 0.001:
			var inst_vel: Vector3 = (vpos - _last_viewer_pos) / delta
			_viewer_vel = _viewer_vel.lerp(inst_vel, minf(delta * 4.0, 1.0))
		_last_viewer_pos = vpos
		_refresh_chunk_queues(vpos, _viewer_vel)

	# Step Main-Thread instantiation & unloading strictly within MAX_NODES_PER_FRAME budget!
	_last_frame_nodes_created = 0
	var remaining_budget: int = MAX_NODES_PER_FRAME

	# 1. Advance currently building chunks
	var finished_keys: Array[Vector2i] = []
	for k_var: Variant in _building_chunks.keys():
		if remaining_budget <= 0:
			break
		var c: Vector2i = k_var as Vector2i
		var cb: CityChunkBuilder = _building_chunks[c] as CityChunkBuilder
		var n_made: int = cb.step_build(remaining_budget)
		_last_frame_nodes_created += n_made
		remaining_budget -= n_made
		if cb.is_complete:
			finished_keys.append(c)
	for fc: Vector2i in finished_keys:
		var cb_done: CityChunkBuilder = _building_chunks[fc] as CityChunkBuilder
		_finalize_chunk(fc, cb_done)

	# 2. Start at most 1 new chunk from the forward-prioritized load queue per frame
	if _last_frame_nodes_created <= 12 and remaining_budget > 18 and _building_chunks.size() < 2 and not _load_queue.is_empty():
		var next_c: Vector2i = _load_queue.pop_front()
		if not _loaded_chunks.has(next_c) and not _building_chunks.has(next_c):
			var nb: CityChunkBuilder = _start_chunk_builder(next_c)
			if nb != null:
				var n_made2: int = nb.step_build(remaining_budget)
				_last_frame_nodes_created += n_made2
				if nb.is_complete:
					_finalize_chunk(next_c, nb)
		else:
			_duplicate_load_attempts += 1

	# 3. Unload up to 2 distant chunks per frame when queue builds up (NEVER unloading _current_chunk!)
	var unloads_this_frame: int = 2 if _unload_queue.size() > 3 else 1
	for _ui: int in range(unloads_this_frame):
		if _unload_queue.is_empty():
			break
		var uc: Vector2i = _unload_queue.pop_front()
		if uc != _current_chunk:
			_unload_chunk_now(uc)

	# 4. Smoothly fade-in newly loaded chunks & mask HLOD ONLY once detailed chunk is solid (>= 0.85)!
	for k_var: Variant in _loaded_chunks.keys():
		var c_key: Vector2i = k_var as Vector2i
		var cb: CityChunkBuilder = _loaded_chunks[c_key] as CityChunkBuilder
		if cb != null and cb.fade_progress < 1.0:
			cb.set_fade_alpha(cb.fade_progress + delta * FADE_IN_SPEED)
		if cb != null and _pending_hlod_mask.has(c_key) and cb.fade_progress >= 0.85:
			_pending_hlod_mask.erase(c_key)
			if _hlod != null:
				_hlod.set_chunk_loaded(c_key.x, c_key.y, true)

func _poll_threaded_loader() -> void:
	if _threaded_pending.is_empty():
		return
	var done: Array[String] = []
	for p: String in _threaded_pending:
		var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_threaded_loaded[p] = ResourceLoader.load_threaded_get(p)
			done.append(p)
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			done.append(p)
	for p: String in done:
		_threaded_pending.erase(p)

func _refresh_chunk_queues(viewer_pos: Vector3, viewer_vel: Vector3) -> void:
	_current_chunk = world_to_chunk(viewer_pos)
	var flat_vel: Vector2 = Vector2(viewer_vel.x, viewer_vel.z)
	var spd: float = flat_vel.length()
	var fwd: Vector2 = flat_vel.normalized() if spd > 1.2 else Vector2.ZERO
	# Predictive lookahead point along velocity direction (up to 1 chunk ahead when driving fast!)
	var focus_pos: Vector3 = viewer_pos + Vector3(fwd.x, 0.0, fwd.y) * clampf(spd * 2.5, 0.0, chunk_size * 0.85)
	var focus_c: Vector2i = world_to_chunk(focus_pos)

	var desired: Dictionary = {}
	var r: int = load_radius_chunks
	for dx: int in range(-r, r + 1):
		for dz: int in range(-r, r + 1):
			# Circular streaming footprint (cuts corner waste -> fewer loaded chunks!)
			if dx * dx + dz * dz > r * r + 1:
				continue
			var cc: Vector2i = Vector2i(clampi(focus_c.x + dx, 0, grid_dim - 1), clampi(focus_c.y + dz, 0, grid_dim - 1))
			desired[cc] = true
	# Always guarantee player's exact current chunk + immediate 4 neighbors are desired!
	desired[_current_chunk] = true
	for n_off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nc: Vector2i = _current_chunk + n_off
		if nc.x >= 0 and nc.x < grid_dim and nc.y >= 0 and nc.y < grid_dim:
			desired[nc] = true

	# Enqueue missing desired chunks sorted by forward-weighted distance
	var missing: Array[Vector2i] = []
	for c_var: Variant in desired.keys():
		var c: Vector2i = c_var as Vector2i
		if not _loaded_chunks.has(c) and not _building_chunks.has(c):
			missing.append(c)

	missing.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _chunk_priority_score(a, viewer_pos, fwd) < _chunk_priority_score(b, viewer_pos, fwd)
	)
	_load_queue = missing

	# Enqueue far chunks beyond load_radius + unload_margin for safe unloading
	var unload_r: int = load_radius_chunks + unload_margin_chunks
	_unload_queue.clear()
	for c_var: Variant in _loaded_chunks.keys():
		var c: Vector2i = c_var as Vector2i
		if c == _current_chunk or desired.has(c):
			continue
		var dx_u: int = c.x - _current_chunk.x
		var dz_u: int = c.y - _current_chunk.y
		if dx_u * dx_u + dz_u * dz_u > unload_r * unload_r + 1:
			_unload_queue.append(c)

func _chunk_priority_score(c: Vector2i, viewer_pos: Vector3, fwd: Vector2) -> float:
	if c == _current_chunk:
		return -10000.0
	var center: Vector3 = chunk_center_world(c)
	var delta_v: Vector2 = Vector2(center.x - viewer_pos.x, center.z - viewer_pos.z)
	var d: float = delta_v.length()
	var dir_bonus: float = 0.0
	if fwd.length_squared() > 0.1 and d > 1.0:
		# Strongly prioritize chunks directly ahead of player movement!
		dir_bonus = -fwd.dot(delta_v / d) * 180.0
	return d + dir_bonus

func _start_chunk_builder(c: Vector2i) -> CityChunkBuilder:
	var path: String = "%s/chunk_%d_%d.json" % [CHUNK_DIR, c.x, c.y]
	if not FileAccess.file_exists(path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return null
	var d: Dictionary = parsed as Dictionary
	for lm_var: Variant in (d.get("landmarks_3d", []) as Array):
		var lm: Array = lm_var as Array
		if not lm.is_empty():
			request_threaded_asset(String(lm[0]))
	var cb: CityChunkBuilder = CityChunkBuilder.new(c, d, visibility_range_end, Callable(self, "get_threaded_asset"), _detail_scale)
	_chunks_root.add_child(cb.root)
	_building_chunks[c] = cb
	return cb

func get_sidewalk_graph() -> SidewalkNavGraph:
	return sidewalk_graph

func _finalize_chunk(c: Vector2i, cb: CityChunkBuilder) -> void:
	_building_chunks.erase(c)
	if _loaded_chunks.has(c):
		_duplicate_load_attempts += 1
		cb.root.queue_free()
		return
	# Deterministic load order: data -> roads/colliders -> sidewalk nav graph -> buildings/details -> mask HLOD
	sidewalk_graph.register_chunk(c, cb.chunk_data)
	traffic_router.register_chunk(c, cb.chunk_data)
	cb.set_night_emission(_night_emission)
	_loaded_chunks[c] = cb
	_total_loads += 1
	if cb.fade_progress >= 0.85:
		if _hlod != null:
			_hlod.set_chunk_loaded(c.x, c.y, true)
	else:
		_pending_hlod_mask[c] = true
	_restore_chunk_parked_vehicles(c, cb.chunk_data)
	EventBus.chunk_loaded.emit(c.x, c.y)

func _unload_chunk_now(c: Vector2i) -> void:
	if c == _current_chunk:
		return
	if not _loaded_chunks.has(c):
		return
	# Safe unload order: restore HLOD FIRST -> save vehicles -> unregister nav -> notify peds -> free chunk
	_pending_hlod_mask.erase(c)
	if _hlod != null:
		_hlod.set_chunk_loaded(c.x, c.y, false)
	_save_and_release_chunk_parked_vehicles(c)
	var cb: CityChunkBuilder = _loaded_chunks[c] as CityChunkBuilder
	_loaded_chunks.erase(c)
	sidewalk_graph.unregister_chunk(c)
	traffic_router.unregister_chunk(c)
	var lp: StreetLightPool = StreetLightPool.get_instance()
	if lp != null:
		lp.unregister_group("chunk_%d_%d" % [c.x, c.y])
	_total_unloads += 1
	EventBus.chunk_unloaded.emit(c.x, c.y)
	if cb != null and cb.root != null and is_instance_valid(cb.root):
		cb.root.queue_free()

func _restore_chunk_parked_vehicles(c: Vector2i, data: Dictionary) -> void:
	if not _vehicle_spawn_cb.is_valid():
		return
	var slots: Array = data.get("parked_slots", []) as Array
	var active_ids: Array[String] = []
	for i: int in range(slots.size()):
		var slot_id: String = "slot_%d_%d_%d" % [c.x, c.y, i]
		if _active_slot_vehicles.has(slot_id):
			continue
		var sp: Array = slots[i] as Array
		var pos: Vector3 = Vector3(float(sp[0]), 0.10, float(sp[1]))
		var rot_y: float = float(sp[2])
		var dist_name: String = String(sp[3])
		var saved: Dictionary = _parked_state_registry.get(slot_id, {}) as Dictionary
		var archetype: String = ""
		var health: float = 1.0
		if not saved.is_empty():
			pos = saved["pos"] as Vector3
			rot_y = float(saved["rot_y"])
			archetype = String(saved["archetype"])
			health = float(saved.get("health", 1.0))
		var v_node: Node3D = _vehicle_spawn_cb.call(slot_id, pos, rot_y, dist_name, archetype, health) as Node3D
		if v_node != null:
			_active_slot_vehicles[slot_id] = v_node
			active_ids.append(slot_id)
	_chunk_parked_nodes[c] = active_ids

func _save_and_release_chunk_parked_vehicles(c: Vector2i) -> void:
	if not _chunk_parked_nodes.has(c):
		return
	var ids: Array = _chunk_parked_nodes[c] as Array
	for id_var: Variant in ids:
		var slot_id: String = String(id_var)
		var v_node: Node3D = _active_slot_vehicles.get(slot_id, null) as Node3D
		if v_node == null or not is_instance_valid(v_node):
			_active_slot_vehicles.erase(slot_id)
			continue
		# Never despawn the car the player is currently driving or seated in!
		if GameManager.active_vehicle == v_node:
			continue
		var arch: String = String(v_node.get("archetype")) if v_node.get("archetype") != null else ""
		var hp: float = 1.0
		if v_node.has_method("get_health_ratio"):
			hp = float(v_node.call("get_health_ratio"))
		_parked_state_registry[slot_id] = {
			"pos": v_node.global_position,
			"rot_y": v_node.rotation.y,
			"archetype": arch,
			"health": hp,
			"moved": true,
		}
		_active_slot_vehicles.erase(slot_id)
		v_node.queue_free()
	_chunk_parked_nodes.erase(c)

func get_loaded_landmark_count() -> int:
	var total: int = 0
	for cb_var: Variant in _loaded_chunks.values():
		var cb: CityChunkBuilder = cb_var as CityChunkBuilder
		if cb != null:
			total += cb.get_landmark_count()
	return total


func get_district_id_at(world_pos: Vector3) -> String:
	var c: Vector2i = world_to_chunk(world_pos)
	if _loaded_chunks.has(c):
		var cb: CityChunkBuilder = _loaded_chunks[c] as CityChunkBuilder
		if cb != null:
			return String(cb.chunk_data.get("district", "downtown"))
	var dists: Array = manifest.get("districts", []) as Array
	var best_id: String = "downtown"
	var best_d2: float = 1e18
	for dv: Variant in dists:
		var d: Dictionary = dv as Dictionary
		var ctr: Array = d.get("center", [0.0, 0.0]) as Array
		var cx: float = float(ctr[0]) if ctr.size() > 0 else 0.0
		var cz: float = float(ctr[1]) if ctr.size() > 1 else 0.0
		var d2: float = (world_pos.x - cx) * (world_pos.x - cx) + (world_pos.z - cz) * (world_pos.z - cz)
		if d2 < best_d2:
			best_d2 = d2
			best_id = String(d.get("id", "downtown"))
	return best_id
