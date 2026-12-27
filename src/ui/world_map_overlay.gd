class_name WorldMapOverlay
extends Control
## Full-screen Interactive City Map for the 720m x 720m City of Novara.
## Tap anywhere on the map to drop a Custom GPS Waypoint, or select any District Landmark,
## then tap "انتقال سريع" (Fast Travel) to jump there immediately or close to navigate by GPS!

const ARABIC_FONT: FontFile = preload("res://src/assets/fonts/IBMPlexSansArabic-SemiBold.ttf")
const WORLD_HALF: float = 355.0
const ROAD_AXES: Array[float] = [-280.0, -170.0, -70.0, 0.0, 70.0, 170.0, 280.0]

const LANDMARKS: Array = [
	{"name": "مرآب سليم", "pos": Vector3(0.0, 0.2, -10.0), "col": Color(0.24, 0.90, 0.56)},
	{"name": "الأبراج المالية", "pos": Vector3(0.0, 0.2, -104.0), "col": Color(0.55, 0.78, 1.0)},
	{"name": "الحديقة الكبرى", "pos": Vector3(70.0, 0.2, -32.0), "col": Color(0.32, 0.88, 0.45)},
	{"name": "الحي السكني", "pos": Vector3(-70.0, 0.2, 0.0), "col": Color(0.95, 0.80, 0.54)},
	{"name": "الميناء الصناعي", "pos": Vector3(0.0, 0.2, 108.0), "col": Color(0.88, 0.62, 0.36)},
	{"name": "الكورنيش البحري", "pos": Vector3(0.0, 0.2, 276.0), "col": Color(0.20, 0.84, 0.96)},
	{"name": "الملعب الرياضي", "pos": Vector3(-170.0, 0.2, -225.0), "col": Color(0.42, 0.92, 0.55)},
]

var _traffic_manager: Node3D = null
var _map_canvas: Control = null
var _status_lbl: Label = null
var _fast_travel_btn: Button = null
var _clear_btn: Button = null
var _mission_target: Vector3 = Vector3.ZERO
var _has_mission_target: bool = false
var _selected_pos: Vector3 = Vector3.ZERO
var _has_selected: bool = false

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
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
	var clamped: Vector3 = Vector3(clampf(world_pos.x, -335.0, 335.0), 0.2, clampf(world_pos.z, -335.0, 285.0))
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
	# Dim backdrop
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.08, 0.86)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)

	var root_hb: HBoxContainer = HBoxContainer.new()
	root_hb.add_theme_constant_override("separation", 16)
	margin.add_child(root_hb)

	# Left/Main Interactive Square City Map Canvas
	var map_frame: PanelContainer = PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.12, 0.96), Color(0.45, 0.65, 0.85, 0.45), 14))
	root_hb.add_child(map_frame)

	_map_canvas = Control.new()
	_map_canvas.name = "InteractiveMapCanvas"
	_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_canvas.draw.connect(_on_draw_map)
	_map_canvas.gui_input.connect(_on_map_gui_input)
	map_frame.add_child(_map_canvas)

	# Right Side Panel: Header, Quick District Jumps, Selected Coordinates & Action Buttons
	var side: PanelContainer = PanelContainer.new()
	side.custom_minimum_size = Vector2(238.0, 0.0)
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.12, 0.95), Color(0.85, 0.92, 1.0, 0.22), 14))
	root_hb.add_child(side)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	side.add_child(vb)

	var title_lbl: Label = Label.new()
	title_lbl.text = "خريطة مدينة نوفارا (720م)"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", ARABIC_FONT)
	title_lbl.add_theme_font_size_override("font_size", 16)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36))
	vb.add_child(title_lbl)

	_status_lbl = Label.new()
	_status_lbl.text = "اضغط على أي مكان لتحديد الوجهة"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_override("font", ARABIC_FONT)
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0, 0.88))
	vb.add_child(_status_lbl)

	# Quick Landmark Buttons
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var lm_list: VBoxContainer = VBoxContainer.new()
	lm_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lm_list.add_theme_constant_override("separation", 5)
	scroll.add_child(lm_list)

	for lm: Dictionary in LANDMARKS:
		var btn: Button = Button.new()
		btn.text = String(lm["name"])
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", ARABIC_FONT)
		btn.add_theme_font_size_override("font_size", 13)
		btn.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
		btn.add_theme_stylebox_override("normal", _make_style(Color(0.09, 0.13, 0.19, 0.92), (lm["col"] as Color) * Color(1, 1, 1, 0.55), 8))
		btn.add_theme_stylebox_override("pressed", _make_style(Color(0.16, 0.24, 0.34, 0.98), lm["col"] as Color, 8))
		var target_p: Vector3 = lm["pos"] as Vector3
		btn.pressed.connect(func() -> void: select_world_point(target_p))
		lm_list.add_child(btn)

	# Primary Fast Travel Action Button
	_fast_travel_btn = Button.new()
	_fast_travel_btn.name = "FastTravelButton"
	_fast_travel_btn.text = "انتقال سريع للموقع المحدد"
	_fast_travel_btn.focus_mode = Control.FOCUS_NONE
	_fast_travel_btn.disabled = true
	_fast_travel_btn.add_theme_font_override("font", ARABIC_FONT)
	_fast_travel_btn.add_theme_font_size_override("font_size", 14)
	_fast_travel_btn.add_theme_color_override("font_color", Color(0.04, 0.10, 0.12))
	_fast_travel_btn.add_theme_stylebox_override("normal", _make_style(Color(0.22, 0.88, 0.98), Color(0.65, 0.98, 1.0), 10))
	_fast_travel_btn.add_theme_stylebox_override("disabled", _make_style(Color(0.14, 0.18, 0.24, 0.7), Color(0.35, 0.42, 0.52, 0.4), 10))
	_fast_travel_btn.pressed.connect(trigger_fast_travel)
	vb.add_child(_fast_travel_btn)

	var bot_row: HBoxContainer = HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 6)
	vb.add_child(bot_row)

	_clear_btn = Button.new()
	_clear_btn.text = "مسح العلامة"
	_clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clear_btn.focus_mode = Control.FOCUS_NONE
	_clear_btn.add_theme_font_override("font", ARABIC_FONT)
	_clear_btn.add_theme_font_size_override("font_size", 12)
	_clear_btn.add_theme_stylebox_override("normal", _make_style(Color(0.14, 0.16, 0.22), Color(0.55, 0.62, 0.72, 0.4), 8))
	_clear_btn.pressed.connect(func() -> void: EventBus.custom_waypoint_cleared.emit())
	bot_row.add_child(_clear_btn)

	var close_btn: Button = Button.new()
	close_btn.name = "CloseMapButton"
	close_btn.text = "إغلاق ✕"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_override("font", ARABIC_FONT)
	close_btn.add_theme_font_size_override("font_size", 13)
	close_btn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.86))
	close_btn.add_theme_stylebox_override("normal", _make_style(Color(0.42, 0.14, 0.16), Color(1.0, 0.42, 0.42, 0.65), 8))
	close_btn.pressed.connect(close_map)
	bot_row.add_child(close_btn)

