class_name VehicleDamage
extends Node3D
## Lightweight mobile-friendly vehicle damage, impact detection & hood smoke/spark FX.

const MAX_HEALTH: float = 100.0
const IMPACT_SPEED_THRESHOLD: float = 7.8

var health: float = MAX_HEALTH
var _prev_vel: Vector3 = Vector3.ZERO
var _smoke: CPUParticles3D = null
var _sparks: CPUParticles3D = null
var _impact_cd: float = 0.0

func _ready() -> void:
	position = Vector3(0.0, 0.92, -1.55)
	_build_particles()

func _build_particles() -> void:
	# Hood dark smoke (only emits when health < 55%).
	_smoke = CPUParticles3D.new()
	_smoke.name = "HoodSmoke"
	_smoke.emitting = false
	_smoke.amount = 14
	_smoke.lifetime = 1.4
	_smoke.direction = Vector3(0.0, 1.0, 0.25)
	_smoke.spread = 22.0
	_smoke.initial_velocity_min = 0.9
	_smoke.initial_velocity_max = 1.8
	_smoke.gravity = Vector3(0.0, 0.4, 0.0)
	var sm_mesh: SphereMesh = SphereMesh.new()
	sm_mesh.radius = 0.22
	sm_mesh.height = 0.44
	sm_mesh.radial_segments = 6
	sm_mesh.rings = 4
	var sm_mat: StandardMaterial3D = StandardMaterial3D.new()
	sm_mat.albedo_color = Color(0.18, 0.18, 0.20, 0.58)
	sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm_mesh.material = sm_mat
	_smoke.mesh = sm_mesh
	add_child(_smoke)

	# Engine critical fire sparks (only emits when health < 22%).
	_sparks = CPUParticles3D.new()
	_sparks.name = "EngineSparks"
	_sparks.emitting = false
	_sparks.amount = 10
	_sparks.lifetime = 0.65
	_sparks.direction = Vector3(0.0, 1.0, 0.0)
	_sparks.spread = 38.0
	_sparks.initial_velocity_min = 1.4
	_sparks.initial_velocity_max = 2.6
	_sparks.gravity = Vector3(0.0, -3.0, 0.0)
	var sp_mesh: BoxMesh = BoxMesh.new()
	sp_mesh.size = Vector3(0.08, 0.08, 0.08)
	var sp_mat: StandardMaterial3D = StandardMaterial3D.new()
	sp_mat.albedo_color = Color(1.0, 0.45, 0.12)
	sp_mat.emission_enabled = true
	sp_mat.emission = Color(1.0, 0.52, 0.14)
	sp_mat.emission_energy_multiplier = 3.2
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mesh.material = sp_mat
	_sparks.mesh = sp_mesh
	add_child(_sparks)

func tick_velocity(vel: Vector3, delta: float, is_player_driven: bool) -> float:
	if _impact_cd > 0.0:
		_impact_cd = maxf(_impact_cd - delta, 0.0)
	var delta_speed: float = (vel - _prev_vel).length()
	_prev_vel = vel
	if delta_speed > IMPACT_SPEED_THRESHOLD and _impact_cd <= 0.0:
		var dmg: float = clampf((delta_speed - IMPACT_SPEED_THRESHOLD) * 3.4, 4.0, 34.0)
		apply_damage(dmg, is_player_driven)
		_impact_cd = 0.45
		return dmg
	return 0.0

func apply_damage(amount: float, is_player_driven: bool = false) -> void:
	if amount <= 0.0:
		return
	health = clampf(health - amount, 0.0, MAX_HEALTH)
	_sync_fx()
	if is_player_driven:
		EventBus.vehicle_health_changed.emit(get_health_ratio(), is_smoking())
		if health <= 0.0:
			EventBus.notification_toast.emit("تعطل المحرك! عُد إلى مرآب سليم أو بدّل السيارة", Color(1.0, 0.35, 0.25))

func repair() -> void:
	health = MAX_HEALTH
	_prev_vel = Vector3.ZERO
	_sync_fx()

func get_health_ratio() -> float:
	return health / MAX_HEALTH

func is_smoking() -> bool:
	return health < 55.0

func is_disabled() -> bool:
	return health <= 0.5

func _sync_fx() -> void:
	if _smoke != null:
		_smoke.emitting = health < 55.0
	if _sparks != null:
		_sparks.emitting = health < 22.0

func set_health_ratio(ratio: float) -> void:
	health = clampf(ratio, 0.05, 1.0) * MAX_HEALTH
