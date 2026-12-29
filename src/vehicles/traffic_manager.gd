class_name TrafficManager
extends Node3D
## Manages AI urban traffic, police pursuit interception, and chunk-streamed parked vehicles
## across Novara's 2x2 km 8-district road network using our 35-vehicle CC BY 4.0 catalog.
## Enforces a mobile-friendly active physics vehicle cap and distant low-poly LOD proxy swap.

const BASE_VEHICLE_SCENE: PackedScene = preload("res://src/vehicles/base_vehicle.tscn")
const WAYPOINT_ADVANCE_DIST: float = 9.5
const LOOKAHEAD_DIST: float = 13.0

class TrafficAgent:
	var vehicle: RaycastVehicle
	var route: PackedVector3Array
	var wp_index: int = 0
	var cruise_kmh: float = 40.0
	var stuck_timer: float = 0.0
	var is_police: bool = false
	var is_emergency: bool = false

var _all_vehicles: Array[RaycastVehicle] = []
var _agents: Array[TrafficAgent] = []
var _wanted_stars: int = 0
var _max_streamed_parked: int = 12
var _streamed_parked_count: int = 0
var _spawn_seed: int = 7
var _swat_escalation_level: int = 0
var _delivered_vehicles: Array[RaycastVehicle] = []
var _world_streamer: WorldStreamer = null
var _road_router: RoadTrafficRouter = null
var _sim_time: float = 0.0
var _signal_stop_frames: int = 0

