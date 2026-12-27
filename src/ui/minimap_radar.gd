class_name MinimapRadar
extends Control
## Mathematically exact rotating circular GTA-style GPS Minimap for the 720m x 720m City of Novara.
## Uses exact 2D dot-product basis projection (Camera-aligned UP = straight ahead of screen,
## player arrow rotated to exact true character/vehicle heading relative to camera).
## Tapping anywhere on the minimap opens the Full-Screen Interactive City Map!

const RADAR_RADIUS: float = 64.0
const WORLD_RANGE_M: float = 128.0
const GARAGE_POS: Vector3 = Vector3(0.0, 0.0, -21.0)
const ROAD_AXES: Array[float] = [-280.0, -170.0, -70.0, 0.0, 70.0, 170.0, 280.0]

var _traffic_manager: Node3D = null
var _pedestrian_manager: Node3D = null
var _mission_target: Vector3 = Vector3.ZERO
var _has_mission_target: bool = false
var _custom_waypoint: Vector3 = Vector3.ZERO
var _has_custom_waypoint: bool = false
var _wanted_stars: int = 0
var _pulse: float = 0.0
var _redraw_accum: float = 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(RADAR_RADIUS * 2.0 + 10.0, RADAR_RADIUS * 2.0 + 10.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not EventBus.mission_updated.is_connected(_on_mission_updated):
		EventBus.mission_updated.connect(_on_mission_updated)
	if not EventBus.wanted_level_changed.is_connected(_on_wanted_changed):
		EventBus.wanted_level_changed.connect(_on_wanted_changed)
	if not EventBus.custom_waypoint_set.is_connected(_on_custom_waypoint_set):
		EventBus.custom_waypoint_set.connect(_on_custom_waypoint_set)
	if not EventBus.custom_waypoint_cleared.is_connected(_on_custom_waypoint_cleared):
		EventBus.custom_waypoint_cleared.connect(_on_custom_waypoint_cleared)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.position.distance_to(size * 0.5) <= RADAR_RADIUS + 6.0:
				EventBus.map_toggle_requested.emit()
				accept_event()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed and st.position.distance_to(size * 0.5) <= RADAR_RADIUS + 6.0:
			EventBus.map_toggle_requested.emit()
			accept_event()

func bind_world_sources(traffic_mgr: Node3D, ped_mgr: Node3D) -> void:
	_traffic_manager = traffic_mgr
	_pedestrian_manager = ped_mgr

func _on_mission_updated(_title: String, _obj: String, target_pos: Vector3, has_target: bool) -> void:
	_mission_target = target_pos
	_has_mission_target = has_target

func _on_wanted_changed(stars: int, _heat: float) -> void:
	_wanted_stars = stars

func _on_custom_waypoint_set(world_pos: Vector3) -> void:
	_custom_waypoint = world_pos
	_has_custom_waypoint = true

func _on_custom_waypoint_cleared() -> void:
	_has_custom_waypoint = false

func _process(delta: float) -> void:
	_pulse += delta * 5.0
	_redraw_accum += delta
	if _redraw_accum >= 0.04: # 25Hz silky radar
		_redraw_accum = 0.0
		queue_redraw()

## Exact 2D basis (fwd_2d, right_2d) in XZ plane where +X=East, +Z=South, -Z=North.
static func project_world_to_radar(world_pos: Vector3, origin: Vector3, cam_fwd_2d: Vector2, center: Vector2, px_scale: float) -> Vector2:
	var right_2d: Vector2 = Vector2(-cam_fwd_2d.y, cam_fwd_2d.x)
	var rel: Vector2 = Vector2(world_pos.x - origin.x, world_pos.z - origin.z)
	var sx: float = rel.dot(right_2d) * px_scale
	var sy: float = -rel.dot(cam_fwd_2d) * px_scale
	return center + Vector2(sx, sy)

func _get_pose_basis() -> Dictionary:
	var actor: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	var origin: Vector3 = actor.global_position if (actor != null and is_instance_valid(actor)) else Vector3.ZERO
	# Actor's true facing vector in XZ (for the player arrow!).
	var actor_fwd_3d: Vector3 = Vector3.FORWARD
	if actor != null and is_instance_valid(actor):
		if GameManager.is_driving():
			actor_fwd_3d = -actor.global_transform.basis.z
		else:
			var vr: Node3D = actor.get_node_or_null("VisualRoot") as Node3D
			actor_fwd_3d = -vr.global_transform.basis.z if vr != null else -actor.global_transform.basis.z
	var actor_fwd_2d: Vector2 = Vector2(actor_fwd_3d.x, actor_fwd_3d.z)
	actor_fwd_2d = actor_fwd_2d.normalized() if actor_fwd_2d.length_squared() > 0.0001 else Vector2(0.0, -1.0)

	# Active 3D camera horizontal forward vector (UP on radar = straight ahead of your screen!).
	var cam_fwd_2d: Vector2 = actor_fwd_2d
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		var cf: Vector3 = -cam.global_transform.basis.z
		var cf2: Vector2 = Vector2(cf.x, cf.z)
		if cf2.length_squared() > 0.0001:
			cam_fwd_2d = cf2.normalized()
	return {"origin": origin, "cam_fwd": cam_fwd_2d, "actor_fwd": actor_fwd_2d}

func _draw() -> void:
	var center: Vector2 = size * 0.5
	var r: float = RADAR_RADIUS
	var px_scale: float = (r - 4.0) / WORLD_RANGE_M
	var pose: Dictionary = _get_pose_basis()
	var origin: Vector3 = pose["origin"] as Vector3
	var cam_fwd: Vector2 = pose["cam_fwd"] as Vector2
	var actor_fwd: Vector2 = pose["actor_fwd"] as Vector2
	var cam_right: Vector2 = Vector2(-cam_fwd.y, cam_fwd.x)

	# Calm deep slate radar disc background
	draw_circle(center, r, Color(0.06, 0.08, 0.12, 0.84))

	# Draw iconic district color patches (Central Park green, Seafront blue, Stadium pitch)
	_draw_world_rect(Vector3(120.0, 0.0, 0.0), Vector2(72.0, 112.0), origin, cam_fwd, center, px_scale, r - 3.0, Color(0.15, 0.44, 0.25, 0.42))
	_draw_world_rect(Vector3(0.0, 0.0, 326.0), Vector2(680.0, 68.0), origin, cam_fwd, center, px_scale, r - 3.0, Color(0.10, 0.42, 0.62, 0.55))
	_draw_world_rect(Vector3(-225.0, 0.0, -225.0), Vector2(62.0, 44.0), origin, cam_fwd, center, px_scale, r - 3.0, Color(0.16, 0.48, 0.26, 0.45))

	# Draw exact 720m city road network (respecting the Salim's Garage gap on x=0!)
	var road_col: Color = Color(0.54, 0.60, 0.68, 0.72)
	var ring_col: Color = Color(0.68, 0.74, 0.82, 0.85)
	for ax: float in ROAD_AXES:
		var is_ring: bool = absf(ax) >= 165.0
		var col: Color = ring_col if is_ring else road_col
		var lw: float = 3.2 if is_ring else 2.4
		if absf(ax) < 1.0:
			# Split Central Grand Avenue cleanly at Salim's Garage (-70..-18 is buildings/garage)
			var s1a: Vector2 = project_world_to_radar(Vector3(0.0, 0.0, -284.0), origin, cam_fwd, center, px_scale)
			var s1b: Vector2 = project_world_to_radar(Vector3(0.0, 0.0, -70.0), origin, cam_fwd, center, px_scale)
			_draw_clipped_line(s1a, s1b, center, r - 3.0, col, lw)
			var s2a: Vector2 = project_world_to_radar(Vector3(0.0, 0.0, -16.0), origin, cam_fwd, center, px_scale)
			var s2b: Vector2 = project_world_to_radar(Vector3(0.0, 0.0, 284.0), origin, cam_fwd, center, px_scale)
			_draw_clipped_line(s2a, s2b, center, r - 3.0, col, lw)
		else:
			var p1: Vector2 = project_world_to_radar(Vector3(ax, 0.0, -284.0), origin, cam_fwd, center, px_scale)
			var p2: Vector2 = project_world_to_radar(Vector3(ax, 0.0, 284.0), origin, cam_fwd, center, px_scale)
			_draw_clipped_line(p1, p2, center, r - 3.0, col, lw)
	for az: float in ROAD_AXES:
		var is_ring: bool = absf(az) >= 165.0
		var p1: Vector2 = project_world_to_radar(Vector3(-284.0, 0.0, az), origin, cam_fwd, center, px_scale)
		var p2: Vector2 = project_world_to_radar(Vector3(284.0, 0.0, az), origin, cam_fwd, center, px_scale)
		_draw_clipped_line(p1, p2, center, r - 3.0, ring_col if is_ring else road_col, 3.2 if is_ring else 2.4)

	# Salim's Garage emerald marker
	var gar_pt: Vector2 = project_world_to_radar(GARAGE_POS, origin, cam_fwd, center, px_scale)
	if gar_pt.distance_to(center) <= r - 6.0:
		draw_circle(gar_pt, 4.2, Color(0.24, 0.90, 0.56, 0.95))
		draw_arc(gar_pt, 6.2, 0.0, TAU, 16, Color(0.24, 0.90, 0.56, 0.55), 1.4)

	# Pedestrians
	if _pedestrian_manager != null and _pedestrian_manager.has_method("get_pedestrian_positions"):
		var peds: PackedVector3Array = _pedestrian_manager.call("get_pedestrian_positions") as PackedVector3Array
		for pp: Vector3 in peds:
			var pt: Vector2 = project_world_to_radar(pp, origin, cam_fwd, center, px_scale)
			if pt.distance_to(center) <= r - 5.0:
				draw_circle(pt, 1.9, Color(0.88, 0.92, 0.98, 0.55))

	# Live Vehicles & Flashing Red/Blue Police Cruisers
	var siren_red: bool = fmod(_pulse, 2.0) < 1.0
	if _traffic_manager != null and _traffic_manager.has_method("get_vehicle_blips"):
		var blips: Array = _traffic_manager.call("get_vehicle_blips") as Array
		for b: Variant in blips:
			var bd: Dictionary = b as Dictionary
			if bool(bd.get("is_driven", false)):
				continue
			var vp: Vector2 = project_world_to_radar(bd["pos"] as Vector3, origin, cam_fwd, center, px_scale)
			if vp.distance_to(center) > r - 5.0:
				continue
			var arch: String = String(bd.get("archetype", "hatch"))
			var pursuing: bool = bool(bd.get("is_pursuing", false))
			if arch == "police":
				var pcol: Color = Color(1.0, 0.24, 0.24) if siren_red else Color(0.24, 0.62, 1.0)
				draw_circle(vp, 4.2 if pursuing else 3.2, pcol)
				if pursuing:
					draw_arc(vp, 6.8, 0.0, TAU, 16, Color(pcol.r, pcol.g, pcol.b, 0.55), 1.6)
			else:
				draw_circle(vp, 2.5, Color(0.74, 0.85, 0.98, 0.85))

	# Golden Mission Objective Pin (clamped to radar edge when distant)
	if _has_mission_target:
		var mp: Vector2 = project_world_to_radar(_mission_target, origin, cam_fwd, center, px_scale)
		var clamped_mp: Vector2 = center + (mp - center).limit_length(r - 6.0)
		draw_circle(clamped_mp, 4.3, Color(1.0, 0.82, 0.20, 0.96))
		draw_arc(clamped_mp, 5.8 + sin(_pulse) * 1.5, 0.0, TAU, 18, Color(1.0, 0.88, 0.36, 0.72), 1.6)

	# Cyan Custom GPS Waypoint Pin + GPS Guide Line!
	if _has_custom_waypoint:
		var wp: Vector2 = project_world_to_radar(_custom_waypoint, origin, cam_fwd, center, px_scale)
		var clamped_wp: Vector2 = center + (wp - center).limit_length(r - 6.0)
		draw_line(center, clamped_wp, Color(0.20, 0.90, 1.0, 0.55), 2.0, true)
		draw_circle(clamped_wp, 4.6, Color(0.18, 0.92, 1.0, 0.98))
		draw_arc(clamped_wp, 6.4 + cos(_pulse) * 1.6, 0.0, TAU, 18, Color(0.30, 0.96, 1.0, 0.78), 1.6)

	# Exact Player/Vehicle Directional Arrow rotated to actor's true facing relative to camera!
	var rel_x: float = actor_fwd.dot(cam_right)
	var rel_y: float = -actor_fwd.dot(cam_fwd)
	var arrow_angle: float = atan2(rel_x, -rel_y)
	var ca: float = cos(arrow_angle)
	var sa: float = sin(arrow_angle)
	var raw_tri: Array[Vector2] = [
		Vector2(0.0, -8.5),
		Vector2(5.6, 5.8),
		Vector2(0.0, 2.6),
		Vector2(-5.6, 5.8),
	]
	var tri: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in raw_tri:
		tri.append(center + Vector2(pt.x * ca - pt.y * sa, pt.x * sa + pt.y * ca))
	draw_colored_polygon(tri, Color(0.98, 0.99, 1.0, 0.98))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color(0.06, 0.10, 0.16, 0.90), 1.3, true)

	# Exact North (0, -1) compass indicator on outer ring!
	var n_vec: Vector2 = Vector2(Vector2(0.0, -1.0).dot(cam_right), -Vector2(0.0, -1.0).dot(cam_fwd)).normalized()
	var n_pt: Vector2 = center + n_vec * (r - 1.0)
	draw_circle(n_pt, 5.6, Color(0.08, 0.12, 0.18, 0.96))
	draw_circle(n_pt, 2.4, Color(0.96, 0.34, 0.30, 0.98))

	# Outer rim bezel (flashes blue/red during Police Chase!)
	var rim_col: Color = Color(0.88, 0.93, 1.0, 0.45)
	if _wanted_stars > 0:
		rim_col = Color(1.0, 0.28, 0.28, 0.92) if siren_red else Color(0.24, 0.62, 1.0, 0.92)
	draw_arc(center, r, 0.0, TAU, 52, rim_col, 2.4, true)

	# Tiny expand-map affordance badge on bottom-right rim so player knows minimap is tappable!
	var exp_c: Vector2 = center + Vector2(r * 0.72, r * 0.72)
	draw_circle(exp_c, 9.5, Color(0.08, 0.13, 0.20, 0.92))
	draw_arc(exp_c, 9.5, 0.0, TAU, 18, Color(0.32, 0.84, 1.0, 0.75), 1.4, true)
	draw_line(exp_c + Vector2(-3.5, 3.5), exp_c + Vector2(3.5, -3.5), Color(0.92, 0.97, 1.0, 0.95), 1.6, true)
	draw_line(exp_c + Vector2(0.5, -3.5), exp_c + Vector2(3.5, -3.5), Color(0.92, 0.97, 1.0, 0.95), 1.5, true)
	draw_line(exp_c + Vector2(3.5, -3.5), exp_c + Vector2(3.5, -0.5), Color(0.92, 0.97, 1.0, 0.95), 1.5, true)

