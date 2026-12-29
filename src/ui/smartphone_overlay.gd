class_name SmartphoneOverlay
extends Control

## GTA-style In-Game Arabic Smartphone for Novara Mega-World (v0.13.0):
## - Instant Vehicle Delivery across Cars, Supercars, Motorcycles, Boats/Jet Skis, Helicopters/Jets & SWAT
## - 1-Tap Chunk-Safe Fast Travel to all 12 Mega-World Cities & Attractions
## - Street Race & Rally Challenges
## - Police Actions, Repair & Day/Night Control

const ARABIC_FONT: FontFile = preload("res://src/assets/fonts/IBMPlexSansArabic-SemiBold.ttf")

const DELIVERY_FLEET: Array = [
	["سوبركار أكوا",            "supercar_aqua",        Color(0.18, 0.78, 0.92)],
	["سوبركار حمراء",           "supercar_red",         Color(0.92, 0.24, 0.26)],
	["سوبركار الحلبات",         "supercar_orange",      Color(0.98, 0.56, 0.16)],
	["دراجة سباق رياضية",       "moto_sport",           Color(0.28, 0.86, 0.52)],
	["دراجة صحراوية للقفز",     "moto_dirt",            Color(0.86, 0.66, 0.22)],
	["دراجة الشرطة",            "moto_police",          Color(0.28, 0.58, 0.98)],
	["طائرة مقاتلة نفاثة",      "air_fighter_jet",      Color(0.68, 0.78, 0.96)],
	["طائرة خاصة",              "air_business_jet",     Color(0.82, 0.88, 0.96)],
	["مروحية الشرطة والإنقاذ",  "air_police_heli",      Color(0.32, 0.66, 1.0)],
	["مروحية توربينية سريعة",   "air_turbine_heli",     Color(0.34, 0.88, 0.72)],
	["جت سكي سريع (للشاطئ)",   "boat_jetski",          Color(0.16, 0.82, 0.96)],
	["قارب سباق بحري",          "boat_racer",           Color(0.22, 0.72, 0.96)],
	["يخت فاخر",                "boat_yacht",           Color(0.94, 0.88, 0.68)],
	["مدرعة SWAT تكتيكية",      "swat_tactical_4x4",    Color(0.48, 0.54, 0.64)],
	["شاحنة SWAT الثقيلة 8×8",  "swat_heavy_8x8",       Color(0.42, 0.48, 0.58)],
	["دورية شرطة نوفارا",       "police",               Color(0.26, 0.54, 0.96)],
	["هوت رود رياضية",          "street_hotrod_purple", Color(0.76, 0.42, 0.96)],
	["سيارة إطفاء",             "fire_engine",          Color(0.92, 0.26, 0.22)],
]

const CITY_DESTINATIONS: Array = [
	["مرآب سليم (وسط المدينة)",     Vector3(0.0, 0.1, 14.0)],
	["برج نوفارا الأيقوني (المركز)", Vector3(250.0, 0.1, -341.0)],
	["أبراج نوفارا الشاهقة",        Vector3(0.0, 0.1, -340.0)],
	["الشاطئ ومدينة الملاهي",       Vector3(0.0, 0.1, 1215.0)],
	["منتجع الريفييرا الشاطئي",     Vector3(-380.0, 0.1, 1205.0)],
	["جسر نوفارا الكبير",           Vector3(0.0, 0.1, 960.0)],
	["مطار نوفارا الدولي",          Vector3(1415.0, 0.1, -220.0)],
	["ميناء الدريفت ومارينا اليخوت", Vector3(1460.0, 0.1, 820.0)],
	["حلبة سباق نوفارا الكبرى",     Vector3(-1450.0, 0.1, -750.0)],
	["حديقة القفز والستنت",         Vector3(-1440.0, 0.1, 300.0)],
	["المدينة الصحراوية والواحة",   Vector3(0.0, 0.1, -1380.0)],
	["الأهرامات وأبو الهول",        Vector3(740.0, 0.1, -1520.0)],
	["قيادة الشرطة والمطافئ",       Vector3(215.0, 0.1, -148.0)],
	["مستشفى نوفارا ومهبط المروحية", Vector3(-195.0, 0.1, -180.0)],
	["مول نوفارا الفاخر",           Vector3(380.0, 0.1, -90.0)],
]

var _content_box: VBoxContainer = null
var _tab_buttons: Array[Button] = []
var _active_tab: int = 0

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if not EventBus.phone_toggle_requested.is_connected(toggle_phone):
		EventBus.phone_toggle_requested.connect(toggle_phone)

func toggle_phone() -> void:
	visible = not visible
	if visible:
		_show_tab(_active_tab)

func close_phone() -> void:
	visible = false

func _make_style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb

func _build_ui() -> void:
	var dimmer: ColorRect = ColorRect.new()
	dimmer.color = Color(0.02, 0.04, 0.08, 0.62)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "PhoneFrame"
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -210.0
	frame.offset_top = -230.0
	frame.offset_right = 210.0
	frame.offset_bottom = 230.0
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.14, 0.96), Color(0.32, 0.78, 1.0, 0.55), 18))
	add_child(frame)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	frame.add_child(root_vb)

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	root_vb.add_child(hdr)
	var title: Label = Label.new()
	title.text = "هاتف نوفارا الذكي"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", ARABIC_FONT)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	hdr.add_child(title)
	var close_btn: Button = Button.new()
	close_btn.text = "✕"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_override("font", ARABIC_FONT)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.add_theme_stylebox_override("normal", _make_style(Color(0.62, 0.16, 0.18, 0.9), Color(1.0, 0.4, 0.4, 0.5), 8))
	close_btn.pressed.connect(close_phone)
	hdr.add_child(close_btn)

	# 4 Tab Bar
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	root_vb.add_child(tabs)
	var tab_names: Array[String] = ["المركبات", "المدن", "السباقات", "الأدوات"]
	for i: int in range(tab_names.size()):
		var tb: Button = Button.new()
		tb.text = tab_names[i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_override("font", ARABIC_FONT)
		tb.add_theme_font_size_override("font_size", 12)
		var idx: int = i
		tb.pressed.connect(func() -> void: _show_tab(idx))
		tabs.add_child(tb)
		_tab_buttons.append(tb)

	# Scrollable content area
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vb.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_content_box)
	_show_tab(0)