func setup(starter_vehicle: RaycastVehicle) -> void:
	_all_vehicles.clear()
	_agents.clear()
	_streamed_parked_count = 0
	if starter_vehicle != null:
		_all_vehicles.append(starter_vehicle)

	if not EventBus.wanted_level_changed.is_connected(_on_wanted_level_changed):
		EventBus.wanted_level_changed.connect(_on_wanted_level_changed)

	# 1. Core showcase parked fleet near Salim's Garage & central districts (diverse categories immediately accessible!)
	var parked_specs: Array = [
		["ParkedLuxurySaloon", "luxury_saloon", Color(0.14, 0.17, 0.22), Vector3(-13.5, 0.08, -11.0), 180.0],
		["ParkedSupercar",     "supercar",      Color(0.76, 0.10, 0.12), Vector3(13.5, 0.08, 12.0), 0.0],
		["ParkedPolicePlaza",  "police",        Color.WHITE,             Vector3(14.5, 0.08, -14.0), 90.0],
		["ParkedAmbulance",    "ambulance",     Color.WHITE,             Vector3(-18.5, 0.08, 22.0), -90.0],
		["ParkedConvertible",  "luxury_convertible", Color.WHITE,        Vector3(24.0, 0.08, -6.5), -90.0],
		["ParkedLuxurySUV",    "luxury_suv",    Color(0.20, 0.26, 0.34), Vector3(-28.0, 0.08, -6.5), 90.0],
		["ParkedDesertPickup", "desert_pickup", Color.WHITE,             Vector3(36.0, 0.08, 8.5), 90.0],
		["ParkedFireEngine",   "fire_engine",   Color.WHITE,             Vector3(-38.0, 0.08, 28.0), 0.0],
		["ParkedFoodTruck",    "food_truck",    Color.WHITE,             Vector3(28.0, 0.08, 34.0), 180.0],
		["ParkedHotHatch",     "hot_hatchback", Color(0.12, 0.42, 0.62), Vector3(-24.0, 0.08, -32.0), 0.0],
		# v0.13.0 Mega-World Showcase Fleet (Hub Bikes/Supercars, Airport Jets/Helis, Marina Boats, Police SWAT, Stunts!)
		["HubSportBike",       "moto_sport",    Color.WHITE, Vector3(9.5, 0.08, 12.5), 0.0],
		["HubSupercarRed",     "supercar_red",  Color.WHITE, Vector3(-11.5, 0.08, 13.0), 0.0],
		["HubPoliceBike",      "moto_police",   Color.WHITE, Vector3(198.0, 0.08, -155.0), 0.0],
		["PoliceHQ_SWAT4x4",   "swat_tactical_4x4", Color.WHITE, Vector3(212.0, 0.08, -152.0), 0.0],
		["PoliceHQ_SWAT8x8",   "swat_heavy_8x8",    Color.WHITE, Vector3(230.0, 0.08, -152.0), 0.0],
		["Hospital_RescueHeli","air_police_heli",   Color.WHITE, Vector3(-175.0, 0.45, -235.0), 0.0],
		["Airport_FighterJet", "air_fighter_jet",   Color.WHITE, Vector3(1445.0, 0.35, -360.0), 0.0],
		["Airport_BizJet",     "air_business_jet",  Color.WHITE, Vector3(1445.0, 0.35, -180.0), 0.0],
		["Airport_Heli",       "air_turbine_heli",  Color.WHITE, Vector3(1445.0, 0.35, -40.0), 0.0],
		["Marina_LuxuryYacht", "boat_yacht",        Color.WHITE, Vector3(1740.0, 0.12, 1140.0), 180.0],
		["Marina_RaceBoat",    "boat_racer",        Color.WHITE, Vector3(1690.0, 0.12, 1180.0), 180.0],
		["Beach_JetSki_1",     "boat_jetski",       Color.WHITE, Vector3(70.0, 0.12, 1365.0), 180.0],
		["Beach_RescueBoat",   "boat_rescue",       Color.WHITE, Vector3(-80.0, 0.12, 1375.0), 180.0],
		["Stunt_DirtBike",     "moto_dirt",         Color.WHITE, Vector3(-1430.0, 0.08, 315.0), 0.0],
		["Circuit_AquaSuper",  "supercar_aqua",     Color.WHITE, Vector3(-1460.0, 0.08, -756.0), 90.0],
		["Circuit_TrackSuper", "supercar_orange",   Color.WHITE, Vector3(-1442.0, 0.08, -756.0), 90.0],
		["Desert_SWATBuggy",   "swat_buggy",        Color.WHITE, Vector3(22.0, 0.08, -1380.0), 0.0],
	]
	for spec: Array in parked_specs:
		_create_vehicle(String(spec[0]), String(spec[1]), spec[2] as Color, spec[3] as Vector3, float(spec[4]), false)

	# 2. Living AI Traffic Patrol Loops across Inner Midtown (+-360m) and Outer Ring Highway (+-840m)
	var loop_midtown: PackedVector3Array = PackedVector3Array([
		Vector3(-340.0, 0.0, -363.5),
		Vector3(0.0, 0.0, -363.5),
		Vector3(340.0, 0.0, -363.5),
		Vector3(363.5, 0.0, -340.0),
		Vector3(363.5, 0.0, 0.0),
		Vector3(363.5, 0.0, 340.0),
		Vector3(340.0, 0.0, 363.5),
		Vector3(0.0, 0.0, 363.5),
		Vector3(-340.0, 0.0, 363.5),
		Vector3(-363.5, 0.0, 340.0),
		Vector3(-363.5, 0.0, 0.0),
		Vector3(-363.5, 0.0, -340.0),
	])
	var loop_grand_ns: PackedVector3Array = PackedVector3Array([
		Vector3(4.2, 0.0, -820.0),
		Vector3(4.2, 0.0, -360.0),
		Vector3(4.2, 0.0, 0.0),
		Vector3(4.2, 0.0, 360.0),
		Vector3(4.2, 0.0, 820.0),
		Vector3(-4.2, 0.0, 820.0),
		Vector3(-4.2, 0.0, 360.0),
		Vector3(-4.2, 0.0, 0.0),
		Vector3(-4.2, 0.0, -360.0),
		Vector3(-4.2, 0.0, -820.0),
	])
	var loop_grand_ew: PackedVector3Array = PackedVector3Array([
		Vector3(-820.0, 0.0, 4.2),
		Vector3(-360.0, 0.0, 4.2),
		Vector3(0.0, 0.0, 4.2),
		Vector3(360.0, 0.0, 4.2),
		Vector3(820.0, 0.0, 4.2),
		Vector3(820.0, 0.0, -4.2),
		Vector3(360.0, 0.0, -4.2),
		Vector3(0.0, 0.0, -4.2),
		Vector3(-360.0, 0.0, -4.2),
		Vector3(-820.0, 0.0, -4.2),
	])
	var loop_highway: PackedVector3Array = PackedVector3Array([
		Vector3(-820.0, 0.0, -844.0),
		Vector3(0.0, 0.0, -844.0),
		Vector3(820.0, 0.0, -844.0),
		Vector3(844.0, 0.0, -820.0),
		Vector3(844.0, 0.0, 0.0),
		Vector3(844.0, 0.0, 820.0),
		Vector3(820.0, 0.0, 844.0),
		Vector3(0.0, 0.0, 844.0),
		Vector3(-820.0, 0.0, 844.0),
		Vector3(-844.0, 0.0, 820.0),
		Vector3(-844.0, 0.0, 0.0),
		Vector3(-844.0, 0.0, -820.0),
	])

	var traffic_specs: Array = [
		["TrafficTaxi_NS",        "taxi",            Color.WHITE,                    loop_grand_ns, 3, Vector3(4.2, 0.08, 72.0),     44.0],
		["TrafficPolice_NS",      "police",          Color.WHITE,                    loop_grand_ns, 8, Vector3(-4.2, 0.08, -95.0),   48.0],
		["TrafficMotoPolice_NS",  "moto_police",     Color.WHITE,                    loop_grand_ns, 2, Vector3(4.2, 0.08, -195.0),   52.0],
		["TrafficSUV_NS",         "luxury_suv",      Color(0.14, 0.17, 0.22),        loop_grand_ns, 6, Vector3(-4.2, 0.08, 225.0),   46.0],
		["TrafficSedan_EW",       "sedan",           VehicleCatalog.SEDAN_COLORS[0], loop_grand_ew, 3, Vector3(68.0, 0.08, 4.2),     42.0],
		["TrafficGT_EW",          "grand_tourer",    Color(0.58, 0.10, 0.12),        loop_grand_ew, 8, Vector3(-86.0, 0.08, -4.2),   54.0],
		["TrafficPolice_EW",      "police",          Color.WHITE,                    loop_grand_ew, 2, Vector3(-220.0, 0.08, 4.2),   48.0],
		["TrafficAmbulance_EW",   "ambulance",       Color.WHITE,                    loop_grand_ew, 7, Vector3(235.0, 0.08, -4.2),   44.0],
		["TrafficPolice_Mid",     "police",          Color.WHITE,                    loop_midtown,  1, Vector3(-110.0, 0.08, -363.5), 50.0],
		["TrafficMotoPolice_Mid", "moto_police",     Color.WHITE,                    loop_midtown,  6, Vector3(240.0, 0.08, 363.5),   54.0],
		["TrafficBus_Mid",        "school_bus",      Color.WHITE,                    loop_midtown,  4, Vector3(363.5, 0.08, -120.0),  34.0],
		["TrafficBoxTruck_Mid",   "box_truck",       Color.WHITE,                    loop_midtown,  7, Vector3(120.0, 0.08, 363.5),   36.0],
		["TrafficRoadster_Mid",   "sports_roadster", Color.WHITE,                    loop_midtown, 10, Vector3(-363.5, 0.08, 120.0),  54.0],
		["TrafficEconomy_Mid",    "economy_compact", Color(0.24, 0.42, 0.56),        loop_midtown,  2, Vector3(180.0, 0.08, -363.5),  40.0],
		["TrafficSemi_Hwy",       "show_semi",       Color.WHITE,                    loop_highway,  1, Vector3(-240.0, 0.08, -844.0), 58.0],
		["TrafficMuscle_Hwy",     "muscle",          Color(0.18, 0.22, 0.28),        loop_highway,  4, Vector3(844.0, 0.08, -220.0),  72.0],
		["TrafficPolice_Hwy",     "police",          Color.WHITE,                    loop_highway,  7, Vector3(210.0, 0.08, 844.0),   68.0],
		["TrafficPickup_Hwy",     "pickup",          Color(0.46, 0.28, 0.16),        loop_highway, 10, Vector3(-844.0, 0.08, 220.0),  64.0],
	]

	for ts: Array in traffic_specs:
		var arch: String = String(ts[1])
		var route: PackedVector3Array = ts[3] as PackedVector3Array
		var wp_idx: int = int(ts[4])
		var spawn_pos: Vector3 = ts[5] as Vector3
		var next_wp: Vector3 = route[wp_idx]
		var dir: Vector3 = Vector3(next_wp.x - spawn_pos.x, 0.0, next_wp.z - spawn_pos.z).normalized()
		var yaw_deg: float = rad_to_deg(atan2(-dir.x, -dir.z))
		var v: RaycastVehicle = _create_vehicle(String(ts[0]), arch, ts[2] as Color, spawn_pos, yaw_deg, true)
		var agent: TrafficAgent = TrafficAgent.new()
		agent.vehicle = v
		agent.route = route
		agent.wp_index = wp_idx
		agent.cruise_kmh = float(ts[6])
		agent.is_police = (arch == "police" or arch == "moto_police" or arch.begins_with("swat_"))
		agent.is_emergency = agent.is_police or arch == "ambulance"
		_agents.append(agent)

