class_name WorldMapOverlay
extends Control
## Full-screen Interactive 2x2 km City Map for the 8-District City of Novara.
## Renders the full Berlin-inspired Novara road network, waterways, parks, and landmarks directly
## from city_manifest.json even when distant chunks are unloaded!
## Supports tapping any location to drop a GPS waypoint and Fast Travel with chunk-preload safety.

const ARABIC_FONT: FontFile = preload("res://src/assets/fonts/IBMPlexSansArabic-SemiBold.ttf")
const MANIFEST_PATH: String = "res://src/world/data/city_manifest.json"
var _world_half: float = 2048.0
var _grid_dim: int = 16
var _biome_zones: Array = []

var _traffic_manager: Node3D = null
var _map_canvas: Control = null
var _status_lbl: Label = null
var _fast_travel_btn: Button = null
var _clear_btn: Button = null
var _mission_target: Vector3 = Vector3.ZERO
var _has_mission_target: bool = false
var _selected_pos: Vector3 = Vector3.ZERO
var _has_selected: bool = false

var _map_roads: Array = []
var _map_parks: Array = []
var _map_water: Array = []
var _landmarks: Array = []

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_manifest()
	_build_ui()
	EventBus.map_toggle_requested.connect(toggle_map)
	EventBus.mission_updated.connect(func(_t: String, _o: String, pos: Vector3, has_t: bool) -> void:
		_mission_target = pos
		_has_mission_target = has_t
	)
	EventBus.custom_waypoint_set.connect(func(pos: Vector3) -> void:
		_selected_pos = pos
		_has_selected = true
		_sync_buttons()
	)
	EventBus.custom_waypoint_cleared.connect(func() -> void:
		_has_selected = false
		_sync_buttons()
	)

func _load_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		_map_roads = d.get("map_roads", []) as Array
		_map_parks = d.get("map_parks", []) as Array
		_map_water = d.get("map_water", []) as Array
		_landmarks = d.get("landmarks", []) as Array
		_biome_zones = d.get("biome_zones", []) as Array
		_world_half = float(d.get("half_world", 2048.0))
		_grid_dim = int(d.get("grid_dim", 16))

func bind_traffic_manager(tm: Node3D) -> void:
	_traffic_manager = tm

func toggle_map() -> void:
	visible = not visible
	if visible:
		_sync_buttons()
		if _map_canvas != null:
			_map_canvas.queue_redraw()

func open_map() -> void:
	visible = true
	_sync_buttons()
	if _map_canvas != null:
		_map_canvas.queue_redraw()

func close_map() -> void:
	visible = false

func select_world_point(world_pos: Vector3) -> void:
	var clamped: Vector3 = Vector3(clampf(world_pos.x, -(_world_half - 80.0), _world_half - 80.0), 0.2, clampf(world_pos.z, -(_world_half - 80.0), _world_half - 80.0))
	_selected_pos = clamped
	_has_selected = true
	EventBus.custom_waypoint_set.emit(clamped)
	_sync_buttons()
	if _map_canvas != null:
		_map_canvas.queue_redraw()

func trigger_fast_travel() -> void:
	if not _has_selected:
		return
	var dest: Vector3 = _selected_pos
	close_map()
	EventBus.fast_travel_requested.emit(dest)

func _make_style(bg: Color, border: Color, rad: int = 10) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb

