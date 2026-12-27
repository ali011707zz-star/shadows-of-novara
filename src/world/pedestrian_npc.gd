class_name PedestrianNPC
extends Node3D
## Walking Rocketbox citizen NPC patrolling Novara sidewalks with panic flee & distance throttling.

const ROCKETBOX_SCENE: PackedScene = preload("res://src/assets/mit/rocketbox/male_adult_01.glb")
const WALK_SPEED: float = 1.42
const FLEE_SPEED: float = 3.95
const ACTIVE_DIST_SQ: float = 78.0 * 78.0

var _route: PackedVector3Array = PackedVector3Array()
var _wp_idx: int = 0
var _outfit_tint: Color = Color.WHITE
var _visual_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _flee_timer: float = 0.0
var _flee_dir: Vector3 = Vector3.ZERO
var _hit_cd: float = 0.0

func configure(route: PackedVector3Array, start_wp: int, outfit_tint: Color) -> void:
	_route = route
	_wp_idx = start_wp % maxi(route.size(), 1)
	_outfit_tint = outfit_tint

func _ready() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var model: Node3D = ROCKETBOX_SCENE.instantiate() as Node3D
	model.name = "RocketboxModel"
	model.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_visual_root.add_child(model)
	_apply_outfit_tint(model)
	_anim_player = RocketboxAnimator.setup_avatar(model)
	_play_anim("ual_walk", 0.0, 1.0)

func _apply_outfit_tint(root_node: Node) -> void:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			mi.visibility_range_end = 92.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var mat: Material = mi.get_active_material(si)
					if mat is StandardMaterial3D:
						var nm: String = (mat.resource_name + " " + mi.name).to_lower()
						if "head" not in nm and "face" not in nm and "hair" not in nm and "eye" not in nm:
							var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
							dup.albedo_color = dup.albedo_color * _outfit_tint
							mi.set_surface_override_material(si, dup)
		for child: Node in n.get_children():
			stack.append(child)

func _physics_process(delta: float) -> void:
	if _route.size() < 2:
		return
	if _hit_cd > 0.0:
		_hit_cd = maxf(_hit_cd - delta, 0.0)

	# Distance throttle: freeze distant citizens cleanly for high mobile FPS.
	var viewer: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	if viewer != null and is_instance_valid(viewer):
		var dsq: float = global_position.distance_squared_to(viewer.global_position)
		if dsq > ACTIVE_DIST_SQ:
			if _anim_player != null and _anim_player.is_playing():
				_anim_player.pause()
			return
		elif _anim_player != null and not _anim_player.is_playing():
			_anim_player.play()

		# Check speeding player vehicle proximity for realistic flee / collision reaction.
		if GameManager.is_driving() and viewer is RigidBody3D:
			var v_speed: float = (viewer as RigidBody3D).linear_velocity.length()
			if dsq < 4.5 * 4.5 and v_speed > 5.0 and _hit_cd <= 0.0:
				_hit_cd = 5.0
				_flee_timer = 4.5
				var away: Vector3 = global_position - viewer.global_position
				away.y = 0.0
				_flee_dir = away.normalized() if away.length_squared() > 0.01 else Vector3.RIGHT
				EventBus.crime_committed.emit(1, "إصابة أحد المارة")
			elif dsq < 7.2 * 7.2 and v_speed > 4.2 and _flee_timer <= 0.0:
				_flee_timer = 2.6
				var away: Vector3 = global_position - viewer.global_position
				away.y = 0.0
				_flee_dir = away.normalized() if away.length_squared() > 0.01 else Vector3.RIGHT

	var move_dir: Vector3 = Vector3.ZERO
	var spd: float = WALK_SPEED
	if _flee_timer > 0.0:
		_flee_timer = maxf(_flee_timer - delta, 0.0)
		move_dir = _flee_dir
		spd = FLEE_SPEED
		_play_anim("sprint", 0.14, 1.0)
	else:
		var target: Vector3 = _route[_wp_idx]
		var to_wp: Vector3 = Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
		if to_wp.length() < 1.2:
			_wp_idx = (_wp_idx + 1) % _route.size()
			target = _route[_wp_idx]
			to_wp = Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
		if to_wp.length_squared() > 0.001:
			move_dir = to_wp.normalized()
		_play_anim("ual_walk", 0.16, 1.0)

	if move_dir.length_squared() > 0.001:
		global_position += move_dir * spd * delta
		global_position.y = 0.12
		var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, minf(8.5 * delta, 1.0))

func _play_anim(clip: String, blend: float, rate: float) -> void:
	if _anim_player == null or not _anim_player.has_animation(clip):
		return
	if _current_anim == clip:
		_anim_player.speed_scale = rate
		return
	_current_anim = clip
	_anim_player.speed_scale = rate
	_anim_player.play(clip, blend)

## Called by shared RocketboxAnimator footstep tracks (kept silent for background NPCs).
func on_anim_footstep() -> void:
	pass