## Callback invoked by WorldStreamer when a chunk enters active range.
## Respects the active vehicle physics budget and restores saved position/health cleanly!
func spawn_chunk_parked_vehicle(
	slot_id: String,
	world_pos: Vector3,
	rot_y: float,
	district_id: String,
	saved_archetype: String,
	saved_health: float
) -> Node3D:
	_prune_freed_vehicles()
	if _all_vehicles.size() >= (32 + _max_streamed_parked):
		return null
	_spawn_seed += 1
	var arch: String = saved_archetype
	if arch.is_empty() or not VehicleCatalog.MODEL_PATHS.has(arch):
		arch = VehicleCatalog.pick_for_district(district_id, _spawn_seed)
	var col: Color = VehicleCatalog.HATCH_COLORS[_spawn_seed % VehicleCatalog.HATCH_COLORS.size()]
	var v: RaycastVehicle = _create_vehicle("StreamedCar_" + slot_id, arch, col, world_pos, rad_to_deg(rot_y), false)
	if saved_health < 0.99:
		v.set_health_ratio(saved_health)
	_streamed_parked_count += 1
	return v

func bind_world_streamer(ws: WorldStreamer) -> void:
	_world_streamer = ws
	if ws != null:
		_road_router = ws.traffic_router

func get_road_router() -> RoadTrafficRouter:
	return _road_router

