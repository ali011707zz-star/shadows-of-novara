class_name MinimapRadar
extends Control
## Mathematically exact rotating circular GTA-style GPS Minimap for the 2x2 km City of Novara.
## Reads the persistent city_manifest.json road & water graph directly so navigation and radar
## remain 100% accurate across all 2,048m x 2,048m even while distant chunks are unloaded!

const RADAR_RADIUS: float = 64.0
const WORLD_RANGE_M: float = 175.0
const GARAGE_POS: Vector3 = Vector3(0.0, 0.0, -21.0)
const MANIFEST_PATH: String = "res://src/world/data/city_manifest.json"

var _traffic_manager: Node3D = null
var _pedestrian_manager: Node3D = null
var _map_roads: Array = []
var _map_parks: Array = []
var _map_water: Array = []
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
	_load_manifest()
	if not EventBus.mission_updated.is_connected(_on_mission_updated):
		EventBus.mission_updated.connect(_on_mission_updated)
	if not EventBus.wanted_level_changed.is_connected(_on_wanted_changed):
		EventBus.wanted_level_changed.connect(_on_wanted_changed)
	if not EventBus.custom_waypoint_set.is_connected(_on_custom_waypoint_set):
		EventBus.custom_waypoint_set.connect(_on_custom_waypoint_set)
	if not EventBus.custom_waypoint_cleared.is_connected(_on_custom_waypoint_cleared):
		EventBus.custom_waypoint_cleared.connect(_on_custom_waypoint_cleared)

