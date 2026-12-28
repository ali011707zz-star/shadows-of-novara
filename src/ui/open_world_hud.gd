class_name OpenWorldHUD
extends Control
## Clean GTA-style mobile HUD layer displaying GPS Minimap, Cash ($), Wanted Stars,
## Day/Night Clock button, Mission Objective banner, Vehicle Health bar & Salim Dialogue subtitles.

const ARABIC_FONT: FontFile = preload("res://src/assets/fonts/IBMPlexSansArabic-SemiBold.ttf")

var minimap: MinimapRadar = null
var world_map: WorldMapOverlay = null
var debug_perf_hud: DebugPerfHUD = null
var smartphone: SmartphoneOverlay = null
var _phone_btn: Button = null
var _perf_toggle_btn: Button = null
var _cash_label: Label = null
var _clock_btn: Button = null
var _wanted_label: Label = null
var _wanted_panel: PanelContainer = null
var _mission_panel: PanelContainer = null
var _mission_title_lbl: Label = null
var _mission_obj_lbl: Label = null
var _dialogue_panel: PanelContainer = null
var _dialogue_lbl: Label = null
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _hp_bar: ProgressBar = null

var _mission_target: Vector3 = Vector3.ZERO
var _has_mission_target: bool = false
var _mission_obj_base: String = ""
var _wanted_stars: int = 0
var _dialogue_timer: float = 0.0
var _toast_timer: float = 0.0
var _flash_accum: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_connect_signals()

func bind_world_sources(traffic_mgr: Node3D, ped_mgr: Node3D, initial_cash: int, streamer: WorldStreamer = null, gfx: GraphicsSettings = null) -> void:
	if debug_perf_hud != null:
		debug_perf_hud.bind_sources(streamer, traffic_mgr as TrafficManager, ped_mgr as PedestrianManager, gfx)
	if minimap != null:
		minimap.bind_world_sources(traffic_mgr, ped_mgr)
	if world_map != null:
		world_map.bind_traffic_manager(traffic_mgr)
	if _cash_label != null:
		_cash_label.text = "$%d" % initial_cash

func get_cash_text() -> String:
	return _cash_label.text if _cash_label != null else ""

func get_wanted_stars_visible() -> bool:
	return _wanted_panel != null and _wanted_panel.visible

func _make_glass_style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	return sb