func _build_ui() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.08, 0.84)
	add_child(dim)

	var frame: PanelContainer = PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 26.0
	frame.offset_top = 18.0
	frame.offset_right = -26.0
	frame.offset_bottom = -18.0
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.14, 0.96), Color(0.32, 0.78, 1.0, 0.48), 14))
	add_child(frame)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	frame.add_child(root_vb)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root_vb.add_child(header)

	var close_btn: Button = Button.new()
	close_btn.text = "✕ إغلاق"
	close_btn.add_theme_font_override("font", ARABIC_FONT)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.add_theme_stylebox_override("normal", _make_style(Color(0.24, 0.10, 0.12, 0.9), Color(1.0, 0.36, 0.36, 0.6), 9))
	close_btn.pressed.connect(close_map)
	header.add_child(close_btn)

	var title_lbl: Label = Label.new()
	title_lbl.text = "خريطة مدينة نوفارا الكبرى (2×2 كم — 8 مناطق)"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", ARABIC_FONT)
	title_lbl.add_theme_font_size_override("font_size", 16)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	header.add_child(title_lbl)

	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root_vb.add_child(body)

	_map_canvas = Control.new()
	_map_canvas.name = "MapCanvas"
	_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_canvas.draw.connect(_on_draw_map)
	_map_canvas.gui_input.connect(_on_map_gui_input)
	body.add_child(_map_canvas)

	# Side quick-landmark panel
	var side_scroll: ScrollContainer = ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(185.0, 0.0)
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(side_scroll)

	var side_vb: VBoxContainer = VBoxContainer.new()
	side_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_vb.add_theme_constant_override("separation", 5)
	side_scroll.add_child(side_vb)

	for lm_var: Variant in _landmarks:
		var lm: Dictionary = lm_var as Dictionary
		var pos_arr: Array = lm.get("pos", [0.0, 0.0]) as Array
		var wp: Vector3 = Vector3(float(pos_arr[0]), 0.2, float(pos_arr[1]))
		var b: Button = Button.new()
		b.text = String(lm.get("name_ar", "معلم"))
		b.add_theme_font_override("font", ARABIC_FONT)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.15, 0.22, 0.9), Color(0.32, 0.68, 0.92, 0.45), 8))
		b.pressed.connect(func() -> void: select_world_point(wp))
		side_vb.add_child(b)

	# Bottom status & Fast Travel bar
	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	root_vb.add_child(footer)

	_status_lbl = Label.new()
	_status_lbl.text = "اضغط على أي مكان بالخريطة لتحديد وجهة GPS أو الانتقال السريع"
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.add_theme_font_override("font", ARABIC_FONT)
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	footer.add_child(_status_lbl)

	_clear_btn = Button.new()
	_clear_btn.text = "إزالة العلامة"
	_clear_btn.disabled = true
	_clear_btn.add_theme_font_override("font", ARABIC_FONT)
	_clear_btn.add_theme_font_size_override("font_size", 13)
	_clear_btn.add_theme_stylebox_override("normal", _make_style(Color(0.16, 0.18, 0.24, 0.9), Color(0.6, 0.7, 0.85, 0.4), 9))
	_clear_btn.pressed.connect(func() -> void: EventBus.custom_waypoint_cleared.emit())
	footer.add_child(_clear_btn)

	_fast_travel_btn = Button.new()
	_fast_travel_btn.text = "⚡ انتقال سريع"
	_fast_travel_btn.disabled = true
	_fast_travel_btn.add_theme_font_override("font", ARABIC_FONT)
	_fast_travel_btn.add_theme_font_size_override("font_size", 14)
	_fast_travel_btn.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.46, 0.62, 0.96), Color(0.32, 0.92, 1.0, 0.85), 9))
	_fast_travel_btn.pressed.connect(trigger_fast_travel)
	footer.add_child(_fast_travel_btn)

func _sync_buttons() -> void:
	if _fast_travel_btn != null:
		_fast_travel_btn.disabled = not _has_selected
	if _clear_btn != null:
		_clear_btn.disabled = not _has_selected
	if _status_lbl != null:
		if _has_selected:
			_status_lbl.text = "الوجهة المحددة: (%.0f , %.0f) — اضغط انتقال سريع أو أغلق الخريطة لمتابعة السهم" % [_selected_pos.x, _selected_pos.z]
		else:
			_status_lbl.text = "اضغط على أي مكان بالخريطة لتحديد وجهة GPS أو الانتقال السريع"

func _get_map_rect() -> Rect2:
	var sz: Vector2 = _map_canvas.size
	var side: float = maxf(minf(sz.x, sz.y) - 12.0, 100.0)
	return Rect2((sz - Vector2(side, side)) * 0.5, Vector2(side, side))

func _world_to_canvas(wp: Vector3, rect: Rect2) -> Vector2:
	var u: float = (wp.x + _world_half) / (_world_half * 2.0)
	var v: float = (wp.z + _world_half) / (_world_half * 2.0)
	return rect.position + Vector2(u * rect.size.x, v * rect.size.y)

