class_name CrowdRVOSolver
extends RefCounted
## Local Reciprocal Velocity Obstacles (RVO) & Personality-Weighted Crowd Avoidance (v0.15.0).
## Selectively adapted from phalladar/crowd-simulator (MIT License) for Godot 4.7 Mobile:
## - Combines NavigationServer3D RVO2 agents (when available) with deterministic pairwise
##   ORCA-inspired velocity repulsion + personal space separation + oncoming right-hand pass bias.
## - Supports 3 pedestrian personalities ("rushed" compliance 0.35, "normal" 1.0, "cautious" 1.35)
##   so crowds flow naturally on sidewalks without bunching or passing through one another.
## - Active near the player (<= 55m), automatically throttled/bypassed for distant pedestrians.

const PERSONALITY_COMPLIANCE: Dictionary = {
	"rushed": 0.35,
	"normal": 1.00,
	"cautious": 1.35,
}

const DEFAULT_RADIUS: float = 0.42
const TIME_HORIZON: float = 1.65
const NEIGHBOR_DIST: float = 4.5
const VEHICLE_AVOID_RADIUS: float = 3.4
const ACTIVE_RVO_RANGE: float = 58.0

# agent_id (int) -> Dictionary state
var _agents: Dictionary = {}
var _next_id: int = 1
var _nav_map: RID = RID()
var _use_nav_server_rvo: bool = false

# Spatial hash cell size (meters) for O(N) neighbor lookup even at 36+ agents
const CELL_SIZE: float = 5.0
var _grid: Dictionary = {}

func configure_nav_map(nav_map: RID) -> void:
	_nav_map = nav_map
	_use_nav_server_rvo = nav_map.is_valid()

func register_agent(pos: Vector3, radius: float = DEFAULT_RADIUS, max_speed: float = 1.65, personality: String = "normal") -> int:
	var aid: int = _next_id
	_next_id += 1
	var compliance: float = float(PERSONALITY_COMPLIANCE.get(personality, 1.0))
	var nav_rid: RID = RID()
	if _use_nav_server_rvo:
		nav_rid = NavigationServer3D.agent_create()
		NavigationServer3D.agent_set_map(nav_rid, _nav_map)
		NavigationServer3D.agent_set_avoidance_enabled(nav_rid, true)
		NavigationServer3D.agent_set_radius(nav_rid, radius)
		NavigationServer3D.agent_set_neighbor_distance(nav_rid, NEIGHBOR_DIST)
		NavigationServer3D.agent_set_max_neighbors(nav_rid, 8)
		NavigationServer3D.agent_set_time_horizon_agents(nav_rid, TIME_HORIZON)
		NavigationServer3D.agent_set_max_speed(nav_rid, max_speed)
		NavigationServer3D.agent_set_position(nav_rid, pos)
	_agents[aid] = {
		"id": aid,
		"pos": pos,
		"vel": Vector3.ZERO,
		"pref_vel": Vector3.ZERO,
		"safe_vel": Vector3.ZERO,
		"radius": radius,
		"max_speed": max_speed,
		"personality": personality,
		"compliance": compliance,
		"active": true,
		"nav_rid": nav_rid,
	}
	return aid

func unregister_agent(aid: int) -> void:
	if not _agents.has(aid):
		return
	var ag: Dictionary = _agents[aid] as Dictionary
	var nrid: RID = ag["nav_rid"] as RID
	if nrid.is_valid():
		NavigationServer3D.free_rid(nrid)
	_agents.erase(aid)

func clear() -> void:
	for aid: Variant in _agents.keys():
		var ag: Dictionary = _agents[aid] as Dictionary
		var nrid: RID = ag["nav_rid"] as RID
		if nrid.is_valid():
			NavigationServer3D.free_rid(nrid)
	_agents.clear()
	_grid.clear()

func set_agent_state(aid: int, pos: Vector3, cur_vel: Vector3, pref_vel: Vector3, active: bool = true) -> void:
	if not _agents.has(aid):
		return
	var ag: Dictionary = _agents[aid] as Dictionary
	ag["pos"] = pos
	ag["vel"] = cur_vel
	ag["pref_vel"] = pref_vel
	ag["active"] = active
	var nrid: RID = ag["nav_rid"] as RID
	if nrid.is_valid() and active:
		NavigationServer3D.agent_set_position(nrid, pos)
		NavigationServer3D.agent_set_velocity(nrid, pref_vel)

func get_safe_velocity(aid: int) -> Vector3:
	if not _agents.has(aid):
		return Vector3.ZERO
	return (_agents[aid] as Dictionary)["safe_vel"] as Vector3

func get_agent_count() -> int:
	return _agents.size()

