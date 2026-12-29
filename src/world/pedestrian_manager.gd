class_name PedestrianManager
extends Node3D
## Spawns and manages 18 diverse animated citizens across Novara's 2x2 km districts,
## combining Microsoft Rocketbox (MIT) and all 8 rigged Vinish.dev characters (CC BY 4.0):
## business men/women, casual citizens, construction workers, doctors, runners, and security officers.

var _pedestrians: Array[PedestrianNPC] = []
var _quality_limit: int = 36
var rvo_solver: CrowdRVOSolver = CrowdRVOSolver.new()
var _world_streamer: WorldStreamer = null
var _last_rvo_stats: Dictionary = {}
var _pool_timer: float = 0.0
var _pool_relocations: int = 0
var _pool_seed: int = 11

const DISTRICT_DENSITY: Dictionary = {
	"downtown": 1.00,
	"commercial": 1.00,
	"residential": 0.90,
	"marina": 0.88,
	"beach_riviera": 0.86,
	"parkland": 0.85,
	"suburbs": 0.72,
	"desert_city": 0.65,
	"airport": 0.62,
	"drift_harbor": 0.55,
	"race_circuit": 0.55,
	"stunt_park": 0.52,
}

const OUTFIT_TINTS: Array[Color] = [
	Color(0.75, 0.85, 1.0),
	Color(0.95, 0.72, 0.65),
	Color(0.76, 0.92, 0.76),
	Color(0.86, 0.84, 0.74),
	Color(0.66, 0.68, 0.78),
	Color(0.96, 0.86, 0.68),
]

