class_name WaypointBeacon
extends Node3D
## Glowing 3D Cyan GPS Waypoint beam spawned when the player taps a custom destination on the Full Map.

const ARRIVAL_RADIUS_M: float = 11.0

var _beam_root: Node3D = null
var _ring: MeshInstance3D = null
var _pulse: float = 0.0
var _active: bool = false
var _target_pos: Vector3 = Vector3.ZERO

func _ready() -> void:
	_build_mesh()
	EventBus.custom_waypoint_set.connect(_on_waypoint_set)
	EventBus.custom_waypoint_cleared.connect(_on_waypoint_cleared)

func is_active() -> bool:
	return _active

func get_target_pos() -> Vector3:
	return _target_pos

func _build_mesh() -> void:
	_beam_root = Node3D.new()
	_beam_root.name = "CyanWaypointBeam"
	_beam_root.visible = false
	add_child(_beam_root)

	var col_mat: StandardMaterial3D = StandardMaterial3D.new()
	col_mat.albedo_color = Color(0.18, 0.88, 1.0, 0.28)
	col_mat.emission_enabled = true
	col_mat.emission = Color(0.18, 0.86, 1.0)
	col_mat.emission_energy_multiplier = 2.2
	col_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	col_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 2.2
	cyl.bottom_radius = 2.2
	cyl.height = 24.0
	cyl.radial_segments = 18
	var beam: MeshInstance3D = MeshInstance3D.new()
	beam.mesh = cyl
	beam.position = Vector3(0.0, 12.0, 0.0)
	beam.material_override = col_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_root.add_child(beam)

	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.24, 0.92, 1.0, 0.88)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.24, 0.92, 1.0)
	ring_mat.emission_energy_multiplier = 3.0
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 2.0
	torus.outer_radius = 2.55
	_ring = MeshInstance3D.new()
	_ring.mesh = torus
	_ring.position = Vector3(0.0, 0.48, 0.0)
	_ring.material_override = ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_root.add_child(_ring)

func _on_waypoint_set(world_pos: Vector3) -> void:
	_target_pos = Vector3(world_pos.x, 0.15, world_pos.z)
	_active = true
	_beam_root.global_position = _target_pos
	_beam_root.visible = true

func _on_waypoint_cleared() -> void:
	_active = false
	_beam_root.visible = false

func _physics_process(delta: float) -> void:
	if not _active:
		return
	_pulse += delta * 3.0
	if _ring != null:
		var sc: float = 1.0 + sin(_pulse) * 0.10
		_ring.scale = Vector3(sc, 1.0, sc)
	var actor: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	if actor == null or not is_instance_valid(actor):
		return
	var flat_dist: float = Vector2(actor.global_position.x - _target_pos.x, actor.global_position.z - _target_pos.z).length()
	if flat_dist <= ARRIVAL_RADIUS_M:
		EventBus.custom_waypoint_cleared.emit()
		EventBus.notification_toast.emit("وصلت إلى وجهتك المحددة على الخريطة", Color(0.24, 0.90, 1.0))
