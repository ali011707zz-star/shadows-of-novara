class_name MissionManager
extends Node3D
## Arabic Story Mission & World Checkpoint Beacon Manager for Shadows of Novara.
## Includes 3 story missions from Salim's Garage + repeatable courier missions + Garage Repair Bay.

const GARAGE_REPAIR_POS: Vector3 = Vector3(0.0, 0.1, -14.8)
const REPAIR_RADIUS_M: float = 6.2
const CHECKPOINT_RADIUS_M: float = 9.0

var _save_system: SaveSystem = null
var _wanted_system: WantedSystem = null
var _active_index: int = 0
var _active_stage: int = 0
var _beacon_root: Node3D = null
var _beacon_ring: MeshInstance3D = null
var _beacon_pulse: float = 0.0
var _repair_cooldown: float = 0.0
var _free_courier_seed: int = 0

const STORY_MISSIONS: Array = [
	{
		"title": "توصيل سريع إلى وسط المدينة",
		"dialogue_start": "سليم: مرحباً بك في نوفارا! خذ أي سيارة وانطلق إلى ساحة الأبراج شمالاً لاستلام أول دفعة.",
		"dialogue_done": "سليم: ممتاز! هذا أسلوب قيادة محترف. استعد للمهمة التالية عند الحديقة المركزية!",
		"reward": 500,
		"stages": [
			{"objective": "اتجه إلى ساحة الأبراج المالية (الشمال)", "pos": Vector3(0.0, 0.2, -92.0), "trigger_wanted": 0},
		],
	},
	{
		"title": "سباق الحديقة والميناء الصناعي",
		"dialogue_start": "سليم: عندنا طلب مستعجل! مرّ أولاً على نافورة الحديقة شرقاً ثم انزل لمنطقة الميناء جنوباً.",
		"dialogue_done": "سليم: أداء رائع! سمعتك بدأت تنتشر في المدينة — المكافأة في حسابك.",
		"reward": 850,
		"stages": [
			{"objective": "مرّ بجانب الحديقة المركزية الكبرى (الشرق)", "pos": Vector3(70.0, 0.2, -32.0), "trigger_wanted": 0},
			{"objective": "انطلق إلى ساحة الميناء الصناعي (الجنوب)", "pos": Vector3(0.0, 0.2, 108.0), "trigger_wanted": 0},
		],
	},
	{
		"title": "الهروب الكبير من الشرطة",
		"dialogue_start": "سليم: الشرطة رصدت السيارة! تخلص من نجوم المطاردة ثم عُد سالماً إلى مرآب سليم.",
		"dialogue_done": "سليم: نجوت ببراعة! أنت الآن ملك شوارع نوفارا. يمكنك متابعة مهمات التوصيل الحر.",
		"reward": 1500,
		"stages": [
			{"objective": "انطلق نحو الدوار الغربي لاستدراج الدورية", "pos": Vector3(-70.0, 0.2, 0.0), "trigger_wanted": 2},
			{"objective": "تخلّص من مطاردة الشرطة ثم عُد إلى مرآب سليم", "pos": Vector3(0.0, 0.2, -13.0), "require_clear_wanted": true},
		],
	},
]

const COURIER_DESTINATIONS: Array = [
	{"name": "الأبراج المالية الشمالية", "pos": Vector3(0.0, 0.2, -110.0)},
	{"name": "الحديقة المركزية الشرقية", "pos": Vector3(70.0, 0.2, 22.0)},
	{"name": "الحي السكني الغربي", "pos": Vector3(-70.0, 0.2, -26.0)},
	{"name": "المنطقة الصناعية الجنوبية", "pos": Vector3(0.0, 0.2, 122.0)},
	{"name": "الطريق الدائري السريع الشرقي", "pos": Vector3(170.0, 0.2, 0.0)},
]

func setup(save_sys: SaveSystem, wanted_sys: WantedSystem) -> void:
	_save_system = save_sys
	_wanted_system = wanted_sys
	_active_index = _save_system.mission_index if _save_system != null else 0
	_active_stage = 0
	_build_checkpoint_beacon()
	_activate_current_mission(true)
	if not EventBus.race_challenge_requested.is_connected(_on_race_challenge_requested):
		EventBus.race_challenge_requested.connect(_on_race_challenge_requested)