func setup() -> void:
	_pedestrians.clear()
	rvo_solver.clear()

	# Clean sidewalk patrol loops across Salim's Hub, Downtown, Commercial, Parkland, Marina, Residential, Industrial & Suburbs!
	var loop_hub_se: PackedVector3Array = PackedVector3Array([
		Vector3(10.0, 0.12, 10.0), Vector3(32.0, 0.12, 10.0),
		Vector3(32.0, 0.12, 34.0), Vector3(10.0, 0.12, 34.0),
	])
	var loop_hub_sw: PackedVector3Array = PackedVector3Array([
		Vector3(-10.0, 0.12, 20.0), Vector3(-10.0, 0.12, 42.0),
		Vector3(-34.0, 0.12, 42.0), Vector3(-34.0, 0.12, 20.0),
	])
	var loop_hub_nw: PackedVector3Array = PackedVector3Array([
		Vector3(-10.0, 0.12, -10.0), Vector3(-32.0, 0.12, -10.0),
		Vector3(-32.0, 0.12, -32.0), Vector3(-10.0, 0.12, -32.0),
	])
	var loop_hub_ne: PackedVector3Array = PackedVector3Array([
		Vector3(10.0, 0.12, -10.0), Vector3(34.0, 0.12, -10.0),
		Vector3(34.0, 0.12, -30.0), Vector3(10.0, 0.12, -30.0),
	])
	var loop_downtown: PackedVector3Array = PackedVector3Array([
		Vector3(-11.0, 0.12, -120.0), Vector3(-11.0, 0.12, -260.0),
		Vector3(11.0, 0.12, -260.0),  Vector3(11.0, 0.12, -120.0),
	])
	var loop_commercial: PackedVector3Array = PackedVector3Array([
		Vector3(110.0, 0.12, -11.0), Vector3(260.0, 0.12, -11.0),
		Vector3(260.0, 0.12, 11.0),  Vector3(110.0, 0.12, 11.0),
	])
	var loop_park: PackedVector3Array = PackedVector3Array([
		Vector3(180.0, 0.12, -410.0), Vector3(270.0, 0.12, -410.0),
		Vector3(270.0, 0.12, -480.0), Vector3(180.0, 0.12, -480.0),
	])
	var loop_marina: PackedVector3Array = PackedVector3Array([
		Vector3(-11.0, 0.12, 480.0), Vector3(-11.0, 0.12, 660.0),
		Vector3(11.0, 0.12, 660.0),  Vector3(11.0, 0.12, 480.0),
	])
	var loop_residential: PackedVector3Array = PackedVector3Array([
		Vector3(-348.0, 0.12, 60.0),  Vector3(-348.0, 0.12, 220.0),
		Vector3(-372.0, 0.12, 220.0), Vector3(-372.0, 0.12, 60.0),
	])
	var loop_industrial: PackedVector3Array = PackedVector3Array([
		Vector3(372.0, 0.12, 120.0), Vector3(372.0, 0.12, 280.0),
		Vector3(348.0, 0.12, 280.0), Vector3(348.0, 0.12, 120.0),
	])
	var loop_beach_walk: PackedVector3Array = PackedVector3Array([
		Vector3(-240.0, 0.12, 1265.0), Vector3(240.0, 0.12, 1265.0),
		Vector3(240.0, 0.12, 1295.0),  Vector3(-240.0, 0.12, 1295.0),
	])
	var loop_beach_pier: PackedVector3Array = PackedVector3Array([
		Vector3(-85.0, 0.12, 1310.0), Vector3(85.0, 0.12, 1310.0),
		Vector3(85.0, 0.12, 1340.0),  Vector3(-85.0, 0.12, 1340.0),
	])
	var loop_mall: PackedVector3Array = PackedVector3Array([
		Vector3(355.0, 0.12, -110.0), Vector3(465.0, 0.12, -110.0),
		Vector3(465.0, 0.12, -75.0),  Vector3(355.0, 0.12, -75.0),
	])
	var loop_police_hosp: PackedVector3Array = PackedVector3Array([
		Vector3(175.0, 0.12, -160.0), Vector3(255.0, 0.12, -160.0),
		Vector3(255.0, 0.12, -145.0), Vector3(175.0, 0.12, -145.0),
	])
	var loop_airport: PackedVector3Array = PackedVector3Array([
		Vector3(1225.0, 0.12, -310.0), Vector3(1225.0, 0.12, -130.0),
		Vector3(1250.0, 0.12, -130.0), Vector3(1250.0, 0.12, -310.0),
	])
	var loop_desert: PackedVector3Array = PackedVector3Array([
		Vector3(-120.0, 0.12, -1370.0), Vector3(120.0, 0.12, -1370.0),
		Vector3(120.0, 0.12, -1410.0),  Vector3(-120.0, 0.12, -1410.0),
	])
	var loop_suburbs_w: PackedVector3Array = PackedVector3Array([
		Vector3(-1140.0, 0.12, -120.0), Vector3(-1140.0, 0.12, 120.0),
		Vector3(-1020.0, 0.12, 120.0),  Vector3(-1020.0, 0.12, -120.0),
	])

	# Format: [route, wp, tint, character_type, height_scale, walk_speed, is_jogger]
	var specs: Array = [
		[loop_hub_se,      0, OUTFIT_TINTS[0], "business_woman",      0.97, 1.44, false],
		[loop_hub_se,      2, OUTFIT_TINTS[1], "casual_man",          1.02, 1.38, false],
		[loop_hub_sw,      0, OUTFIT_TINTS[2], "casual_woman",        0.96, 1.46, false],
		[loop_hub_sw,      2, OUTFIT_TINTS[3], "runner_woman",        0.98, 2.65, true],
		[loop_hub_nw,      0, OUTFIT_TINTS[4], "business_man",        1.04, 1.50, false],
		[loop_hub_nw,      2, OUTFIT_TINTS[5], "doctor",              1.00, 1.42, false],
		[loop_hub_ne,      0, OUTFIT_TINTS[0], "construction_worker", 1.05, 1.34, false],
		[loop_hub_ne,      2, OUTFIT_TINTS[1], "security_officer",    1.03, 1.48, false],
		[loop_hub_se,      1, OUTFIT_TINTS[2], "rocketbox",           1.00, 1.42, false],
		[loop_downtown,    0, OUTFIT_TINTS[3], "business_man",        1.02, 1.56, false],
		[loop_downtown,    2, OUTFIT_TINTS[4], "business_woman",      0.95, 1.52, false],
		[loop_commercial,  0, OUTFIT_TINTS[5], "casual_woman",        0.99, 1.40, false],
		[loop_commercial,  2, OUTFIT_TINTS[0], "doctor",              1.01, 1.44, false],
		[loop_park,        0, OUTFIT_TINTS[1], "runner_woman",        0.97, 2.75, true],
		[loop_park,        2, OUTFIT_TINTS[2], "casual_man",          1.00, 1.32, false],
		[loop_marina,      0, OUTFIT_TINTS[3], "runner_woman",        0.96, 2.60, true],
		[loop_residential, 0, OUTFIT_TINTS[4], "rocketbox",           0.98, 1.38, false],
		[loop_industrial,  0, OUTFIT_TINTS[5], "construction_worker", 1.06, 1.30, false],
		# v0.13.0 Mega-World Citizens (Beach, Amusement Pier, Luxury Mall, Police HQ, Airport, Desert Medina & West Suburbs!)
		[loop_beach_walk,  0, OUTFIT_TINTS[0], "runner_woman",        0.96, 2.65, true],
		[loop_beach_walk,  1, OUTFIT_TINTS[1], "casual_man",          1.01, 1.38, false],
		[loop_beach_walk,  2, OUTFIT_TINTS[2], "casual_woman",        0.97, 1.44, false],
		[loop_beach_walk,  3, OUTFIT_TINTS[5], "rocketbox",           1.00, 1.40, false],
		[loop_beach_pier,  0, OUTFIT_TINTS[3], "casual_woman",        0.95, 1.42, false],
		[loop_beach_pier,  2, OUTFIT_TINTS[4], "runner_woman",        0.98, 2.55, true],
		[loop_mall,        0, OUTFIT_TINTS[0], "business_woman",      0.98, 1.50, false],
		[loop_mall,        1, OUTFIT_TINTS[2], "casual_man",          1.02, 1.40, false],
		[loop_mall,        2, OUTFIT_TINTS[3], "business_man",        1.04, 1.48, false],
		[loop_police_hosp, 0, OUTFIT_TINTS[4], "security_officer",    1.04, 1.52, false],
		[loop_police_hosp, 2, OUTFIT_TINTS[1], "security_officer",    1.03, 1.48, false],
		[loop_airport,     0, OUTFIT_TINTS[0], "business_man",        1.03, 1.54, false],
		[loop_airport,     1, OUTFIT_TINTS[5], "business_woman",      0.97, 1.48, false],
		[loop_airport,     2, OUTFIT_TINTS[3], "security_officer",    1.04, 1.45, false],
		[loop_desert,      0, OUTFIT_TINTS[5], "casual_man",          1.01, 1.36, false],
		[loop_desert,      2, OUTFIT_TINTS[1], "casual_woman",        0.97, 1.38, false],
		[loop_suburbs_w,   0, OUTFIT_TINTS[2], "runner_woman",        0.97, 2.60, true],
		[loop_suburbs_w,   2, OUTFIT_TINTS[0], "doctor",              1.01, 1.42, false],
	]

	var personalities: Array[String] = ["normal", "cautious", "rushed"]
	for idx: int in range(specs.size()):
		var sp: Array = specs[idx] as Array
		var rt: PackedVector3Array = sp[0] as PackedVector3Array
		var wp: int = int(sp[1])
		var pers: String = personalities[idx % personalities.size()]
		var npc: PedestrianNPC = PedestrianNPC.new()
		npc.name = "Citizen_%d_%s" % [idx, String(sp[3])]
		npc.configure(rt, wp, sp[2] as Color, String(sp[3]), float(sp[4]), float(sp[5]), bool(sp[6]), pers)
		npc.position = rt[wp % rt.size()]
		add_child(npc)
		var max_spd: float = 2.75 if bool(sp[6]) else float(sp[5])
		var aid: int = rvo_solver.register_agent(npc.position, 0.42, max_spd, pers)
		npc.set_rvo_agent_id(aid)
		_pedestrians.append(npc)

