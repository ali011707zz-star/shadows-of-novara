class_name WantedSystem
extends Node
## GTA-style 1-5 Star Police Wanted System with pursuit heat decay, escape rewards & busted logic.

const MAX_STARS: int = 5
const BASE_COOLDOWN_SEC: float = 20.0
const SIGHT_RADIUS_M: float = 42.0
const BUST_RADIUS_M: float = 7.2
const BUST_HOLD_SEC: float = 3.0
const BAIL_COST: int = 100

var _stars: int = 0
var _cooldown_timer: float = 0.0
var _bust_timer: float = 0.0
var _traffic_manager: Node3D = null
var _save_system: SaveSystem = null
var _crime_cooldown: float = 0.0

func setup(traffic_mgr: Node3D, save_sys: SaveSystem) -> void:
	_traffic_manager = traffic_mgr
	_save_system = save_sys
	if not EventBus.crime_committed.is_connected(_on_crime_committed):
		EventBus.crime_committed.connect(_on_crime_committed)
	if not EventBus.wanted_clear_requested.is_connected(_on_wanted_clear_requested):
		EventBus.wanted_clear_requested.connect(_on_wanted_clear_requested)
	if not EventBus.reset_requested.is_connected(clear_wanted):
		EventBus.reset_requested.connect(clear_wanted)

func get_stars() -> int:
	return _stars

func get_heat_ratio() -> float:
	if _stars <= 0:
		return 0.0
	var max_cd: float = BASE_COOLDOWN_SEC + float(_stars) * 4.0
	return clampf(_cooldown_timer / max_cd, 0.0, 1.0)

func add_crime(severity: int, reason_ar: String = "") -> void:
	if severity <= 0:
		return
	var prev: int = _stars
	_stars = clampi(_stars + severity, 1, MAX_STARS)
	_cooldown_timer = BASE_COOLDOWN_SEC + float(_stars) * 4.0
	_bust_timer = 0.0
	EventBus.wanted_level_changed.emit(_stars, 1.0)
	if not reason_ar.is_empty() and _stars > prev:
		EventBus.notification_toast.emit("مطلوب للشرطة (%d★) — %s" % [_stars, reason_ar], Color(1.0, 0.36, 0.32))

func clear_wanted() -> void:
	if _stars == 0 and _cooldown_timer <= 0.0:
		return
	_stars = 0
	_cooldown_timer = 0.0
	_bust_timer = 0.0
	EventBus.wanted_level_changed.emit(0, 0.0)

func _on_crime_committed(severity: int, reason_ar: String) -> void:
	if _crime_cooldown > 0.0 and severity < 2:
		return
	_crime_cooldown = 3.5
	add_crime(severity, reason_ar)

func _physics_process(delta: float) -> void:
	if _crime_cooldown > 0.0:
		_crime_cooldown = maxf(_crime_cooldown - delta, 0.0)
	if _stars <= 0:
		return
	var target_node: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	if target_node == null or not is_instance_valid(target_node):
		return
	var target_pos: Vector3 = target_node.global_position
	var target_speed_kmh: float = 0.0
	if target_node is RigidBody3D:
		target_speed_kmh = (target_node as RigidBody3D).linear_velocity.length() * 3.6
	elif target_node is CharacterBody3D:
		target_speed_kmh = (target_node as CharacterBody3D).velocity.length() * 3.6

	var nearest_police_dist: float = 999.0
	if _traffic_manager != null and _traffic_manager.has_method("get_nearest_police_distance"):
		nearest_police_dist = float(_traffic_manager.call("get_nearest_police_distance", target_pos))

	var max_cd: float = BASE_COOLDOWN_SEC + float(_stars) * 4.0
	if nearest_police_dist < SIGHT_RADIUS_M:
		# Police still have visual contact -> keep heat hot!
		_cooldown_timer = minf(_cooldown_timer + delta * 1.5, max_cd)
	else:
		# Player broke line-of-sight -> decay heat toward escape!
		_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)

	# Check if police pinned the player to bust them.
	if nearest_police_dist < BUST_RADIUS_M and target_speed_kmh < 5.0:
		_bust_timer += delta
		if _bust_timer >= BUST_HOLD_SEC:
			_trigger_busted()
			return
	else:
		_bust_timer = maxf(_bust_timer - delta * 1.5, 0.0)

	if _cooldown_timer <= 0.0:
		_stars = 0
		_bust_timer = 0.0
		EventBus.wanted_level_changed.emit(0, 0.0)
		if _save_system != null:
			_save_system.police_escapes += 1
			var new_cash: int = _save_system.add_cash(150)
			EventBus.cash_changed.emit(new_cash, 150)
		EventBus.notification_toast.emit("تم الهروب من الشرطة! (+$150)", Color(0.32, 0.92, 0.56))
	else:
		if int(round(_cooldown_timer * 5.0)) != int(round((_cooldown_timer + delta) * 5.0)):
			EventBus.wanted_level_changed.emit(_stars, clampf(_cooldown_timer / max_cd, 0.0, 1.0))

func _trigger_busted() -> void:
	_stars = 0
	_cooldown_timer = 0.0
	_bust_timer = 0.0
	if _save_system != null:
		var new_cash: int = _save_system.add_cash(-BAIL_COST)
		EventBus.cash_changed.emit(new_cash, -BAIL_COST)
	EventBus.wanted_level_changed.emit(0, 0.0)
	EventBus.player_busted.emit(BAIL_COST)
	EventBus.notification_toast.emit("تم القبض عليك! غرامة -$%d" % BAIL_COST, Color(1.0, 0.30, 0.28))
	EventBus.reset_requested.emit()

func _on_wanted_clear_requested() -> void:
	if _stars <= 0:
		EventBus.notification_toast.emit("لا توجد مطاردة شرطة حالياً!", Color(0.55, 0.85, 1.0))
		return
	if _save_system == null or _save_system.cash < 200:
		EventBus.notification_toast.emit("تحتاج $200 لإلغاء المطاردة!", Color(1.0, 0.42, 0.34))
		return
	var nc: int = _save_system.add_cash(-200)
	EventBus.cash_changed.emit(nc, -200)
	clear_wanted()
	EventBus.notification_toast.emit("تم إلغاء مطاردة الشرطة (-$200)!", Color(0.32, 0.92, 0.56))