func get_current_target_pos() -> Vector3:
	if _beacon_root != null and _beacon_root.visible:
		return _beacon_root.global_position
	return Vector3.ZERO

func get_current_mission_title() -> String:
	if _active_index < STORY_MISSIONS.size():
		return String((STORY_MISSIONS[_active_index] as Dictionary)["title"])
	return "توصيل حر في نوفارا"

func _build_checkpoint_beacon() -> void:
	_beacon_root = Node3D.new()
	_beacon_root.name = "MissionBeacon"
	add_child(_beacon_root)

	var col_mat: StandardMaterial3D = StandardMaterial3D.new()
	col_mat.albedo_color = Color(1.0, 0.80, 0.22, 0.28)
	col_mat.emission_enabled = true
	col_mat.emission = Color(1.0, 0.78, 0.18)
	col_mat.emission_energy_multiplier = 2.0
	col_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	col_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 2.6
	cyl.bottom_radius = 2.6
	cyl.height = 18.0
	cyl.radial_segments = 20
	var beam: MeshInstance3D = MeshInstance3D.new()
	beam.mesh = cyl
	beam.position = Vector3(0.0, 9.0, 0.0)
	beam.material_override = col_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_root.add_child(beam)

	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.86, 0.26, 0.85)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.82, 0.22)
	ring_mat.emission_energy_multiplier = 2.8
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 2.35
	torus.outer_radius = 2.85
	_beacon_ring = MeshInstance3D.new()
	_beacon_ring.mesh = torus
	_beacon_ring.position = Vector3(0.0, 0.45, 0.0)
	_beacon_ring.material_override = ring_mat
	_beacon_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_root.add_child(_beacon_ring)

func _activate_current_mission(show_dialogue: bool) -> void:
	if _active_index < STORY_MISSIONS.size():
		var m: Dictionary = STORY_MISSIONS[_active_index] as Dictionary
		var stages: Array = m["stages"] as Array
		_active_stage = clampi(_active_stage, 0, stages.size() - 1)
		var st: Dictionary = stages[_active_stage] as Dictionary
		var pos: Vector3 = st["pos"] as Vector3
		_beacon_root.global_position = pos
		_beacon_root.visible = true
		EventBus.mission_updated.emit(String(m["title"]), String(st["objective"]), pos, true)
		if show_dialogue and _active_stage == 0:
			EventBus.dialogue_shown.emit("سليم", String(m["dialogue_start"]), 7.5)
	else:
		var dest: Dictionary = COURIER_DESTINATIONS[_free_courier_seed % COURIER_DESTINATIONS.size()] as Dictionary
		var pos: Vector3 = dest["pos"] as Vector3
		_beacon_root.global_position = pos
		_beacon_root.visible = true
		EventBus.mission_updated.emit("توصيل حر في نوفارا", "أوصل الشحنة إلى: " + String(dest["name"]), pos, true)

func _physics_process(delta: float) -> void:
	_beacon_pulse += delta * 2.6
	if _beacon_ring != null:
		var sc: float = 1.0 + sin(_beacon_pulse) * 0.09
		_beacon_ring.scale = Vector3(sc, 1.0, sc)
	if _repair_cooldown > 0.0:
		_repair_cooldown = maxf(_repair_cooldown - delta, 0.0)

	var actor: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	if actor == null or not is_instance_valid(actor):
		return

	# Auto-repair any damaged vehicle driven into Salim's Garage forecourt!
	if GameManager.is_driving() and _repair_cooldown <= 0.0:
		var veh: Node3D = GameManager.active_vehicle
		var g_dist: float = Vector2(veh.global_position.x - GARAGE_REPAIR_POS.x, veh.global_position.z - GARAGE_REPAIR_POS.z).length()
		if g_dist < REPAIR_RADIUS_M and veh.has_method("get_health") and float(veh.call("get_health")) < 98.0:
			veh.call("repair_vehicle")
			_repair_cooldown = 4.0
			EventBus.notification_toast.emit("تم إصلاح السيارة بالكامل في مرآب سليم", Color(0.32, 0.88, 0.62))

	if not _beacon_root.visible:
		return
	var target: Vector3 = _beacon_root.global_position
	var flat_dist: float = Vector2(actor.global_position.x - target.x, actor.global_position.z - target.z).length()
	if flat_dist <= CHECKPOINT_RADIUS_M:
		_on_checkpoint_reached()