func set_quality_limit(max_visible: int) -> void:
	_quality_limit = clampi(max_visible, 6, _pedestrians.size())
	for i: int in range(_pedestrians.size()):
		var p: PedestrianNPC = _pedestrians[i]
		if is_instance_valid(p):
			var active: bool = i < _quality_limit
			p.visible = active
			p.set_physics_process(active)

func get_pedestrians() -> Array[PedestrianNPC]:
	return _pedestrians

func get_active_count() -> int:
	var c: int = 0
	for p: PedestrianNPC in _pedestrians:
		if is_instance_valid(p) and p.visible:
			c += 1
	return c

func get_distinct_character_types() -> PackedStringArray:
	var seen: Dictionary = {}
	for p: PedestrianNPC in _pedestrians:
		if is_instance_valid(p):
			seen[p.get_character_type()] = true
	var out: PackedStringArray = PackedStringArray()
	for k: Variant in seen.keys():
		out.append(String(k))
	return out

func get_pedestrian_positions() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for p: PedestrianNPC in _pedestrians:
		if is_instance_valid(p) and p.visible:
			out.append(p.global_position)
	return out

func bind_world_streamer(ws: WorldStreamer) -> void:
	_world_streamer = ws
	if _world_streamer == null:
		return
	var graph: SidewalkNavGraph = _world_streamer.get_sidewalk_graph()
	for p: PedestrianNPC in _pedestrians:
		if is_instance_valid(p):
			p.bind_nav_graph(graph)
	if not EventBus.chunk_loaded.is_connected(_on_chunk_changed):
		EventBus.chunk_loaded.connect(_on_chunk_changed)
	if not EventBus.chunk_unloaded.is_connected(_on_chunk_changed):
		EventBus.chunk_unloaded.connect(_on_chunk_changed)