func get_signal_stop_count() -> int:
	return _signal_stop_frames

func get_ambient_police_patrol_count() -> int:
	var c: int = 0
	for ag: TrafficAgent in _agents:
		if ag.is_police and is_instance_valid(ag.vehicle) and ag.vehicle.is_ai_controlled():
			c += 1
	return c

func set_quality_budget(max_streamed_parked: int) -> void:
	_max_streamed_parked = clampi(max_streamed_parked, 4, 24)

func _prune_freed_vehicles() -> void:
	var live: Array[RaycastVehicle] = []
	for v: RaycastVehicle in _all_vehicles:
		if is_instance_valid(v):
			live.append(v)
	_all_vehicles = live

func _on_wanted_level_changed(stars: int, _heat: float) -> void:
	_wanted_stars = stars
	if stars == 0:
		_swat_escalation_level = 0
	else:
		_check_police_escalation(stars)
	for ag: TrafficAgent in _agents:
		if ag.is_police and is_instance_valid(ag.vehicle):
			ag.vehicle.set_pursuit_mode(stars >= 1)

func get_all_vehicles() -> Array[RaycastVehicle]:
	_prune_freed_vehicles()
	return _all_vehicles

func get_active_traffic_count() -> int:
	var c: int = 0
	for ag: TrafficAgent in _agents:
		if is_instance_valid(ag.vehicle) and ag.vehicle.is_ai_controlled():
			c += 1
	return c