func _sync_buttons() -> void:
	if _fast_travel_btn != null:
		_fast_travel_btn.disabled = not _has_selected
	if _clear_btn != null:
		_clear_btn.disabled = not _has_selected
	if _status_lbl != null:
		if _has_selected:
			var actor: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
			var dist_m: int = 0
			if actor != null and is_instance_valid(actor):
				dist_m = int(round(Vector2(actor.global_position.x - _selected_pos.x, actor.global_position.z - _selected_pos.z).length()))
			_status_lbl.text = "تم تحديد الوجهة — المسافة: %d متر" % dist_m
		else:
			_status_lbl.text = "اضغط على أي مكان في الخريطة لتحديد الوجهة"

func _get_map_rect() -> Rect2:
	var s: Vector2 = _map_canvas.size
	var side_len: float = maxf(minf(s.x, s.y) - 16.0, 40.0)
	var top_left: Vector2 = (s - Vector2(side_len, side_len)) * 0.5
	return Rect2(top_left, Vector2(side_len, side_len))

func _world_to_canvas(wp: Vector3, rect: Rect2) -> Vector2:
	var u: float = (wp.x + WORLD_HALF) / (WORLD_HALF * 2.0)
	var v: float = (wp.z + WORLD_HALF) / (WORLD_HALF * 2.0)
	return rect.position + Vector2(u * rect.size.x, v * rect.size.y)