## Computes reciprocal avoidance velocities for all active agents around `focus_pos`
## while steering cleanly away from obstacles (e.g. player, vehicles).
func step(focus_pos: Vector3, obstacles: Array[Dictionary] = []) -> Dictionary:
	_grid.clear()
	var active_ids: Array[int] = []
	var range_sq: float = ACTIVE_RVO_RANGE * ACTIVE_RVO_RANGE
	for aid_v: Variant in _agents.keys():
		var aid: int = int(aid_v)
		var ag: Dictionary = _agents[aid] as Dictionary
		if not bool(ag["active"]):
			ag["safe_vel"] = ag["pref_vel"]
			continue
		var p: Vector3 = ag["pos"] as Vector3
		var dx_f: float = p.x - focus_pos.x
		var dz_f: float = p.z - focus_pos.z
		if (dx_f * dx_f + dz_f * dz_f) > range_sq:
			# Distant pedestrian: bypass RVO to preserve mobile frame budget
			ag["safe_vel"] = ag["pref_vel"]
			continue
		active_ids.append(aid)
		var ck: Vector2i = Vector2i(int(floor(p.x / CELL_SIZE)), int(floor(p.z / CELL_SIZE)))
		if not _grid.has(ck):
			_grid[ck] = []
		(_grid[ck] as Array).append(aid)

	var pair_checks: int = 0
	var min_sep: float = 999.0
	for aid: int in active_ids:
		var ag: Dictionary = _agents[aid] as Dictionary
		var p: Vector3 = ag["pos"] as Vector3
		var pref: Vector3 = ag["pref_vel"] as Vector3
		var r_a: float = float(ag["radius"])
		var max_spd: float = float(ag["max_speed"])
		var comp_a: float = float(ag["compliance"])
		var v_a: Vector2 = Vector2(pref.x, pref.z)
		var steer: Vector2 = Vector2.ZERO
		var ck: Vector2i = Vector2i(int(floor(p.x / CELL_SIZE)), int(floor(p.z / CELL_SIZE)))

		for gx: int in range(ck.x - 1, ck.x + 2):
			for gz: int in range(ck.y - 1, ck.y + 2):
				var cell_k: Vector2i = Vector2i(gx, gz)
				if not _grid.has(cell_k):
					continue
				for bid_v: Variant in (_grid[cell_k] as Array):
					var bid: int = int(bid_v)
					if bid == aid:
						continue
					pair_checks += 1
					var bg: Dictionary = _agents[bid] as Dictionary
					var bp: Vector3 = bg["pos"] as Vector3
					var rel: Vector2 = Vector2(p.x - bp.x, p.z - bp.z)
					var dist: float = rel.length()
					if dist > NEIGHBOR_DIST:
						continue
					var r_b: float = float(bg["radius"])
					var combined_r: float = r_a + r_b + 0.18
					min_sep = minf(min_sep, dist)

					var dir_away: Vector2
					if dist < 0.001:
						# Deterministic tie-breaker so identical positions separate immediately
						var ang: float = float((aid * 97) % 360) * 0.0174533
						dir_away = Vector2(cos(ang), sin(ang))
					else:
						dir_away = rel / dist

					var comp_b: float = float(bg["compliance"])
					var share: float = clampf(comp_a / maxf(comp_a + comp_b, 0.1), 0.2, 0.85)

					# 1) Immediate personal-space separation (prevents body clipping)
					if dist < combined_r:
						var overlap: float = (combined_r - dist) / maxf(combined_r, 0.1)
						steer += dir_away * (overlap * max_spd * 2.4 * share)

					# 2) Predictive RVO / Time-to-Collision sidestep (keeps oncoming peds passing smoothly)
					var bv: Vector3 = bg["vel"] as Vector3
					var rel_v: Vector2 = v_a - Vector2(bv.x, bv.z)
					var closing: float = -rel_v.dot(dir_away)
					if closing > 0.08 and dist < NEIGHBOR_DIST:
						var ttc: float = maxf(dist - combined_r, 0.05) / closing
						if ttc < TIME_HORIZON:
							var urgency: float = (1.0 - ttc / TIME_HORIZON) * share
							# Right-hand sidewalk passing rule (perpendicular to approach vector)
							var right_perp: Vector2 = Vector2(-dir_away.y, dir_away.x)
							steer += (dir_away * 0.65 + right_perp * 1.05) * (urgency * max_spd * 1.45)

		# 3) Dynamic obstacles (player body, parked/moving vehicles)
		for obs: Dictionary in obstacles:
			var op: Vector3 = obs.get("pos", Vector3.ZERO) as Vector3
			var orad: float = float(obs.get("radius", 0.85))
			var orel: Vector2 = Vector2(p.x - op.x, p.z - op.z)
			var odist: float = orel.length()
			var safe_r: float = r_a + orad + 0.45
			if odist < safe_r + 1.4:
				var odir: Vector2 = (orel / odist) if odist > 0.001 else Vector2(1.0, 0.0)
				var strength: float = clampf((safe_r + 1.4 - odist) / (safe_r + 1.4), 0.0, 1.0)
				var is_veh: bool = bool(obs.get("is_vehicle", false))
				var mult: float = 2.6 if is_veh else 1.5
				steer += odir * (strength * max_spd * mult)

		var out_v: Vector2 = v_a + steer
		var spd: float = out_v.length()
		if spd > max_spd * 1.15:
			out_v = out_v * ((max_spd * 1.15) / spd)
		ag["safe_vel"] = Vector3(out_v.x, 0.0, out_v.y)

	return {
		"active_agents": active_ids.size(),
		"pair_checks": pair_checks,
		"min_separation": min_sep if min_sep < 900.0 else -1.0,
	}