func _on_chunk_changed(_cx: int, _cz: int) -> void:
	if _world_streamer == null:
		return
	var graph: SidewalkNavGraph = _world_streamer.get_sidewalk_graph()
	for p: PedestrianNPC in _pedestrians:
		if is_instance_valid(p):
			p.on_chunk_handoff(graph)

func _physics_process(delta: float) -> void:
	if _pedestrians.is_empty():
		return
	var viewer: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	var focus_pos: Vector3 = viewer.global_position if (viewer != null and is_instance_valid(viewer)) else Vector3.ZERO
	var obstacles: Array[Dictionary] = []
	if GameManager.active_player != null and is_instance_valid(GameManager.active_player) and not GameManager.is_driving():
		obstacles.append({"pos": GameManager.active_player.global_position, "radius": 0.55, "is_vehicle": false})
	if GameManager.active_vehicle != null and is_instance_valid(GameManager.active_vehicle):
		obstacles.append({"pos": GameManager.active_vehicle.global_position, "radius": 2.1, "is_vehicle": true})
	for p: PedestrianNPC in _pedestrians:
		if not is_instance_valid(p):
			continue
		var aid: int = p.get_rvo_agent_id()
		if aid < 0:
			continue
		var is_act: bool = p.visible and p.is_active_near_viewer()
		rvo_solver.set_agent_state(aid, p.global_position, p.velocity, p.get_desired_velocity(), is_act)
	_last_rvo_stats = rvo_solver.step(focus_pos, obstacles)
	_pool_timer += delta
	if _pool_timer >= 1.2:
		_pool_timer = 0.0
		_rebalance_pooled_crowd(focus_pos)
	for p: PedestrianNPC in _pedestrians:
		if not is_instance_valid(p) or not p.visible:
			continue
		var aid: int = p.get_rvo_agent_id()
		if aid >= 0:
			p.set_rvo_safe_velocity(rvo_solver.get_safe_velocity(aid))

func _rebalance_pooled_crowd(focus_pos: Vector3) -> void:
	if _world_streamer == null:
		return
	var graph: SidewalkNavGraph = _world_streamer.get_sidewalk_graph()
	if graph == null or graph.get_node_count() < 4:
		return
	var dist_id: String = _world_streamer.get_district_id_at(focus_pos)
	var density_mult: float = float(DISTRICT_DENSITY.get(dist_id, 0.78))
	var desired_near: int = clampi(int(round(float(_quality_limit) * density_mult)), 8, _quality_limit)
	var near_count: int = 0
	var far_pool: Array[PedestrianNPC] = []
	for p: PedestrianNPC in _pedestrians:
		if not is_instance_valid(p) or not p.visible:
			continue
		var d2: float = Vector2(p.global_position.x - focus_pos.x, p.global_position.z - focus_pos.z).length_squared()
		if d2 <= 118.0 * 118.0:
			near_count += 1
		elif d2 >= 145.0 * 145.0:
			far_pool.append(p)
	var deficit: int = mini(desired_near - near_count, mini(far_pool.size(), 4))
	if deficit <= 0:
		return
	var cands: Array[String] = graph.pick_spawn_nodes_in_ring(focus_pos, 32.0, 96.0, deficit + 4)
	if cands.is_empty():
		return
	var jog_zone: bool = (dist_id == "parkland" or dist_id == "beach_riviera" or dist_id == "marina")
	for i: int in range(deficit):
		var ped: PedestrianNPC = far_pool[i]
		_pool_seed += 13
		var nid: String = cands[_pool_seed % cands.size()]
		var make_jogger: bool = jog_zone and ((_pool_seed % 3) == 0)
		if ped.relocate_to_sidewalk(nid, graph, make_jogger):
			_pool_relocations += 1

func get_nearby_active_count(focus_pos: Vector3, radius: float = 122.0) -> int:
	var r2: float = radius * radius
	var c: int = 0
	for p: PedestrianNPC in _pedestrians:
		if is_instance_valid(p) and p.visible:
			if Vector2(p.global_position.x - focus_pos.x, p.global_position.z - focus_pos.z).length_squared() <= r2:
				c += 1
	return c

func get_pool_relocation_count() -> int:
	return _pool_relocations

func get_rvo_solver() -> CrowdRVOSolver:
	return rvo_solver

func get_last_rvo_stats() -> Dictionary:
	return _last_rvo_stats