func _show_tab(tab_idx: int) -> void:
	_active_tab = tab_idx
	for i: int in range(_tab_buttons.size()):
		var active: bool = i == tab_idx
		_tab_buttons[i].add_theme_stylebox_override("normal", _make_style(
			Color(0.16, 0.52, 0.78, 0.95) if active else Color(0.12, 0.16, 0.24, 0.85),
			Color(0.45, 0.88, 1.0, 0.75) if active else Color(1.0, 1.0, 1.0, 0.14), 8
		))
	for ch: Node in _content_box.get_children():
		ch.queue_free()
	if tab_idx == 0:
		_build_vehicles_tab()
	elif tab_idx == 1:
		_build_cities_tab()
	elif tab_idx == 2:
		_build_races_tab()
	else:
		_build_tools_tab()

func _add_action_btn(label: String, accent: Color, cb: Callable) -> void:
	var btn: Button = Button.new()
	btn.text = label
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_override("font", ARABIC_FONT)
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	btn.add_theme_stylebox_override("normal", _make_style(Color(0.10, 0.14, 0.22, 0.92), Color(accent.r, accent.g, accent.b, 0.58), 9))
	btn.pressed.connect(cb)
	_content_box.add_child(btn)

func _build_vehicles_tab() -> void:
	for item_var: Variant in DELIVERY_FLEET:
		var item: Array = item_var as Array
		var arch: String = String(item[1])
		_add_action_btn("طلب: %s" % String(item[0]), item[2] as Color, func() -> void:
			EventBus.vehicle_delivery_requested.emit(arch)
			close_phone()
		)

func _build_cities_tab() -> void:
	for dest_var: Variant in CITY_DESTINATIONS:
		var dest: Array = dest_var as Array
		var pos: Vector3 = dest[1] as Vector3
		_add_action_btn("انتقال إلى: %s" % String(dest[0]), Color(0.28, 0.90, 0.66), func() -> void:
			EventBus.fast_travel_requested.emit(pos)
			close_phone()
		)

func _build_races_tab() -> void:
	var races: Array = [
		["سباق كورنيش الشاطئ السريع ($1200)", "beach_sprint"],
		["تحدي حلبة سباق نوفارا ($1800)",     "circuit_gp"],
		["رالي الصحراء والأهرامات ($2000)",    "desert_rally"],
		["انطلاقة جسر نوفارا الكبير ($1000)",  "bridge_run"],
	]
	for r_var: Variant in races:
		var r: Array = r_var as Array
		var rid: String = String(r[1])
		_add_action_btn(String(r[0]), Color(1.0, 0.80, 0.22), func() -> void:
			EventBus.race_challenge_requested.emit(rid)
			close_phone()
		)

func _build_tools_tab() -> void:
	_add_action_btn("إلغاء مطاردة الشرطة (-$200)", Color(0.32, 0.92, 0.56), func() -> void:
		EventBus.wanted_clear_requested.emit()
		close_phone()
	)
	_add_action_btn("إطلاق تحدي شرطة +2 نجوم", Color(0.32, 0.68, 1.0), func() -> void:
		EventBus.crime_committed.emit(2, "تحدي مطاردة الشرطة")
		close_phone()
	)
	_add_action_btn("إطلاق مطاردة SWAT القصوى (5★)", Color(1.0, 0.28, 0.28), func() -> void:
		EventBus.crime_committed.emit(5, "مطاردة قوات النخبة SWAT")
		close_phone()
	)
	_add_action_btn("إصلاح المركبة الحالية فوراً", Color(0.28, 0.88, 0.84), func() -> void:
		if GameManager.active_vehicle != null and GameManager.active_vehicle.has_method("repair_vehicle"):
			GameManager.active_vehicle.call("repair_vehicle")
			EventBus.notification_toast.emit("تم إصلاح المركبة بالكامل!", Color(0.32, 0.92, 0.56))
		close_phone()
	)
	_add_action_btn("تغيير وقت اليوم (نهار / غروب / ليل)", Color(1.0, 0.78, 0.34), func() -> void:
		EventBus.time_skip_requested.emit()
	)
	var credits: Label = Label.new()
	credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credits.text = "المصادر والتراخيص:\nالخريطة: OpenCities (opencities.dev)، © OpenStreetMap contributors — ترخيص ODbL 1.0\nالأصول: Vinish.dev (CC BY 4.0) • Poly Haven & Quaternius (CC0) • Rocketbox (MIT) • IBM Plex Arabic (OFL)"
	credits.add_theme_font_override("font", ARABIC_FONT)
	credits.add_theme_font_size_override("font_size", 11)
	credits.add_theme_color_override("font_color", Color(0.76, 0.84, 0.94, 0.90))
	_content_box.add_child(credits)