func _load_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		_map_roads = d.get("map_roads", []) as Array
		_map_parks = d.get("map_parks", []) as Array
		_map_water = d.get("map_water", []) as Array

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
	if _redraw_accum >= 0.04:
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
	var actor_fwd_3d: Vector3 = Vector3.FORWARD
	if actor != null and is_instance_valid(actor):
		if GameManager.is_driving():
			actor_fwd_3d = -actor.global_transform.basis.z
		else:
			var vr: Node3D = actor.get_node_or_null("VisualRoot") as Node3D
			actor_fwd_3d = -vr.global_transform.basis.z if vr != null else -actor.global_transform.basis.z
	var actor_fwd_2d: Vector2 = Vector2(actor_fwd_3d.x, actor_fwd_3d.z)
	actor_fwd_2d = actor_fwd_2d.normalized() if actor_fwd_2d.length_squared() > 0.0001 else Vector2(0.0, -1.0)

	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	var cam_fwd_2d: Vector2 = actor_fwd_2d
	if cam != null and is_instance_valid(cam):
		var cf3: Vector3 = -cam.global_transform.basis.z
		var cf2: Vector2 = Vector2(cf3.x, cf3.z)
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
	var siren_red: bool = fmod(_pulse, 2.0) < 1.0

	draw_circle(center, r, Color(0.08, 0.11, 0.15, 0.88))

	# Draw nearby real Berlin-derived parks & waterways
	var range_pad: float = WORLD_RANGE_M + 80.0
	for p_var: Variant in _map_parks:
		var p: Array = p_var as Array
		if absf(float(p[0]) - origin.x) < range_pad and absf(float(p[1]) - origin.z) < range_pad:
			_draw_world_rect(Vector3(float(p[0]), 0.0, float(p[1])), Vector2(float(p[2]), float(p[3])), origin, cam_fwd, center, px_scale, r - 4.0, Color(0.15, 0.38, 0.22, 0.55))

	for w_var: Variant in _map_water:
		var w: Array = w_var as Array
		var x1: float = float(w[0])
		var z1: float = float(w[1])
		var x2: float = float(w[2])
		var z2: float = float(w[3])
		if absf(x1 - origin.x) < range_pad and absf(z1 - origin.z) < range_pad:
			var a: Vector2 = project_world_to_radar(Vector3(x1, 0.0, z1), origin, cam_fwd, center, px_scale)
			var b: Vector2 = project_world_to_radar(Vector3(x2, 0.0, z2), origin, cam_fwd, center, px_scale)
			_draw_clipped_line(a, b, center, r - 4.0, Color(0.14, 0.48, 0.68, 0.72), 6.0)

	# Draw nearby 2x2 km Novara road polylines
	for r_var: Variant in _map_roads:
		var rd: Array = r_var as Array
		var x1: float = float(rd[0])
		var z1: float = float(rd[1])
		var x2: float = float(rd[2])
		var z2: float = float(rd[3])
		if maxf(absf(0.5 * (x1 + x2) - origin.x), absf(0.5 * (z1 + z2) - origin.z)) > range_pad:
			continue
		var a: Vector2 = project_world_to_radar(Vector3(x1, 0.0, z1), origin, cam_fwd, center, px_scale)
		var b: Vector2 = project_world_to_radar(Vector3(x2, 0.0, z2), origin, cam_fwd, center, px_scale)
		var rkind: String = String(rd[5])
		var lw: float = 3.2 if (rkind == "highway" or rkind == "primary") else 1.8
		var rcol: Color = Color(0.52, 0.58, 0.66, 0.85) if lw > 2.5 else Color(0.36, 0.42, 0.50, 0.70)
		_draw_clipped_line(a, b, center, r - 4.0, rcol, lw)

	# Salim's Garage Green Hub Marker
	var g_pt: Vector2 = project_world_to_radar(GARAGE_POS, origin, cam_fwd, center, px_scale)
	if g_pt.distance_to(center) <= r - 7.0:
		draw_circle(g_pt, 4.2, Color(0.24, 0.92, 0.56, 0.96))

	# Live Vehicles
	if _traffic_manager != null and _traffic_manager.has_method("get_vehicle_blips"):
		var blips: Array = _traffic_manager.call("get_vehicle_blips") as Array
		for b_var: Variant in blips:
			var bd: Dictionary = b_var as Dictionary
			if bool(bd.get("driven", false)):
				continue
			var vp: Vector2 = project_world_to_radar(bd["pos"] as Vector3, origin, cam_fwd, center, px_scale)
			if vp.distance_to(center) > r - 6.0:
				continue
			var arch: String = String(bd.get("archetype", "hatch"))
			var col: Color = Color(0.28, 0.66, 1.0) if arch == "police" else Color(0.84, 0.88, 0.94, 0.78)
			draw_circle(vp, 3.0 if arch == "police" else 2.2, col)

	# Mission Objective (Gold) & Custom Waypoint (Cyan)
	if _has_mission_target:
		var mp: Vector2 = project_world_to_radar(_mission_target, origin, cam_fwd, center, px_scale)
		var clamped_m: Vector2 = center + (mp - center).limit_length(r - 7.0)
		draw_circle(clamped_m, 4.6, Color(1.0, 0.82, 0.18, 0.98))
		draw_arc(clamped_m, 7.0 + sin(_pulse) * 1.4, 0.0, TAU, 16, Color(1.0, 0.88, 0.32, 0.75), 1.5, true)

	if _has_custom_waypoint:
		var wp: Vector2 = project_world_to_radar(_custom_waypoint, origin, cam_fwd, center, px_scale)
		var clamped_w: Vector2 = center + (wp - center).limit_length(r - 7.0)
		draw_line(center, clamped_w, Color(0.22, 0.92, 1.0, 0.55), 1.8, true)
		draw_circle(clamped_w, 4.6, Color(0.22, 0.94, 1.0, 0.98))

	# Exact Player Heading Arrow relative to Camera!
	var rel_x: float = actor_fwd.dot(cam_right)
	var rel_y: float = -actor_fwd.dot(cam_fwd)
	var arrow_ang: float = atan2(rel_x, -rel_y)
	var ca: float = cos(arrow_ang)
	var sa: float = sin(arrow_ang)
	var arrow: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in [Vector2(0.0, -8.5), Vector2(5.8, 6.5), Vector2(0.0, 3.0), Vector2(-5.8, 6.5)]:
		arrow.append(center + Vector2(pt.x * ca - pt.y * sa, pt.x * sa + pt.y * ca))
	draw_colored_polygon(arrow, Color(1.0, 1.0, 1.0, 0.98))
	draw_polyline(arrow, Color(0.06, 0.10, 0.16, 0.90), 1.3, true)

	# North Compass Indicator
	var n_vec: Vector2 = Vector2(Vector2(0.0, -1.0).dot(cam_right), -Vector2(0.0, -1.0).dot(cam_fwd)).normalized()
	var n_pt: Vector2 = center + n_vec * (r - 1.0)
	draw_circle(n_pt, 5.6, Color(0.08, 0.12, 0.18, 0.96))
	draw_circle(n_pt, 2.4, Color(0.96, 0.34, 0.30, 0.98))

	# Outer Bezel
	var rim_col: Color = Color(0.88, 0.93, 1.0, 0.45)
	if _wanted_stars > 0:
		rim_col = Color(1.0, 0.28, 0.28, 0.92) if siren_red else Color(0.24, 0.62, 1.0, 0.92)
	draw_arc(center, r, 0.0, TAU, 52, rim_col, 2.4, true)

	# Expand-Map Badge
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
	var inside_any: bool = false
	for i: int in range(pts.size()):
		if pts[i].distance_to(center) < max_r - 1.0:
			inside_any = true
		pts[i] = center + (pts[i] - center).limit_length(max_r)
	if not inside_any:
		return
	if Geometry2D.triangulate_polygon(pts).size() >= 3:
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