func _build_ui() -> void:
	# 1. GPS Minimap Radar — Top-Left below tiny FPS badge (zero overlap with bottom touch joystick!).
	minimap = MinimapRadar.new()
	minimap.name = "MinimapRadar"
	minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	minimap.offset_left = 0.0
	minimap.offset_top = 34.0
	add_child(minimap)

	# 2. Top-Right Status Column (Cash, Clock/Time-Skip Button, Wanted Stars, Vehicle HP).
	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.name = "RightStatus"
	right_col.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right_col.offset_left = -220.0
	right_col.offset_top = 46.0
	right_col.offset_right = 0.0
	right_col.offset_bottom = 200.0
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_theme_constant_override("separation", 5)
	add_child(right_col)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_END
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 6)
	right_col.add_child(top_row)

	# In-Game Smartphone button (Vehicle Delivery, 12-City Fast Travel, Races & Police Tools!)
	_phone_btn = Button.new()
	_phone_btn.name = "PhoneButton"
	_phone_btn.text = "الهاتف"
	_phone_btn.focus_mode = Control.FOCUS_NONE
	_phone_btn.add_theme_font_override("font", ARABIC_FONT)
	_phone_btn.add_theme_font_size_override("font_size", 13)
	_phone_btn.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0))
	_phone_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.10, 0.34, 0.56, 0.88), Color(0.36, 0.84, 1.0, 0.65), 10))
	_phone_btn.pressed.connect(func() -> void: EventBus.phone_toggle_requested.emit())
	top_row.add_child(_phone_btn)
	# Interactive Time-of-Day pill button (shows HH:MM + lets user tap to toggle Sunset/Night/Day!)
	_clock_btn = Button.new()
	_clock_btn.name = "ClockButton"
	_clock_btn.text = "☀ 15:30"
	_clock_btn.focus_mode = Control.FOCUS_NONE
	_clock_btn.add_theme_font_override("font", ARABIC_FONT)
	_clock_btn.add_theme_font_size_override("font_size", 13)
	_clock_btn.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0, 0.92))
	_clock_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.05, 0.08, 0.13, 0.66), Color(0.75, 0.85, 1.0, 0.25), 9))
	_clock_btn.add_theme_stylebox_override("pressed", _make_glass_style(Color(0.14, 0.22, 0.34, 0.82), Color(1.0, 0.82, 0.32, 0.65), 9))
	_clock_btn.pressed.connect(func() -> void: EventBus.time_skip_requested.emit())
	top_row.add_child(_clock_btn)

	# Cash Counter
	var cash_panel: PanelContainer = PanelContainer.new()
	cash_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cash_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.04, 0.08, 0.07, 0.72), Color(0.26, 0.86, 0.52, 0.42), 9))
	_cash_label = Label.new()
	_cash_label.name = "CashLabel"
	_cash_label.text = "$250"
	_cash_label.add_theme_font_override("font", ARABIC_FONT)
	_cash_label.add_theme_font_size_override("font_size", 15)
	_cash_label.add_theme_color_override("font_color", Color(0.36, 0.96, 0.58))
	cash_panel.add_child(_cash_label)
	top_row.add_child(cash_panel)

	# Compact Settings / Performance Diagnostics toggle button
	_perf_toggle_btn = Button.new()
	_perf_toggle_btn.name = "PerfToggleButton"
	_perf_toggle_btn.text = "⚙"
	_perf_toggle_btn.custom_minimum_size = Vector2(32.0, 28.0)
	_perf_toggle_btn.add_theme_font_size_override("font_size", 14)
	_perf_toggle_btn.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))
	_perf_toggle_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.05, 0.08, 0.13, 0.72), Color(0.32, 0.80, 1.0, 0.42), 9))
	_perf_toggle_btn.pressed.connect(func() -> void:
		if debug_perf_hud != null:
			debug_perf_hud.toggle_overlay()
	)
	top_row.add_child(_perf_toggle_btn)

	# Wanted Stars Panel (hidden at 0 stars!)
	_wanted_panel = PanelContainer.new()
	_wanted_panel.name = "WantedPanel"
	_wanted_panel.visible = false
	_wanted_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_wanted_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wanted_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.12, 0.05, 0.08, 0.82), Color(1.0, 0.32, 0.32, 0.75), 9))
	_wanted_label = Label.new()
	_wanted_label.name = "WantedStarsLabel"
	_wanted_label.text = "★ ★ ☆ ☆ ☆"
	_wanted_label.add_theme_font_size_override("font_size", 16)
	_wanted_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25))
	_wanted_panel.add_child(_wanted_label)
	right_col.add_child(_wanted_panel)

	# Vehicle Health slim bar (visible only while driving a damaged car)
	_hp_bar = ProgressBar.new()
	_hp_bar.name = "VehicleHealthBar"
	_hp_bar.visible = false
	_hp_bar.custom_minimum_size = Vector2(128.0, 8.0)
	_hp_bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	_hp_bar.max_value = 100.0
	_hp_bar.value = 100.0
	_hp_bar.show_percentage = false
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(_hp_bar)

	# 3. Top-Center Mission Objective Banner + Toast + Salim Arabic Dialogue
	var center_col: VBoxContainer = VBoxContainer.new()
	center_col.name = "CenterObjectives"
	center_col.set_anchors_preset(Control.PRESET_CENTER_TOP)
	center_col.offset_left = -210.0
	center_col.offset_top = 4.0
	center_col.offset_right = 210.0
	center_col.offset_bottom = 200.0
	center_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_col.add_theme_constant_override("separation", 6)
	add_child(center_col)

	_mission_panel = PanelContainer.new()
	_mission_panel.name = "MissionPanel"
	_mission_panel.visible = false
	_mission_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.05, 0.07, 0.11, 0.68), Color(1.0, 0.82, 0.26, 0.45), 10))
	var m_vb: VBoxContainer = VBoxContainer.new()
	m_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_vb.add_theme_constant_override("separation", 1)
	_mission_title_lbl = Label.new()
	_mission_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mission_title_lbl.add_theme_font_override("font", ARABIC_FONT)
	_mission_title_lbl.add_theme_font_size_override("font_size", 13)
	_mission_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	_mission_obj_lbl = Label.new()
	_mission_obj_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mission_obj_lbl.add_theme_font_override("font", ARABIC_FONT)
	_mission_obj_lbl.add_theme_font_size_override("font_size", 12)
	_mission_obj_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0, 0.90))
	m_vb.add_child(_mission_title_lbl)
	m_vb.add_child(_mission_obj_lbl)
	_mission_panel.add_child(m_vb)
	center_col.add_child(_mission_panel)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "ToastPanel"
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.05, 0.08, 0.12, 0.84), Color(0.36, 0.92, 0.58, 0.65), 9))
	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_override("font", ARABIC_FONT)
	_toast_lbl.add_theme_font_size_override("font_size", 13)
	_toast_panel.add_child(_toast_lbl)
	center_col.add_child(_toast_panel)

	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.name = "DialoguePanel"
	_dialogue_panel.visible = false
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.04, 0.06, 0.10, 0.86), Color(0.96, 0.84, 0.44, 0.55), 11))
	_dialogue_lbl = Label.new()
	_dialogue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialogue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_lbl.add_theme_font_override("font", ARABIC_FONT)
	_dialogue_lbl.add_theme_font_size_override("font_size", 13)
	_dialogue_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90))
	_dialogue_panel.add_child(_dialogue_lbl)
	center_col.add_child(_dialogue_panel)

	# 4. Full-Screen Interactive City Map Overlay (opens when tapping MinimapRadar!)
	world_map = WorldMapOverlay.new()
	world_map.name = "WorldMapOverlay"
	add_child(world_map)

	# 5. Toggleable Performance & Graphics Settings Overlay (hidden by default)
	debug_perf_hud = DebugPerfHUD.new()
	debug_perf_hud.name = "DebugPerfHUD"
	add_child(debug_perf_hud)
	# 6. In-Game Smartphone Overlay (Vehicle Delivery, Cities, Races & Police Tools)
	smartphone = SmartphoneOverlay.new()
	smartphone.name = "SmartphoneOverlay"
	add_child(smartphone)