func get_police_vehicles() -> Array[RaycastVehicle]:
	var out: Array[RaycastVehicle] = []
	for ag: TrafficAgent in _agents:
		if ag.is_police and is_instance_valid(ag.vehicle):
			out.append(ag.vehicle)
	return out

func get_nearest_police_distance(world_pos: Vector3) -> float:
	var best: float = 9999.0
	for pv: RaycastVehicle in get_police_vehicles():
		best = minf(best, pv.global_position.distance_to(world_pos))
	return best

func _create_vehicle(
	node_name: String,
	arch: String,
	color: Color,
	pos: Vector3,
	yaw_deg: float,
	enable_ai: bool
) -> RaycastVehicle:
	var v: RaycastVehicle = BASE_VEHICLE_SCENE.instantiate() as RaycastVehicle
	v.name = node_name
	v.configure_vehicle(arch, color)
	v.position = pos
	v.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	add_child(v)
	v.set_ai_enabled(enable_ai)
	_all_vehicles.append(v)
	return v

func _physics_process(delta: float) -> void:
	_sim_time += delta
	for ag: TrafficAgent in _agents:
		if not is_instance_valid(ag.vehicle) or not ag.vehicle.is_ai_controlled():
			continue
		if ag.is_police and _wanted_stars >= 1:
			_update_police_pursuit(ag, delta)
		elif ag.route.size() >= 2:
			_update_agent(ag, delta)

func _update_police_pursuit(ag: TrafficAgent, delta: float) -> void:
	var v: RaycastVehicle = ag.vehicle
	var target_node: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	if target_node == null or not is_instance_valid(target_node):
		v.set_ai_controls(0.0, 0.0, true)
		return
	var pos: Vector3 = v.global_position
	var fwd: Vector3 = -v.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var right: Vector3 = v.global_transform.basis.x
	right.y = 0.0
	right = right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT

	var target_pos: Vector3 = target_node.global_position
	if target_node is RigidBody3D:
		target_pos += (target_node as RigidBody3D).linear_velocity * 0.65
	var steer_pos: Vector3 = target_pos
	if _road_router != null:
		steer_pos = _road_router.pick_pursuit_waypoint(pos, target_pos)
	var to_target: Vector3 = Vector3(steer_pos.x - pos.x, 0.0, steer_pos.z - pos.z)
	var dist: float = to_target.length()
	if dist < 5.8:
		v.set_ai_controls(0.0, 0.0, true)
		return
	var to_dir: Vector3 = to_target / maxf(dist, 0.01)
	var signed_left_rad: float = atan2(-right.dot(to_dir), fwd.dot(to_dir))
	var steer_cmd: float = clampf(signed_left_rad / deg_to_rad(28.0), -1.0, 1.0)
	var pursuit_kmh: float = minf(58.0 + float(_wanted_stars) * 6.0, 86.0)
	var turn_slow: float = clampf(1.0 - absf(signed_left_rad) * 0.55, 0.42, 1.0)
	var target_kmh: float = pursuit_kmh * turn_slow
	var speed_kmh: float = v.linear_velocity.dot(fwd) * 3.6
	var throttle_cmd: float = 0.0
	if absf(signed_left_rad) > deg_to_rad(110.0) and speed_kmh < 6.0:
		throttle_cmd = -0.65
		steer_cmd = -signf(steer_cmd)
	elif speed_kmh < target_kmh:
		throttle_cmd = clampf((target_kmh - speed_kmh) / 14.0, 0.42, 0.94)
	else:
		throttle_cmd = -0.25
	if absf(speed_kmh) < 1.0:
		ag.stuck_timer += delta
		if ag.stuck_timer > 2.2:
			throttle_cmd = -0.75
			steer_cmd = -steer_cmd
		if ag.stuck_timer > 3.6:
			ag.stuck_timer = 0.0
	else:
		ag.stuck_timer = 0.0
	v.set_ai_controls(throttle_cmd, steer_cmd, false)

