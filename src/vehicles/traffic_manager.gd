class_name TrafficManager
extends Node3D
## Spawns and manages all parked drivable city vehicles and live AI Traffic vehicles
## across the 440m x 440m City of Novara. Every spawned vehicle is a full RaycastVehicle
## that the player can approach, stop, enter, and drive immediately.

const BASE_VEHICLE_SCENE: PackedScene = preload("res://src/vehicles/base_vehicle.tscn")
const LOOKAHEAD_DIST: float = 11.5
const WAYPOINT_ADVANCE_DIST: float = 9.0

class TrafficAgent extends RefCounted:
	var vehicle: RaycastVehicle
	var route: PackedVector3Array
	var wp_index: int = 0
	var cruise_kmh: float = 36.0
	var stuck_timer: float = 0.0

var _all_vehicles: Array[RaycastVehicle] = []
var _agents: Array[TrafficAgent] = []
var _starter_vehicle: RaycastVehicle = null
var _initial_transforms: Dictionary = {}

func setup(starter: RaycastVehicle) -> void:
	_starter_vehicle = starter
	_all_vehicles.clear()
	_agents.clear()
	_initial_transforms.clear()
	if starter != null:
		_all_vehicles.append(starter)
	_spawn_parked_fleet()
	_spawn_live_traffic()

func get_all_vehicles() -> Array[RaycastVehicle]:
	return _all_vehicles

func get_active_ai_count() -> int:
	var count: int = 0
	for ag: TrafficAgent in _agents:
		if is_instance_valid(ag.vehicle) and ag.vehicle.is_ai_controlled():
			count += 1
	return count

func find_vehicle_by_archetype(arch: String, prefer_parked: bool = true) -> RaycastVehicle:
	var fallback: RaycastVehicle = null
	for v: RaycastVehicle in _all_vehicles:
		if not is_instance_valid(v) or v == _starter_vehicle:
			continue
		if v.archetype == arch:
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

func _spawn_parked_fleet() -> void:
	# 6 Parked Hero Vehicles across Old Town & all 4 districts (zero conflict with starter test lane).
	var specs: Array = [
		# [name, archetype, color, pos, yaw_deg]
		["ParkedMuscle_OldTown", "muscle", Color.WHITE, Vector3(4.2, 0.08, 22.5), 0.0],
		["ParkedPolice_MainEast", "police", Color.WHITE, Vector3(24.0, 0.08, -4.4), 90.0],
		["ParkedTaxi_MainWest", "taxi", Color.WHITE, Vector3(-26.0, 0.08, -4.4), 90.0],
		["ParkedSedan_Downtown", "sedan", VehicleCatalog.SEDAN_COLORS[0], Vector3(16.0, 0.08, -74.0), 90.0],
		["ParkedHatch_CentralPark", "hatch", VehicleCatalog.HATCH_COLORS[1], Vector3(74.0, 0.08, -26.0), 180.0],
		["ParkedSedan_Industrial", "sedan", VehicleCatalog.SEDAN_COLORS[1], Vector3(-18.0, 0.08, 74.0), -90.0],
	]
	for sp: Array in specs:
		var v: RaycastVehicle = _create_vehicle(
			String(sp[0]),
			String(sp[1]),
			sp[2] as Color,
			sp[3] as Vector3,
			float(sp[4]),
			false
		)
		_initial_transforms[v] = v.global_transform