func _draw_world_rect(w_center: Vector3, w_size: Vector2, origin: Vector3, cam_fwd: Vector2, center: Vector2, px_scale: float, max_r: float, col: Color) -> void:
	var c_pt: Vector2 = project_world_to_radar(w_center, origin, cam_fwd, center, px_scale)
	if c_pt.distance_to(center) > max_r + maxf(w_size.x, w_size.y) * px_scale:
		return
	var hx: float = w_size.x * 0.5
	var hz: float = w_size.y * 0.5
	var pts: PackedVector2Array = PackedVector2Array([
		project_world_to_radar(Vector3(w_center.x - hx, 0.0, w_center.z - hz), origin, cam_fwd, center, px_scale),
		project_world_to_radar(Vector3(w_center.x + hx, 0.0, w_center.z - hz), origin, cam_fwd, center, px_scale),
		project_world_to_radar(Vector3(w_center.x + hx, 0.0, w_center.z + hz), origin, cam_fwd, center, px_scale),
		project_world_to_radar(Vector3(w_center.x - hx, 0.0, w_center.z + hz), origin, cam_fwd, center, px_scale),
	])
	for i: int in range(pts.size()):
		pts[i] = center + (pts[i] - center).limit_length(max_r)
	draw_colored_polygon(pts, col)

func _draw_clipped_line(a: Vector2, b: Vector2, c: Vector2, rad: float, col: Color, width: float) -> void:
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