func _update_agent(ag: TrafficAgent, delta: float) -> void:
	var v: RaycastVehicle = ag.vehicle
	var pos: Vector3 = v.global_position
	var fwd: Vector3 = -v.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var right: Vector3 = v.global_transform.basis.x
	right.y = 0.0
	right = right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT

	var route_len: int = ag.route.size()
	var target: Vector3 = ag.route[ag.wp_index]
	var flat_dist: float = Vector2(target.x - pos.x, target.z - pos.z).length()
	if flat_dist < WAYPOINT_ADVANCE_DIST:
		ag.wp_index = (ag.wp_index + 1) % route_len
		target = ag.route[ag.wp_index]

	var next_wp: Vector3 = ag.route[(ag.wp_index + 1) % route_len]
	var aim: Vector3 = target
	if flat_dist < LOOKAHEAD_DIST:
		var seg_dir: Vector3 = Vector3(next_wp.x - target.x, 0.0, next_wp.z - target.z)
		var seg_len: float = seg_dir.length()
		if seg_len > 0.1:
			aim = target + (seg_dir / seg_len) * minf(LOOKAHEAD_DIST - flat_dist, seg_len * 0.5)

	var to_aim: Vector3 = Vector3(aim.x - pos.x, 0.0, aim.z - pos.z)
	if to_aim.length_squared() < 0.01:
		return
	var to_dir: Vector3 = to_aim.normalized()
	var signed_left_rad: float = atan2(-right.dot(to_dir), fwd.dot(to_dir))
	var steer_cmd: float = clampf(signed_left_rad / deg_to_rad(30.0), -1.0, 1.0)
	var turn_slowdown: float = clampf(1.0 - absf(signed_left_rad) * 0.65, 0.45, 1.0)
	var base_kmh: float = ag.cruise_kmh
	if _road_router != null:
		var road_lim: float = _road_router.get_local_speed_limit(pos, ag.cruise_kmh)
		base_kmh = minf(ag.cruise_kmh, road_lim)
	var target_kmh: float = base_kmh * turn_slowdown

	if _road_router != null and not (ag.is_police and _wanted_stars >= 1):
		if _road_router.should_stop_for_signal(pos, fwd, _sim_time):
			_signal_stop_frames += 1
			v.set_ai_controls(0.0, steer_cmd * 0.25, true)
			return

	if not ag.is_emergency and _wanted_stars >= 1 and _is_emergency_nearby(pos):
		target_kmh = minf(target_kmh, 14.0)
		steer_cmd = clampf(steer_cmd + 0.16, -1.0, 1.0)

	var obstacle_dist: float = _detect_forward_obstacle_dist(v, pos, fwd, right)
	if obstacle_dist < 8.5:
		v.set_ai_controls(0.0, steer_cmd * 0.4, true)
		return
	elif obstacle_dist < 15.0:
		target_kmh = minf(target_kmh, (obstacle_dist - 8.5) * 3.5)

	var speed_kmh: float = v.linear_velocity.dot(fwd) * 3.6
	var throttle_cmd: float = 0.0
	if speed_kmh < target_kmh - 2.0:
		throttle_cmd = clampf((target_kmh - speed_kmh) / 16.0, 0.28, 0.82)
	elif speed_kmh > target_kmh + 6.0:
		throttle_cmd = -0.35

	if absf(speed_kmh) < 1.2 and obstacle_dist >= 15.0:
		ag.stuck_timer += delta
		if ag.stuck_timer > 4.5:
			v.linear_velocity = Vector3.ZERO
			v.angular_velocity = Vector3.ZERO
			ag.stuck_timer = 0.0
	else:
		ag.stuck_timer = 0.0

	v.set_ai_controls(throttle_cmd, steer_cmd, false)