func _canvas_to_world(cp: Vector2, rect: Rect2) -> Vector3:
	var u: float = clampf((cp.x - rect.position.x) / maxf(rect.size.x, 1.0), 0.03, 0.97)
	var v: float = clampf((cp.y - rect.position.y) / maxf(rect.size.y, 1.0), 0.03, 0.90)
	var wx: float = u * (WORLD_HALF * 2.0) - WORLD_HALF
	var wz: float = v * (WORLD_HALF * 2.0) - WORLD_HALF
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
	# Base city landmass
	_map_canvas.draw_rect(rect, Color(0.11, 0.14, 0.19, 1.0), true)

	# District Zones (North=Up, East=Right, South=Down, West=Left)
	_draw_zone(rect, Vector2(-120, -120), Vector2(240, 100), Color(0.16, 0.22, 0.32, 0.9)) # Downtown North
	_draw_zone(rect, Vector2(76, -64), Vector2(88, 128), Color(0.14, 0.36, 0.22, 0.9))    # East Central Park
	_draw_zone(rect, Vector2(-262, -262), Vector2(74, 74), Color(0.16, 0.40, 0.24, 0.9))  # NW Stadium
	_draw_zone(rect, Vector2(-345, 290), Vector2(690, 65), Color(0.10, 0.38, 0.56, 0.95)) # Far South Sea

	# 720m Road Grid
	for ax: float in ROAD_AXES:
		var lw: float = 3.5 if absf(ax) >= 165.0 else 2.2
		var col: Color = Color(0.56, 0.62, 0.70) if absf(ax) >= 165.0 else Color(0.42, 0.48, 0.56)
		if absf(ax) < 1.0:
			_map_canvas.draw_line(_world_to_canvas(Vector3(0, 0, -284), rect), _world_to_canvas(Vector3(0, 0, -70), rect), col, lw)
			_map_canvas.draw_line(_world_to_canvas(Vector3(0, 0, -16), rect), _world_to_canvas(Vector3(0, 0, 284), rect), col, lw)
		else:
			_map_canvas.draw_line(_world_to_canvas(Vector3(ax, 0, -284), rect), _world_to_canvas(Vector3(ax, 0, 284), rect), col, lw)
	for az: float in ROAD_AXES:
		var lw: float = 3.5 if absf(az) >= 165.0 else 2.2
		var col: Color = Color(0.56, 0.62, 0.70) if absf(az) >= 165.0 else Color(0.42, 0.48, 0.56)
		_map_canvas.draw_line(_world_to_canvas(Vector3(-284, 0, az), rect), _world_to_canvas(Vector3(284, 0, az), rect), col, lw)

	# District Landmarks
	for lm: Dictionary in LANDMARKS:
		var p: Vector2 = _world_to_canvas(lm["pos"] as Vector3, rect)
		_map_canvas.draw_circle(p, 4.5, lm["col"] as Color)

	# Live Vehicles
	if _traffic_manager != null and _traffic_manager.has_method("get_vehicle_blips"):
		var blips: Array = _traffic_manager.call("get_vehicle_blips") as Array
		for b: Variant in blips:
			var bd: Dictionary = b as Dictionary
			var p: Vector2 = _world_to_canvas(bd["pos"] as Vector3, rect)
			var arch: String = String(bd.get("archetype", "hatch"))
			_map_canvas.draw_circle(p, 3.2 if arch == "police" else 2.4, Color(0.32, 0.66, 1.0) if arch == "police" else Color(0.82, 0.88, 0.96, 0.8))

	# Mission Objective Pin (Gold)
	if _has_mission_target:
		var mp: Vector2 = _world_to_canvas(_mission_target, rect)
		_map_canvas.draw_circle(mp, 6.0, Color(1.0, 0.82, 0.18))
		_map_canvas.draw_arc(mp, 9.5, 0.0, TAU, 20, Color(1.0, 0.90, 0.36, 0.8), 1.8)

	# Selected Custom GPS Waypoint Pin (Cyan)
	if _has_selected:
		var sp: Vector2 = _world_to_canvas(_selected_pos, rect)
		_map_canvas.draw_circle(sp, 6.5, Color(0.18, 0.92, 1.0))
		_map_canvas.draw_arc(sp, 11.0, 0.0, TAU, 22, Color(0.30, 0.96, 1.0, 0.85), 2.0)

	# Exact Player Position & World-Heading Arrow (North = Up!)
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
		for pt: Vector2 in [Vector2(0, -10), Vector2(6.5, 7), Vector2(0, 3), Vector2(-6.5, 7)]:
			tri.append(ap + Vector2(pt.x * ca - pt.y * sa, pt.x * sa + pt.y * ca))
		_map_canvas.draw_colored_polygon(tri, Color(1.0, 1.0, 1.0))
		if _has_selected:
			_map_canvas.draw_line(ap, _world_to_canvas(_selected_pos, rect), Color(0.22, 0.92, 1.0, 0.65), 2.0, true)

	_map_canvas.draw_rect(rect, Color(0.75, 0.86, 1.0, 0.35), false, 1.5)

func _draw_zone(rect: Rect2, w_min: Vector2, w_size: Vector2, col: Color) -> void:
	var p1: Vector2 = _world_to_canvas(Vector3(w_min.x, 0.0, w_min.y), rect)
	var p2: Vector2 = _world_to_canvas(Vector3(w_min.x + w_size.x, 0.0, w_min.y + w_size.y), rect)
	_map_canvas.draw_rect(Rect2(p1, p2 - p1), col, true)