func _connect_signals() -> void:
	EventBus.cash_changed.connect(_on_cash_changed)
	EventBus.time_of_day_changed.connect(_on_time_changed)
	EventBus.wanted_level_changed.connect(_on_wanted_changed)
	EventBus.mission_updated.connect(_on_mission_updated)
	EventBus.dialogue_shown.connect(_on_dialogue_shown)
	EventBus.notification_toast.connect(_on_toast)
	EventBus.vehicle_health_changed.connect(_on_vehicle_health_changed)
	EventBus.player_exited_vehicle.connect(func(_v: Node3D) -> void: _hp_bar.visible = false)

func _on_cash_changed(new_cash: int, _delta: int) -> void:
	_cash_label.text = "$%d" % new_cash

func _on_time_changed(hour_float: float, is_night: bool) -> void:
	var h: int = int(floor(hour_float)) % 24
	var m: int = int(floor((hour_float - floor(hour_float)) * 60.0)) % 60
	var icon: String = "☾" if is_night else "☀"
	_clock_btn.text = "%s %02d:%02d" % [icon, h, m]

func _on_wanted_changed(stars: int, _heat: float) -> void:
	_wanted_stars = stars
	_wanted_panel.visible = stars > 0
	if stars > 0:
		var out: String = ""
		for i: int in range(5):
			out += "★" if i < stars else "☆"
			if i < 4:
				out += " "
		_wanted_label.text = out

func _on_mission_updated(title: String, objective: String, target_pos: Vector3, has_target: bool) -> void:
	_mission_title_lbl.text = title
	_mission_obj_base = objective
	_mission_target = target_pos
	_has_mission_target = has_target
	_mission_panel.visible = has_target
	_mission_obj_lbl.text = objective

func _on_dialogue_shown(_speaker: String, text: String, duration: float) -> void:
	_dialogue_lbl.text = text
	_dialogue_panel.visible = true
	_dialogue_timer = maxf(duration, 2.5)

func _on_toast(message: String, color: Color) -> void:
	_toast_lbl.text = message
	_toast_lbl.add_theme_color_override("font_color", color)
	_toast_panel.visible = true
	_toast_timer = 3.8

func _on_vehicle_health_changed(health_ratio: float, _is_smoking: bool) -> void:
	_hp_bar.value = health_ratio * 100.0
	_hp_bar.visible = GameManager.is_driving() and health_ratio < 0.96

func _process(delta: float) -> void:
	if _dialogue_timer > 0.0:
		_dialogue_timer -= delta
		if _dialogue_timer <= 0.0:
			_dialogue_panel.visible = false
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false
	if _wanted_stars > 0:
		_flash_accum += delta * 6.0
		var red: bool = fmod(_flash_accum, 2.0) < 1.0
		_wanted_label.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30) if red else Color(0.36, 0.72, 1.0))
	if _has_mission_target and _mission_panel.visible:
		var actor: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
		if actor != null and is_instance_valid(actor):
			var dist_m: int = int(round(Vector2(actor.global_position.x - _mission_target.x, actor.global_position.z - _mission_target.z).length()))
			_mission_obj_lbl.text = "%s (%dم)" % [_mission_obj_base, dist_m]
