class_name DebugPerfHUD
extends PanelContainer
## Toggleable Android Performance Diagnostics & Graphics Quality Overlay (Low / Medium / High).
## Displays FPS, Draw Calls, Visible Objects, Loaded Chunks, Active Vehicles, Active Citizens,
## Current District, and Static Memory usage. Hidden by default to keep gameplay UI uncluttered.

const ARABIC_FONT: FontFile = preload("res://src/assets/fonts/IBMPlexSansArabic-SemiBold.ttf")

var _streamer: WorldStreamer = null
var _traffic: TrafficManager = null
var _peds: PedestrianManager = null
var _gfx: GraphicsSettings = null

var _metrics_lbl: Label = null
var _preset_btns: Dictionary = {}
var _refresh_accum: float = 0.0

func _ready() -> void:
	name = "DebugPerfHUD"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -286.0
	offset_top = 86.0
	offset_right = -10.0
	offset_bottom = 294.0

	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.10, 0.86)
	sb.border_color = Color(0.32, 0.78, 1.0, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(11)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	add_theme_stylebox_override("panel", sb)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	var title: Label = Label.new()
	title.text = "الأداء والرسوميات — نوفارا"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", ARABIC_FONT)
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.36, 0.90, 1.0))
	vb.add_child(title)

	# Graphics preset buttons: Low / Medium / High
	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 5)
	vb.add_child(btn_row)

	for pkey: String in ["low", "medium", "high"]:
		var lbl_ar: String = String((GraphicsSettings.PRESETS[pkey] as Dictionary)["label_ar"])
		var b: Button = Button.new()
		b.name = "Preset_%s" % pkey
		b.text = lbl_ar
		b.custom_minimum_size = Vector2(78.0, 28.0)
		b.add_theme_font_override("font", ARABIC_FONT)
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(func() -> void:
			if _gfx != null:
				_gfx.apply_preset(pkey)
				_sync_preset_buttons()
		)
		btn_row.add_child(b)
		_preset_btns[pkey] = b

	_metrics_lbl = Label.new()
	_metrics_lbl.name = "MetricsLabel"
	_metrics_lbl.add_theme_font_override("font", ARABIC_FONT)
	_metrics_lbl.add_theme_font_size_override("font_size", 11)
	_metrics_lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	_metrics_lbl.text = "FPS: --"
	vb.add_child(_metrics_lbl)

	if not EventBus.graphics_quality_changed.is_connected(_on_quality_changed):
		EventBus.graphics_quality_changed.connect(_on_quality_changed)
	_sync_preset_buttons()

func bind_sources(streamer: WorldStreamer, traffic: TrafficManager, peds: PedestrianManager, gfx: GraphicsSettings) -> void:
	_streamer = streamer
	_traffic = traffic
	_peds = peds
	_gfx = gfx
	_sync_preset_buttons()
	_refresh_metrics()

func toggle_overlay() -> void:
	visible = not visible
	if visible:
		_refresh_metrics()
	EventBus.debug_overlay_toggled.emit(visible)

func _on_quality_changed(_preset: String) -> void:
	_sync_preset_buttons()

func _sync_preset_buttons() -> void:
	var cur: String = _gfx.get_current_preset() if _gfx != null else "medium"
	for pkey: Variant in _preset_btns.keys():
		var k: String = String(pkey)
		var b: Button = _preset_btns[k] as Button
		var active: bool = (k == cur)
		var st: StyleBoxFlat = StyleBoxFlat.new()
		st.bg_color = Color(0.14, 0.48, 0.68, 0.92) if active else Color(0.08, 0.12, 0.18, 0.78)
		st.border_color = Color(0.45, 0.92, 1.0, 0.85) if active else Color(0.55, 0.65, 0.78, 0.30)
		st.set_border_width_all(1)
		st.set_corner_radius_all(7)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", st)
		b.add_theme_stylebox_override("pressed", st)
		b.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0) if active else Color(0.78, 0.84, 0.90))

func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_accum += delta
	if _refresh_accum >= 0.30:
		_refresh_accum = 0.0
		_refresh_metrics()

func _refresh_metrics() -> void:
	var fps: int = Engine.get_frames_per_second()
	var frame_ms: float = 1000.0 / float(maxi(fps, 1))
	var cpu_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var draw_calls: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var vis_objs: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var prims: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var nodes_cnt: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var mem_mb: float = float(OS.get_static_memory_usage()) / 1048576.0
	var chunks_loaded: int = _streamer.get_loaded_chunk_count() if _streamer != null else 0
	var total_chunks: int = int(_streamer.grid_dim * _streamer.grid_dim) if _streamer != null else 256
	var cur_c: Vector2i = _streamer.get_current_chunk() if _streamer != null else Vector2i.ZERO
	var lp: StreetLightPool = StreetLightPool.get_instance()
	var lights_active: int = (1 + lp.get_active_light_count()) if lp != null else 1
	var cols_cnt: int = _count_world_colliders()
	var actor: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	var dist_ar: String = _streamer.get_district_at(actor.global_position) if (_streamer != null and actor != null) else "نوفارا"
	var veh_cnt: int = _traffic.get_all_vehicles().size() if _traffic != null else 0
	var ped_cnt: int = _peds.get_active_count() if _peds != null else 0
	var preset_str: String = _gfx.get_current_preset().to_upper() if _gfx != null else "MEDIUM"
	_metrics_lbl.text = (
		"FPS: %d  (%.1fms | CPU %.1fms)\n" % [fps, frame_ms, cpu_ms] +
		"Draw Calls: %d  |  Objs: %d\n" % [draw_calls, vis_objs] +
		"Prims: %d  |  Nodes: %d\n" % [prims, nodes_cnt] +
		"Chunks: %d/%d (%d,%d) | Cols: %d\n" % [chunks_loaded, total_chunks, cur_c.x, cur_c.y, cols_cnt] +
		"Lights: %d  |  RAM: %.1f MB\n" % [lights_active, mem_mb] +
		"Veh: %d | Peds: %d | %s\n" % [veh_cnt, ped_cnt, preset_str] +
		"المنطقة: %s" % dist_ar
	)

func _count_world_colliders() -> int:
	if _streamer == null:
		return 0
	var total: int = 0
	var stack: Array[Node] = [_streamer]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CollisionShape3D:
			total += 1
		for ch: Node in cur.get_children():
			stack.append(ch)
	return total