func _on_checkpoint_reached() -> void:
	if _active_index < STORY_MISSIONS.size():
		var m: Dictionary = STORY_MISSIONS[_active_index] as Dictionary
		var stages: Array = m["stages"] as Array
		var st: Dictionary = stages[_active_stage] as Dictionary
		if bool(st.get("require_clear_wanted", false)) and _wanted_system != null and _wanted_system.get_stars() > 0:
			return
		var trig_w: int = int(st.get("trigger_wanted", 0))
		if trig_w > 0 and _wanted_system != null:
			_wanted_system.add_crime(trig_w, "كمين شرطة في المهمة")
		if _active_stage + 1 < stages.size():
			_active_stage += 1
			EventBus.notification_toast.emit("تم الوصول للنقطة — تابع إلى الهدف التالي!", Color(1.0, 0.84, 0.28))
			_activate_current_mission(false)
			return
		# Mission Complete!
		var reward: int = int(m["reward"])
		var title: String = String(m["title"])
		_active_index += 1
		_active_stage = 0
		if _save_system != null:
			_save_system.mission_index = _active_index
			_save_system.missions_completed += 1
			var new_cash: int = _save_system.add_cash(reward)
			EventBus.cash_changed.emit(new_cash, reward)
		EventBus.mission_completed.emit(title, reward)
		EventBus.dialogue_shown.emit("سليم", String(m["dialogue_done"]), 6.5)
		EventBus.notification_toast.emit("اكتملت المهمة: %s (+$%d)" % [title, reward], Color(0.35, 0.94, 0.56))
		_activate_current_mission(false)
	else:
		_free_courier_seed += 1
		var reward: int = 300
		if _save_system != null:
			_save_system.missions_completed += 1
			var new_cash: int = _save_system.add_cash(reward)
			EventBus.cash_changed.emit(new_cash, reward)
		EventBus.mission_completed.emit("توصيل حر", reward)
		EventBus.notification_toast.emit("تم تسليم الشحنة بنجاح! (+$%d)" % reward, Color(0.35, 0.94, 0.56))
		_activate_current_mission(false)

const MEGA_RACES: Dictionary = {
	"beach_sprint": {"title": "سباق كورنيش الشاطئ السريع", "pos": Vector3(580.0, 0.2, 1200.0), "reward": 1200},
	"circuit_gp":   {"title": "تحدي حلبة سباق نوفارا",     "pos": Vector3(-1450.0, 0.2, -160.0), "reward": 1800},
	"desert_rally": {"title": "رالي الصحراء والأهرامات",    "pos": Vector3(740.0, 0.2, -1520.0), "reward": 2000},
	"bridge_run":   {"title": "انطلاقة جسر نوفارا الكبير",  "pos": Vector3(0.0, 0.2, 1220.0), "reward": 1000},
}

func _on_race_challenge_requested(race_id: String) -> void:
	if not MEGA_RACES.has(race_id):
		return
	var r: Dictionary = MEGA_RACES[race_id] as Dictionary
	var target: Vector3 = r["pos"] as Vector3
	if _beacon_root != null:
		_beacon_root.global_position = target
		_beacon_root.visible = true
	EventBus.custom_waypoint_set.emit(target)
	EventBus.mission_updated.emit(String(r["title"]), "انطلق بأقصى سرعة نحو خط النهاية الذهبي!", target, true)
	EventBus.notification_toast.emit("بدأ التحدي: %s (جائزة $%d)!" % [String(r["title"]), int(r["reward"])], Color(1.0, 0.82, 0.20))
