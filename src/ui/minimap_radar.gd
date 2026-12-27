class_name MinimapRadar
extends Control
## Hardware-accelerated circular GTA-style GPS Minimap for the 440m x 440m City of Novara.
## Rotates with the player/vehicle heading, displays roads, park, garage, live vehicles,
## chasing police beacons, pedestrians, and clamped pulsing mission objective waypoints.

const RADAR_RADIUS: float = 64.0
const WORLD_RANGE_M: float = 115.0
const GARAGE_POS: Vector3 = Vector3(0.0, 0.0, -21.0)
const ROAD_COORDS: Array[float] = [-170.0, -70.0, 0.0, 70.0, 170.0]

var _traffic_manager: Node3D = null
var _pedestrian_manager: Node3D = null
var _mission_target: Vector3 = Vector3.ZERO
var _has_mission_target: bool = false
var _wanted_stars: int = 0
var _pulse: float = 0.0
var _redraw_accum: float = 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(RADAR_RADIUS * 2.0 + 8.0, RADAR_RADIUS * 2.0 + 8.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not EventBus.mission_updated.is_connected(_on_mission_updated):
		EventBus.mission_updated.connect(_on_mission_updated)
	if not EventBus.wanted_level_changed.is_connected(_on_wanted_changed):
		EventBus.wanted_level_changed.connect(_on_wanted_changed)

func bind_world_sources(traffic_mgr: Node3D, ped_mgr: Node3D) -> void:
	_traffic_manager = traffic_mgr
	_pedestrian_manager = ped_mgr

func _on_mission_updated(_title: String, _obj: String, target_pos: Vector3, has_target: bool) -> void:
	_mission_target = target_pos
	_has_mission_target = has_target

func _on_wanted_changed(stars: int, _heat: float) -> void:
	_wanted_stars = stars

func _process(delta: float) -> void:
	_pulse += delta * 5.0
	_redraw_accum += delta
	if _redraw_accum >= 0.05: # 20Hz smooth redraw -> negligible mobile CPU cost
		_redraw_accum = 0.0
		queue_redraw()

func _get_actor_pose() -> Dictionary:
	var actor: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	if actor == null or not is_instance_valid(actor):
		return {"pos": Vector3.ZERO, "yaw": 0.0}
	var fwd: Vector3 = -actor.global_transform.basis.z
	if not GameManager.is_driving():
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			fwd = -cam.global_transform.basis.z
	var yaw: float = atan2(-fwd.x, -fwd.z)
	return {"pos": actor.global_position, "yaw": yaw}

func _world_to_radar(world_pos: Vector3, origin: Vector3, yaw: float, center: Vector2) -> Vector2:
	var dx: float = world_pos.x - origin.x
	var dz: float = world_pos.z - origin.z
	var c: float = cos(-yaw)
	var s: float = sin(-yaw)
	var rx: float = dx * c - dz * s
	var ry: float = dx * s + dz * c
	var px_scale: float = (RADAR_RADIUS - 4.0) / WORLD_RANGE_M
	return center + Vector2(rx * px_scale, ry * px_scale)

func _draw() -> void:
	var center: Vector2 = size * 0.5
	var r: float = RADAR_RADIUS
	var pose: Dictionary = _get_actor_pose()
	var origin: Vector3 = pose["pos"] as Vector3
	var yaw: float = float(pose["yaw"])

	# Dark glass radar disc background
	draw_circle(center, r, Color(0.05, 0.07, 0.11, 0.78))

	# Draw East Central Park green zone clipped cleanly inside radar
	var park_pt: Vector2 = _world_to_radar(Vector3(120.0, 0.0, 0.0), origin, yaw, center)
	if park_pt.distance_to(center) < r + 24.0:
		var clamped_p: Vector2 = center + (park_pt - center).limit_length(r - 12.0)
		draw_circle(clamped_p, 14.0, Color(0.14, 0.42, 0.24, 0.35))

	# Draw 440m city road grid lines clipped inside radar circle
	var road_col: Color = Color(0.46, 0.52, 0.60, 0.62)
	var ring_col: Color = Color(0.62, 0.68, 0.76, 0.75)
	for ax: float in ROAD_COORDS:
		var p1: Vector2 = _world_to_radar(Vector3(ax, 0.0, -176.0), origin, yaw, center)
		var p2: Vector2 = _world_to_radar(Vector3(ax, 0.0, 176.0), origin, yaw, center)
		_draw_clipped_line(p1, p2, center, r - 3.0, ring_col if absf(ax) > 120.0 else road_col, 3.2 if absf(ax) > 120.0 else 2.2)
	for az: float in ROAD_COORDS:
		var p1: Vector2 = _world_to_radar(Vector3(-176.0, 0.0, az), origin, yaw, center)
		var p2: Vector2 = _world_to_radar(Vector3(176.0, 0.0, az), origin, yaw, center)
		_draw_clipped_line(p1, p2, center, r - 3.0, ring_col if absf(az) > 120.0 else road_col, 3.2 if absf(az) > 120.0 else 2.2)

	# Salim's Garage green wrench/home beacon
	var gar_pt: Vector2 = _world_to_radar(GARAGE_POS, origin, yaw, center)
	if gar_pt.distance_to(center) <= r - 6.0:
		draw_circle(gar_pt, 4.5, Color(0.24, 0.88, 0.56, 0.92))
		draw_arc(gar_pt, 6.0, 0.0, TAU, 16, Color(0.24, 0.88, 0.56, 0.55), 1.4)

	# Pedestrians (subtle soft light dots)
	if _pedestrian_manager != null and _pedestrian_manager.has_method("get_pedestrian_positions"):
		var peds: PackedVector3Array = _pedestrian_manager.call("get_pedestrian_positions") as PackedVector3Array
		for pp: Vector3 in peds:
			var pt: Vector2 = _world_to_radar(pp, origin, yaw, center)
			if pt.distance_to(center) <= r - 5.0:
				draw_circle(pt, 2.0, Color(0.85, 0.90, 0.96, 0.58))

	# Live Vehicles (including flashing Red/Blue Police Cruisers!)
	var siren_red: bool = fmod(_pulse, 2.0) < 1.0
	if _traffic_manager != null and _traffic_manager.has_method("get_vehicle_blips"):
		var blips: Array = _traffic_manager.call("get_vehicle_blips") as Array
		for b: Variant in blips:
			var bd: Dictionary = b as Dictionary
			if bool(bd.get("is_driven", false)):
				continue
			var vp: Vector2 = _world_to_radar(bd["pos"] as Vector3, origin, yaw, center)
			if vp.distance_to(center) > r - 5.0:
				continue
			var arch: String = String(bd.get("archetype", "hatch"))
			var pursuing: bool = bool(bd.get("is_pursuing", false))
			if arch == "police":
				var pcol: Color = Color(1.0, 0.22, 0.24) if siren_red else Color(0.22, 0.58, 1.0)
				draw_circle(vp, 4.2 if pursuing else 3.2, pcol)
				if pursuing:
					draw_arc(vp, 6.8, 0.0, TAU, 16, Color(pcol.r, pcol.g, pcol.b, 0.55), 1.6)
			else:
				draw_circle(vp, 2.6, Color(0.70, 0.82, 0.96, 0.85))

	# Pulsing Golden Mission Target (clamped to radar edge if distant!)
	if _has_mission_target:
		var mp: Vector2 = _world_to_radar(_mission_target, origin, yaw, center)
		var rel: Vector2 = mp - center
		var clamped_mp: Vector2 = center + rel.limit_length(r - 6.0)
		var ring_r: float = 5.5 + sin(_pulse) * 1.6
		draw_circle(clamped_mp, 4.4, Color(1.0, 0.82, 0.18, 0.96))
		draw_arc(clamped_mp, ring_r, 0.0, TAU, 18, Color(1.0, 0.88, 0.35, 0.72), 1.6)

	# Player directional triangle arrow at center (always facing Up)
	var tri: PackedVector2Array = PackedVector2Array([
		center + Vector2(0.0, -7.5),
		center + Vector2(5.2, 5.5),
		center + Vector2(0.0, 2.5),
		center + Vector2(-5.2, 5.5),
	])
	draw_colored_polygon(tri, Color(0.98, 0.99, 1.0, 0.98))

	# North compass tick on outer ring
	var north_dir: Vector2 = Vector2(sin(-yaw), -cos(-yaw))
	var north_pt: Vector2 = center + north_dir * (r - 1.0)
	draw_circle(north_pt, 4.5, Color(0.10, 0.14, 0.20, 0.95))
	draw_circle(north_pt, 2.2, Color(0.96, 0.34, 0.30, 0.95))

	# Outer rim bezel (flashes blue/red during Police Chase!)
	var rim_col: Color = Color(0.88, 0.93, 1.0, 0.42)
	if _wanted_stars > 0:
		rim_col = Color(1.0, 0.28, 0.28, 0.90) if siren_red else Color(0.24, 0.62, 1.0, 0.90)
	draw_arc(center, r, 0.0, TAU, 48, rim_col, 2.4, true)

func _draw_clipped_line(a: Vector2, b: Vector2, c: Vector2, rad: float, col: Color, width: float) -> void:
	# Analytical line-segment vs circle intersection so roads clip cleanly inside radar disc.
	var d: Vector2 = b - a
	var f: Vector2 = a - c
	var qa: float = d.dot(d)
	if qa < 0.0001:
		return
	var qb: float = 2.0 * f.dot(d)
	var qc: float = f.dot(f) - rad * rad
	var disc: float = qb * qb - 4.0 * qa * qc
	if disc < 0.0:
		return
	var sq: float = sqrt(disc)
	var t1: float = clampf((-qb - sq) / (2.0 * qa), 0.0, 1.0)
	var t2: float = clampf((-qb + sq) / (2.0 * qa), 0.0, 1.0)
	if t2 - t1 > 0.002:
		draw_line(a + d * t1, a + d * t2, col, width, true)