func _canvas_to_world(cp: Vector2, rect: Rect2) -> Vector3:
	var u: float = clampf((cp.x - rect.position.x) / maxf(rect.size.x, 1.0), 0.04, 0.96)
	var v: float = clampf((cp.y - rect.position.y) / maxf(rect.size.y, 1.0), 0.04, 0.96)
	var wx: float = u * (_world_half * 2.0) - _world_half
	var wz: float = v * (_world_half * 2.0) - _world_half
	return Vector3(wx, 0.2, wz)

func _on_map_gui_input(event: InputEvent) -> void:
	var tap_pos: Vector2 = Vector2.ZERO
	var tapped: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			tap_pos = mb.position
			tapped = true
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			tap_pos = st.position
			tapped = true
	if tapped:
		var rect: Rect2 = _get_map_rect()
		if rect.has_point(tap_pos):
			select_world_point(_canvas_to_world(tap_pos, rect))

func _process(_delta: float) -> void:
	if visible and _map_canvas != null:
		_map_canvas.queue_redraw()

func _on_draw_map() -> void:
	var rect: Rect2 = _get_map_rect()
	_map_canvas.draw_rect(rect, Color(0.10, 0.13, 0.18, 1.0), true)

	# 8x8 Chunk subtle grid lines so player feels the vast 2x2 km scale
	for i: int in range(1, _grid_dim):
		var frac: float = float(i) / float(_grid_dim)
		_map_canvas.draw_line(rect.position + Vector2(rect.size.x * frac, 0.0), rect.position + Vector2(rect.size.x * frac, rect.size.y), Color(1.0, 1.0, 1.0, 0.05), 1.0)
		_map_canvas.draw_line(rect.position + Vector2(0.0, rect.size.y * frac), rect.position + Vector2(rect.size.x, rect.size.y * frac), Color(1.0, 1.0, 1.0, 0.05), 1.0)

	# Parks
	for p_var: Variant in _map_parks:
		var p: Array = p_var as Array
		_draw_zone(rect, Vector2(float(p[0]) - float(p[2]) * 0.5, float(p[1]) - float(p[3]) * 0.5), Vector2(float(p[2]), float(p[3])), Color(0.16, 0.42, 0.24, 0.85))

	# Biome Zones (Golden Desert, Riviera Beach, Airport Tarmac, Race Circuit, Stunt Plaza)
	for bz_var: Variant in _biome_zones:
		var bz: Array = bz_var as Array
		var kind: String = String(bz[4])
		var bcol: Color = Color(0.42, 0.36, 0.24, 0.55) if kind == "desert_sand" else (Color(0.68, 0.58, 0.34, 0.65) if kind == "beach_sand" else (Color(0.24, 0.26, 0.30, 0.72) if kind == "airport_apron" else Color(0.18, 0.36, 0.22, 0.62)))
		_draw_zone(rect, Vector2(float(bz[0]) - float(bz[2]) * 0.5, float(bz[1]) - float(bz[3]) * 0.5), Vector2(float(bz[2]), float(bz[3])), bcol)
	# Waterways, Bay Channel & Southern Ocean
	for w_var: Variant in _map_water:
		var w: Array = w_var as Array
		if w.size() >= 5 and float(w[4]) == 0.0 and float(w[2]) >= 100.0:
			_draw_zone(rect, Vector2(float(w[0]) - float(w[2]) * 0.5, float(w[1]) - float(w[3]) * 0.5), Vector2(float(w[2]), float(w[3])), Color(0.08, 0.42, 0.62, 0.92))
		else:
			var a: Vector2 = _world_to_canvas(Vector3(float(w[0]), 0.0, float(w[1])), rect)
			var b: Vector2 = _world_to_canvas(Vector3(float(w[2]), 0.0, float(w[3])), rect)
			_map_canvas.draw_line(a, b, Color(0.12, 0.48, 0.68, 0.90), 5.0, true)

	# Real 2x2 km Berlin-derived Novara Road Network
	for r_var: Variant in _map_roads:
		var rd: Array = r_var as Array
		var a: Vector2 = _world_to_canvas(Vector3(float(rd[0]), 0.0, float(rd[1])), rect)
		var b: Vector2 = _world_to_canvas(Vector3(float(rd[2]), 0.0, float(rd[3])), rect)
		var rkind: String = String(rd[5])
		var lw: float = 2.6 if (rkind == "highway" or rkind == "primary") else 1.2
		var col: Color = Color(0.62, 0.68, 0.78, 0.90) if lw > 2.0 else Color(0.42, 0.48, 0.58, 0.65)
		_map_canvas.draw_line(a, b, col, lw, true)

	# Landmarks
	for lm_var: Variant in _landmarks:
		var lm: Dictionary = lm_var as Dictionary
		var pos_arr: Array = lm.get("pos", [0.0, 0.0]) as Array
		var p: Vector2 = _world_to_canvas(Vector3(float(pos_arr[0]), 0.0, float(pos_arr[1])), rect)
		_map_canvas.draw_circle(p, 4.2, Color(0.28, 0.90, 0.62))

	# Live Vehicles
	if _traffic_manager != null and _traffic_manager.has_method("get_vehicle_blips"):
		var blips: Array = _traffic_manager.call("get_vehicle_blips") as Array
		for b_var: Variant in blips:
			var bd: Dictionary = b_var as Dictionary
			var p: Vector2 = _world_to_canvas(bd["pos"] as Vector3, rect)
			var arch: String = String(bd.get("archetype", "hatch"))
			_map_canvas.draw_circle(p, 3.0 if arch == "police" else 2.2, Color(0.32, 0.66, 1.0) if arch == "police" else Color(0.84, 0.90, 0.98, 0.8))

	if _has_mission_target:
		var mp: Vector2 = _world_to_canvas(_mission_target, rect)
		_map_canvas.draw_circle(mp, 5.8, Color(1.0, 0.82, 0.18))
		_map_canvas.draw_arc(mp, 9.2, 0.0, TAU, 20, Color(1.0, 0.90, 0.36, 0.8), 1.8)

	if _has_selected:
		var sp: Vector2 = _world_to_canvas(_selected_pos, rect)
		_map_canvas.draw_circle(sp, 6.2, Color(0.18, 0.92, 1.0))
		_map_canvas.draw_arc(sp, 10.5, 0.0, TAU, 22, Color(0.30, 0.96, 1.0, 0.85), 2.0)

	var actor: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	if actor != null and is_instance_valid(actor):
		var ap: Vector2 = _world_to_canvas(actor.global_position, rect)
		var fwd3: Vector3 = -actor.global_transform.basis.z
		if not GameManager.is_driving():
			var vr: Node3D = actor.get_node_or_null("VisualRoot") as Node3D
			if vr != null:
				fwd3 = -vr.global_transform.basis.z
		var f2: Vector2 = Vector2(fwd3.x, fwd3.z).normalized() if Vector2(fwd3.x, fwd3.z).length_squared() > 0.0001 else Vector2(0.0, -1.0)
		var ang: float = atan2(f2.x, -f2.y)
		var ca: float = cos(ang)
		var sa: float = sin(ang)
		var tri: PackedVector2Array = PackedVector2Array()
		for pt: Vector2 in [Vector2(0, -9), Vector2(6, 6), Vector2(0, 2.5), Vector2(-6, 6)]:
			tri.append(ap + Vector2(pt.x * ca - pt.y * sa, pt.x * sa + pt.y * ca))
		_map_canvas.draw_colored_polygon(tri, Color(1.0, 1.0, 1.0))
		if _has_selected:
			_map_canvas.draw_line(ap, _world_to_canvas(_selected_pos, rect), Color(0.22, 0.92, 1.0, 0.65), 2.0, true)

	_map_canvas.draw_rect(rect, Color(0.75, 0.86, 1.0, 0.35), false, 1.5)

func _draw_zone(rect: Rect2, w_min: Vector2, w_size: Vector2, col: Color) -> void:
	var p1: Vector2 = _world_to_canvas(Vector3(w_min.x, 0.0, w_min.y), rect)
	var p2: Vector2 = _world_to_canvas(Vector3(w_min.x + w_size.x, 0.0, w_min.y + w_size.y), rect)
	_map_canvas.draw_rect(Rect2(p1, p2 - p1), col, true)
