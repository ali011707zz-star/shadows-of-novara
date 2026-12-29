class_name StreetLightPool
extends Node3D
## Pooled dynamic street-lamp lighting manager for Android (Shadows of Novara v0.17.1).
## Keeps a strictly bounded pool of shadow-free OmniLight3D nodes nearest to the active
## player/vehicle/camera so night corridors glow warmly with zero per-lamp light bloat!

const UPDATE_INTERVAL: float = 0.25
const LAMP_HEAD_HEIGHT: float = 5.4
const LAMP_RANGE: float = 24.0
const LAMP_COLOR: Color = Color(1.0, 0.80, 0.54)

static var _instance: StreetLightPool = null
static var _shared_bulb_mat: StandardMaterial3D = null

var _max_lights: int = 6
var _night_factor: float = 0.0
var _pool: Array[OmniLight3D] = []
var _chunk_lamps: Dictionary = {} # String/Vector2i -> Array[Vector3]
var _all_lamps: Array[Vector3] = []
var _dirty: bool = false
var _accum: float = 0.0

func _enter_tree() -> void:
	_instance = self

func _exit_tree() -> void:
	if _instance == self:
		_instance = null

static func get_instance() -> StreetLightPool:
	return _instance

static func get_bulb_material() -> StandardMaterial3D:
	if _shared_bulb_mat == null:
		_shared_bulb_mat = StandardMaterial3D.new()
		_shared_bulb_mat.albedo_color = Color(0.92, 0.88, 0.78)
		_shared_bulb_mat.roughness = 0.25
		_shared_bulb_mat.emission_enabled = true
		_shared_bulb_mat.emission = LAMP_COLOR
		_shared_bulb_mat.emission_energy_multiplier = 0.15
	return _shared_bulb_mat

func setup(initial_max_lights: int = 6) -> void:
	_max_lights = clampi(initial_max_lights, 0, 12)
	_ensure_pool_size(_max_lights)
	_refresh_pool(true)

func set_max_lights(count: int) -> void:
	_max_lights = clampi(count, 0, 12)
	_ensure_pool_size(_max_lights)
	_refresh_pool(true)

func set_night_factor(night: float) -> void:
	_night_factor = clampf(night, 0.0, 1.0)
	var bm: StandardMaterial3D = get_bulb_material()
	# Warm glowing bulbs visible across the skyline from dusk (0.25) onward without bloom blowout.
	bm.emission_energy_multiplier = lerpf(0.08, 2.15, _night_factor)
	var e: float = _compute_lamp_energy()
	for lt: OmniLight3D in _pool:
		lt.light_energy = e
		if _night_factor < 0.08:
			lt.visible = false

func register_group(key: String, positions: Array[Vector3]) -> void:
	_chunk_lamps[key] = positions
	_dirty = true

func unregister_group(key: String) -> void:
	if _chunk_lamps.erase(key):
		_dirty = true

func get_active_light_count() -> int:
	var n: int = 0
	for lt: OmniLight3D in _pool:
		if lt.visible:
			n += 1
	return n

func get_registered_lamp_count() -> int:
	if _dirty:
		_rebuild_flat_list()
	return _all_lamps.size()

func _compute_lamp_energy() -> float:
	# Smooth dusk ramp so 18:30 golden hour and 22:30 night both illuminate sidewalks cleanly.
	var t: float = smoothstep(0.10, 0.72, _night_factor)
	return t * 2.75

func _ensure_pool_size(target: int) -> void:
	while _pool.size() < target:
		var lt: OmniLight3D = OmniLight3D.new()
		lt.name = "PooledStreetLamp_%d" % _pool.size()
		lt.light_color = LAMP_COLOR
		lt.omni_range = LAMP_RANGE
		lt.omni_attenuation = 1.25
		lt.light_energy = _compute_lamp_energy()
		lt.shadow_enabled = false
		lt.visible = false
		add_child(lt)
		_pool.append(lt)
	while _pool.size() > target:
		var removed: OmniLight3D = _pool.pop_back()
		if is_instance_valid(removed):
			removed.queue_free()

func _rebuild_flat_list() -> void:
	_all_lamps.clear()
	for arr_var: Variant in _chunk_lamps.values():
		var arr: Array = arr_var as Array
		for p_var: Variant in arr:
			_all_lamps.append(p_var as Vector3)
	_dirty = false

func _process(delta: float) -> void:
	_accum += delta
	if _accum < UPDATE_INTERVAL:
		return
	_accum = 0.0
	_refresh_pool(false)

func force_refresh_at(focus_pos: Vector3) -> void:
	if _dirty:
		_rebuild_flat_list()
	_assign_nearest(focus_pos)

func _refresh_pool(_force: bool) -> void:
	if _dirty:
		_rebuild_flat_list()
	var focus: Vector3 = Vector3.ZERO
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam != null and is_instance_valid(cam):
		focus = cam.global_position
	elif GameManager.is_driving() and GameManager.active_vehicle != null and is_instance_valid(GameManager.active_vehicle):
		focus = GameManager.active_vehicle.global_position
	elif GameManager.active_player != null and is_instance_valid(GameManager.active_player):
		focus = GameManager.active_player.global_position
	_assign_nearest(focus)

func _assign_nearest(focus: Vector3) -> void:
	var e: float = _compute_lamp_energy()
	if _pool.is_empty() or _all_lamps.is_empty() or _night_factor < 0.08:
		for lt: OmniLight3D in _pool:
			lt.visible = false
		return

	# Partial selection of top K nearest lamps (zero full sort allocation!).
	var k: int = mini(_pool.size(), _all_lamps.size())
	var best_d2: PackedFloat32Array = PackedFloat32Array()
	var best_idx: PackedInt32Array = PackedInt32Array()
	best_d2.resize(k)
	best_idx.resize(k)
	for i: int in range(k):
		best_d2[i] = 1e12
		best_idx[i] = -1

	var max_dist2: float = 175.0 * 175.0
	for i: int in range(_all_lamps.size()):
		var p: Vector3 = _all_lamps[i]
		var dx: float = p.x - focus.x
		var dz: float = p.z - focus.z
		var d2: float = dx * dx + dz * dz
		if d2 > max_dist2 or d2 >= best_d2[k - 1]:
			continue
		var slot: int = k - 1
		while slot > 0 and d2 < best_d2[slot - 1]:
			best_d2[slot] = best_d2[slot - 1]
			best_idx[slot] = best_idx[slot - 1]
			slot -= 1
		best_d2[slot] = d2
		best_idx[slot] = i

	for i: int in range(_pool.size()):
		var lt: OmniLight3D = _pool[i]
		if i < k and best_idx[i] >= 0:
			var lp: Vector3 = _all_lamps[best_idx[i]]
			lt.global_position = Vector3(lp.x, lp.y + LAMP_HEAD_HEIGHT, lp.z)
			lt.light_energy = e
			lt.visible = true
		else:
			lt.visible = false