func _detect_forward_obstacle_dist(self_v: RaycastVehicle, pos: Vector3, fwd: Vector3, right: Vector3) -> float:
	var min_ahead: float = 999.0
	if GameManager.active_player != null and GameManager.active_vehicle == null:
		var p_diff: Vector3 = GameManager.active_player.global_position - pos
		var p_ahead: float = p_diff.dot(fwd)
		var p_lat: float = absf(p_diff.dot(right))
		if p_ahead > 1.8 and p_ahead < 15.0 and p_lat < 2.6:
			min_ahead = minf(min_ahead, p_ahead)
	for other: RaycastVehicle in _all_vehicles:
		if other == self_v or not is_instance_valid(other):
			continue
		var diff: Vector3 = other.global_position - pos
		if diff.length_squared() > 256.0:
			continue
		var ahead: float = diff.dot(fwd)
		var lat: float = absf(diff.dot(right))
		if ahead > 2.2 and ahead < 15.0 and lat < 2.9:
			min_ahead = minf(min_ahead, ahead)
	return min_ahead

func _is_emergency_nearby(pos: Vector3) -> bool:
	for ag: TrafficAgent in _agents:
		if ag.is_police and is_instance_valid(ag.vehicle):
			if ag.vehicle.global_position.distance_squared_to(pos) < 784.0:
				return true
	return false

func get_vehicle_blips() -> Array:
	var out: Array = []
	for v: RaycastVehicle in _all_vehicles:
		if is_instance_valid(v):
			out.append({"pos": v.global_position, "archetype": v.archetype, "driven": v.is_driven()})
	return out


func get_active_ai_count() -> int:
	return get_active_traffic_count()

func get_pursuing_police_count() -> int:
	var c: int = 0
	for ag: TrafficAgent in _agents:
		if ag.is_police and is_instance_valid(ag.vehicle) and ag.vehicle.is_ai_controlled() and _wanted_stars >= 1:
			c += 1
	return c

func find_vehicle_by_archetype(arch: String, prefer_parked: bool = true) -> RaycastVehicle:
	var fallback: RaycastVehicle = null
	for v: RaycastVehicle in _all_vehicles:
		if not is_instance_valid(v) or v.archetype != arch:
			continue
		if prefer_parked and not v.is_ai_controlled():
			return v
		if fallback == null:
			fallback = v
	return fallback

func get_first_ai_vehicle() -> RaycastVehicle:
	for ag: TrafficAgent in _agents:
		if is_instance_valid(ag.vehicle) and ag.vehicle.is_ai_controlled():
			return ag.vehicle
	return null

func _pick_safe_reinforcement_spawn(tpos: Vector3, seed_val: int) -> Dictionary:
	if _road_router != null:
		return _road_router.pick_road_spawn_point(tpos, 115.0, 165.0, seed_val)
	var ang: float = float((seed_val * 73) % 360) * 0.0174533
	return {
		"pos": tpos + Vector3(cos(ang) * 135.0, 0.12, sin(ang) * 135.0),
		"yaw_deg": rad_to_deg(ang + PI),
	}

func _check_police_escalation(stars: int) -> void:
	var target: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	if target == null or not is_instance_valid(target):
		return
	var tpos: Vector3 = target.global_position
	if stars >= 2 and _swat_escalation_level < 2:
		_swat_escalation_level = 2
		var sp2: Dictionary = _pick_safe_reinforcement_spawn(tpos, 202 + _agents.size())
		_spawn_pursuit_unit("EscalationCruiser", "police", sp2["pos"] as Vector3, 78.0, float(sp2.get("yaw_deg", 0.0)))
	if stars >= 3 and _swat_escalation_level < 3:
		_swat_escalation_level = 3
		var sp3: Dictionary = _pick_safe_reinforcement_spawn(tpos, 303 + _agents.size())
		_spawn_pursuit_unit("EscalationMotoPolice", "moto_police", sp3["pos"] as Vector3, 86.0, float(sp3.get("yaw_deg", 0.0)))
		EventBus.notification_toast.emit("تحذير 3★: دراجات الشرطة السريعة انضمت للمطاردة!", Color(0.32, 0.72, 1.0))
	if stars >= 4 and _swat_escalation_level < 4:
		_swat_escalation_level = 4
		var sp4: Dictionary = _pick_safe_reinforcement_spawn(tpos, 404 + _agents.size())
		_spawn_pursuit_unit("EscalationSWAT4x4", "swat_tactical_4x4", sp4["pos"] as Vector3, 76.0, float(sp4.get("yaw_deg", 0.0)))
		EventBus.notification_toast.emit("تحذير 4★: مدرعات SWAT التكتيكية تطاردك!", Color(1.0, 0.56, 0.18))
	if stars >= 5 and _swat_escalation_level < 5:
		_swat_escalation_level = 5
		var sp5: Dictionary = _pick_safe_reinforcement_spawn(tpos, 505 + _agents.size())
		_spawn_pursuit_unit("EscalationSWAT8x8", "swat_heavy_8x8", sp5["pos"] as Vector3, 70.0, float(sp5.get("yaw_deg", 0.0)))
		EventBus.notification_toast.emit("تحذير 5★: قوات النخبة الثقيلة 8×8 في الموقع!", Color(1.0, 0.22, 0.22))