func _spawn_live_traffic() -> void:
	# Loop A: Inner City Boulevard Clockwise (x = +/-66.6, z = +/-66.6, bevel corners at +/-58).
	var loop_inner: PackedVector3Array = PackedVector3Array([
		Vector3(-66.6, 0.0, 58.0),
		Vector3(-66.6, 0.0, 0.0),
		Vector3(-66.6, 0.0, -58.0),
		Vector3(-58.0, 0.0, -66.6),
		Vector3(0.0, 0.0, -66.6),
		Vector3(58.0, 0.0, -66.6),
		Vector3(66.6, 0.0, -58.0),
		Vector3(66.6, 0.0, 0.0),
		Vector3(66.6, 0.0, 58.0),
		Vector3(58.0, 0.0, 66.6),
		Vector3(0.0, 0.0, 66.6),
		Vector3(-58.0, 0.0, 66.6),
	])
	# Loop B: Outer Ring Highway Counter-Clockwise (x = +/-173.6, z = +/-173.6, bevel corners at +/-160).
	var loop_outer: PackedVector3Array = PackedVector3Array([
		Vector3(-160.0, 0.0, 173.6),
		Vector3(0.0, 0.0, 173.6),
		Vector3(160.0, 0.0, 173.6),
		Vector3(173.6, 0.0, 160.0),
		Vector3(173.6, 0.0, 0.0),
		Vector3(173.6, 0.0, -160.0),
		Vector3(160.0, 0.0, -173.6),
		Vector3(0.0, 0.0, -173.6),
		Vector3(-160.0, 0.0, -173.6),
		Vector3(-173.6, 0.0, -160.0),
		Vector3(-173.6, 0.0, 0.0),
		Vector3(-173.6, 0.0, 160.0),
	])
	# Loop C: Old Town Main Street Eastbound -> Central Park South -> Industrial West -> Residential North.
	var loop_main: PackedVector3Array = PackedVector3Array([
		Vector3(-58.0, 0.0, 3.3),
		Vector3(0.0, 0.0, 3.3),
		Vector3(58.0, 0.0, 3.3),
		Vector3(66.6, 0.0, 11.0),
		Vector3(66.6, 0.0, 58.0),
		Vector3(58.0, 0.0, 66.6),
		Vector3(0.0, 0.0, 66.6),
		Vector3(-58.0, 0.0, 66.6),
		Vector3(-66.6, 0.0, 58.0),
		Vector3(-66.6, 0.0, 11.0),
	])

	var traffic_specs: Array = [
		# [name, archetype, color, route, start_wp_idx, spawn_pos, cruise_kmh]
		["TrafficTaxi_InnerN", "taxi", Color.WHITE, loop_inner, 5, Vector3(26.0, 0.08, -66.6), 36.0],
		["TrafficSedan_InnerE", "sedan", VehicleCatalog.SEDAN_COLORS[2], loop_inner, 8, Vector3(66.6, 0.08, 12.0), 38.0],
		["TrafficHatch_InnerW", "hatch", VehicleCatalog.HATCH_COLORS[2], loop_inner, 2, Vector3(-66.6, 0.08, -14.0), 35.0],
		["TrafficPolice_RingE", "police", Color.WHITE, loop_outer, 5, Vector3(173.6, 0.08, 36.0), 50.0],
		["TrafficMuscle_RingN", "muscle", Color.WHITE, loop_outer, 8, Vector3(-36.0, 0.08, -173.6), 52.0],
		["TrafficSedan_RingW", "sedan", VehicleCatalog.SEDAN_COLORS[3], loop_outer, 11, Vector3(-173.6, 0.08, -18.0), 48.0],
		["TrafficHatch_MainSt", "hatch", VehicleCatalog.HATCH_COLORS[3], loop_main, 2, Vector3(28.0, 0.08, 3.3), 32.0],
	]

	for ts: Array in traffic_specs:
		var route: PackedVector3Array = ts[3] as PackedVector3Array
		var wp_idx: int = int(ts[4])
		var spawn_pos: Vector3 = ts[5] as Vector3
		var next_wp: Vector3 = route[wp_idx]
		var dir: Vector3 = Vector3(next_wp.x - spawn_pos.x, 0.0, next_wp.z - spawn_pos.z).normalized()
		var yaw_deg: float = rad_to_deg(atan2(-dir.x, -dir.z))
		var v: RaycastVehicle = _create_vehicle(
			String(ts[0]),
			String(ts[1]),
			ts[2] as Color,
			spawn_pos,
			yaw_deg,
			true
		)
		var agent: TrafficAgent = TrafficAgent.new()
		agent.vehicle = v
		agent.route = route
		agent.wp_index = wp_idx
		agent.cruise_kmh = float(ts[6])
		_agents.append(agent)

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
	for ag: TrafficAgent in _agents:
		if not is_instance_valid(ag.vehicle) or not ag.vehicle.is_ai_controlled():
			continue
		_update_agent(ag, delta)

func _update_agent(ag: TrafficAgent, delta: float) -> void:
	var v: RaycastVehicle = ag.vehicle
	var pos: Vector3 = v.global_position
	var fwd: Vector3 = -v.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()
	var right: Vector3 = v.global_transform.basis.x
	right.y = 0.0
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()

	var route_len: int = ag.route.size()
	var target: Vector3 = ag.route[ag.wp_index]
	var flat_dist: float = Vector2(target.x - pos.x, target.z - pos.z).length()
	if flat_dist < WAYPOINT_ADVANCE_DIST:
		ag.wp_index = (ag.wp_index + 1) % route_len
		target = ag.route[ag.wp_index]

	# Pure-pursuit aim point blending current waypoint toward next segment for smooth turns.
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

	# Reduce cruise speed gently through sharp turns so traffic never slides or tips.
	var turn_slowdown: float = clampf(1.0 - absf(signed_left_rad) * 0.65, 0.45, 1.0)
	var target_kmh: float = ag.cruise_kmh * turn_slowdown

	# Obstacle & Player detection cone directly ahead of the vehicle.
	var obstacle_dist: float = _detect_forward_obstacle_dist(v, pos, fwd, right)
	if obstacle_dist < 8.5:
		v.set_ai_controls(0.0, steer_cmd * 0.4, true)
		return
	elif obstacle_dist < 15.0:
		target_kmh = minf(target_kmh, (obstacle_dist - 8.5) * 3.5)

	var speed_kmh: float = v.linear_velocity.dot(fwd) * 3.6
	var throttle_cmd: float = 0.0
	var handbrake: bool = false
	if speed_kmh < target_kmh - 2.0:
		throttle_cmd = clampf((target_kmh - speed_kmh) / 16.0, 0.28, 0.82)
	elif speed_kmh > target_kmh + 6.0:
		throttle_cmd = -0.35

	# Anti-stuck recovery if an obstacle trapped the car long-term.
	if absf(speed_kmh) < 1.2 and obstacle_dist >= 15.0:
		ag.stuck_timer += delta
		if ag.stuck_timer > 4.5:
			v.linear_velocity = Vector3.ZERO
			v.angular_velocity = Vector3.ZERO
			ag.stuck_timer = 0.0
	else:
		ag.stuck_timer = 0.0

	v.set_ai_controls(throttle_cmd, steer_cmd, handbrake)

func _detect_forward_obstacle_dist(self_v: RaycastVehicle, pos: Vector3, fwd: Vector3, right: Vector3) -> float:
	var min_ahead: float = 999.0
	# Check on-foot player so traffic politely stops if player stands in road to board.
	if GameManager.active_player != null and GameManager.active_vehicle == null:
		var p_diff: Vector3 = GameManager.active_player.global_position - pos
		var p_ahead: float = p_diff.dot(fwd)
		var p_lat: float = absf(p_diff.dot(right))
		if p_ahead > 1.8 and p_ahead < 15.0 and p_lat < 2.6:
			min_ahead = minf(min_ahead, p_ahead)
	# Check all other vehicles in the city.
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