func _spawn_pursuit_unit(nm: String, arch: String, pos: Vector3, cruise_kmh: float, yaw_deg: float = 0.0) -> void:
	var active_escalation: int = 0
	for existing: TrafficAgent in _agents:
		if existing != null and is_instance_valid(existing.vehicle) and String(existing.vehicle.name).begins_with("Escalation"):
			active_escalation += 1
	if active_escalation >= 6:
		return
	var clamped: Vector3 = Vector3(clampf(pos.x, -1920.0, 1920.0), maxf(pos.y, 0.12), clampf(pos.z, -1920.0, 1920.0))
	var v: RaycastVehicle = _create_vehicle(nm + "_" + str(Time.get_ticks_msec() % 9999), arch, Color.WHITE, clamped, yaw_deg, true)
	v.set_pursuit_mode(true)
	var ag: TrafficAgent = TrafficAgent.new()
	ag.vehicle = v
	ag.route = PackedVector3Array([clamped, clamped + Vector3(120.0, 0.0, 0.0), clamped + Vector3(120.0, 0.0, 120.0)])
	ag.wp_index = 0
	ag.cruise_kmh = cruise_kmh
	ag.is_police = true
	ag.is_emergency = true
	_agents.append(ag)

func deliver_vehicle(archetype: String, near_pos: Vector3, heading_yaw: float) -> RaycastVehicle:
	if not VehicleCatalog.MODEL_PATHS.has(archetype):
		return null
	# Keep at most 4 smartphone-delivered vehicles alive without leaking the currently driven one.
	var scan_idx: int = 0
	while _delivered_vehicles.size() >= 4 and scan_idx < _delivered_vehicles.size():
		var cand: RaycastVehicle = _delivered_vehicles[scan_idx]
		if not is_instance_valid(cand):
			_delivered_vehicles.remove_at(scan_idx)
			continue
		if GameManager.active_vehicle == cand:
			scan_idx += 1
			continue
		_delivered_vehicles.remove_at(scan_idx)
		_all_vehicles.erase(cand)
		cand.queue_free()
	var vc: String = VehicleCatalog.get_vehicle_class(archetype)
	var fwd: Vector3 = Vector3(-sin(heading_yaw), 0.0, -cos(heading_yaw))
	var spawn_pos: Vector3 = near_pos + fwd * (10.5 if vc == "aircraft" else 7.5)
	spawn_pos.y = 0.22 if vc == "aircraft" else 0.12
	if vc == "boat" and not SpecialVehiclePhysics.is_in_water_zone(spawn_pos):
		# Auto-place boats neatly in the Riviera Ocean right off the Beach Pier!
		spawn_pos = Vector3(clampf(near_pos.x, -900.0, 900.0), 0.14, 1370.0)
	spawn_pos.x = clampf(spawn_pos.x, -1940.0, 1940.0)
	spawn_pos.z = clampf(spawn_pos.z, -1940.0, 1940.0)
	var v: RaycastVehicle = _create_vehicle("Delivered_%s_%d" % [archetype, Time.get_ticks_msec() % 10000], archetype, Color.WHITE, spawn_pos, rad_to_deg(heading_yaw), false)
	_delivered_vehicles.append(v)
	return v
