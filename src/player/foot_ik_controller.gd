class_name NovaraFootIK
extends SkeletonModifier3D
## Foot IK, Ground Alignment, Pelvis Drop & Foot Locking (Shadows of Novara v0.15.0).
## Selectively adapted from ItsAshn/godot-motion-matching `MMIK.two_bone` & `MMFootIK` (MIT License)
## for Godot 4.7 SkeletonModifier3D. Compatible with BOTH Microsoft Rocketbox (Bip01) and all 8
## Vinish.dev rigged citizens (Hips/UpperLeg/LowerLeg/Foot) without replacing existing animations!

@export var foot_locking: bool = true
@export var ground_alignment: bool = true
@export_flags_3d_physics var collision_mask: int = 1
@export var lock_release_distance: float = 0.22
@export var unlock_halflife: float = 0.06
@export var max_lock_speed: float = 3.2
@export var max_pelvis_offset: float = 0.32
@export var max_foot_offset: float = 0.38
@export var ground_smoothing: float = 18.0
@export var stance_height_threshold: float = 0.14
@export var ray_up: float = 0.55
@export var ray_down: float = 0.75
@export var fade_time: float = 0.14

var _body: CharacterBody3D = null
var _legs: Array[Dictionary] = []
var _hips: int = -1
var _pelvis_offset: float = 0.0
var _weight: float = 1.0
var _ok: bool = false
var _last_locked_count: int = 0
var _last_ground_offsets: Vector2 = Vector2.ZERO
var _max_foot_slide_error: float = 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	call_deferred("_setup_bones")

func _setup_bones() -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null:
		return
	var n: Node = skel
	while n != null and _body == null:
		_body = n as CharacterBody3D
		n = n.get_parent()

	_hips = _find_first_bone(skel, ["Bip01 Pelvis", "Hips", "mixamorig:Hips", "pelvis", "hips"])
	var l_thigh: int = _find_first_bone(skel, ["Bip01 L Thigh", "UpperLeg_L", "LeftUpLeg", "thigh.l"])
	var l_calf: int = _find_first_bone(skel, ["Bip01 L Calf", "LowerLeg_L", "LeftLeg", "shin.l"])
	var l_foot: int = _find_first_bone(skel, ["Bip01 L Foot", "Foot_L", "LeftFoot", "foot.l"])
	var r_thigh: int = _find_first_bone(skel, ["Bip01 R Thigh", "UpperLeg_R", "RightUpLeg", "thigh.r"])
	var r_calf: int = _find_first_bone(skel, ["Bip01 R Calf", "LowerLeg_R", "RightLeg", "shin.r"])
	var r_foot: int = _find_first_bone(skel, ["Bip01 R Foot", "Foot_R", "RightFoot", "foot.r"])

	if l_thigh < 0 or l_calf < 0 or l_foot < 0 or r_thigh < 0 or r_calf < 0 or r_foot < 0:
		return

	_legs = [
		_make_leg(l_thigh, l_calf, l_foot, true),
		_make_leg(r_thigh, r_calf, r_foot, false),
	]
	_ok = true

static func _make_leg(thigh: int, calf: int, foot: int, is_left: bool) -> Dictionary:
	return {
		"thigh": thigh, "calf": calf, "foot": foot, "left": is_left,
		"locked": false, "lock_pos": Vector3.ZERO,
		"offset": Vector3.ZERO, "offset_vel": Vector3.ZERO,
		"ground": 0.0, "prev_world": Vector3.ZERO, "has_prev": false,
	}

static func _find_first_bone(skel: Skeleton3D, candidates: Array[String]) -> int:
	for c: String in candidates:
		var idx: int = skel.find_bone(c)
		if idx >= 0:
			return idx
	for i: int in range(skel.get_bone_count()):
		var bn: String = skel.get_bone_name(i).to_lower()
		for c: String in candidates:
			if bn == c.to_lower():
				return i
	return -1

func is_setup_ok() -> bool:
	return _ok

func get_pelvis_offset() -> float:
	return _pelvis_offset

func get_locked_foot_count() -> int:
	return _last_locked_count

func get_foot_ground_offsets() -> Vector2:
	return _last_ground_offsets

func get_max_foot_slide_error() -> float:
	return _max_foot_slide_error

func _process_modification_with_delta(delta: float) -> void:
	if Engine.is_editor_hint() or not _ok or delta <= 0.0:
		return
	var skel: Skeleton3D = get_skeleton()
	if skel == null or not skel.is_inside_tree():
		return
	var xf: Transform3D = skel.global_transform
	var inv: Transform3D = xf.affine_inverse()
	var model_y: float = _body.global_position.y if _body != null else xf.origin.y

	var grounded: bool = _body == null or _body.is_on_floor()
	var target_w: float = 1.0 if grounded else 0.0
	_weight = move_toward(_weight, target_w, delta / maxf(fade_time, 0.001))
	if _weight <= 0.001:
		_last_locked_count = 0
		return

	var hspeed: float = Vector2(_body.velocity.x, _body.velocity.z).length() if _body != null else 0.0
	var world3d: World3D = skel.get_world_3d()
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state if (ground_alignment and world3d != null) else null

	var anim_feet: Array[Vector3] = []
	var targets: Array[Vector3] = []
	var offsets_y: Array[float] = []
	var locked_cnt: int = 0
	var excl: Array[RID] = []
	if _body != null:
		excl.append(_body.get_rid())

	for li: int in range(_legs.size()):
		var leg: Dictionary = _legs[li]
		var fw: Vector3 = xf * skel.get_bone_global_pose(int(leg["foot"])).origin
		anim_feet.append(fw)

		var g: float = 0.0
		if space != null:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				fw + Vector3.UP * ray_up, fw + Vector3.DOWN * ray_down, collision_mask
			)
			q.exclude = excl
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				g = clampf((hit["position"] as Vector3).y - model_y, -max_foot_offset, max_foot_offset)
		leg["ground"] = lerpf(float(leg["ground"]), g, 1.0 - exp(-ground_smoothing * delta))
		var grounded_foot: Vector3 = fw + Vector3.UP * float(leg["ground"])

		# Kinematic stance contact detection (foot close to ground plane -> lock foot in world space!)
		var foot_rel_y: float = fw.y - model_y
		var contact: bool = foot_locking and _weight > 0.95 and hspeed <= max_lock_speed and foot_rel_y <= stance_height_threshold
		var off_v: Vector3 = leg["offset"] as Vector3
		var off_vel: Vector3 = leg["offset_vel"] as Vector3

		if bool(leg["locked"]):
			var lp: Vector3 = leg["lock_pos"] as Vector3
			lp.y = grounded_foot.y
			var drift: float = Vector2(lp.x - grounded_foot.x, lp.z - grounded_foot.z).length()
			if not contact or drift > lock_release_distance:
				leg["locked"] = false
				off_v = lp - grounded_foot
				off_vel = Vector3.ZERO
			else:
				leg["lock_pos"] = lp
				off_v = lp - grounded_foot
				locked_cnt += 1
		elif contact:
			leg["locked"] = true
			leg["lock_pos"] = grounded_foot + off_v
			locked_cnt += 1

		if not bool(leg["locked"]):
			var dec: Array[Vector3] = _decay_spring_v3(off_v, off_vel, unlock_halflife, delta)
			off_v = dec[0]
			off_vel = dec[1]

		leg["offset"] = off_v
		leg["offset_vel"] = off_vel
		var target: Vector3 = grounded_foot + off_v
		if bool(leg["locked"]) and bool(leg["has_prev"]):
			var prev_p: Vector3 = leg["prev_world"] as Vector3
			var slide_d: float = Vector2(target.x - prev_p.x, target.z - prev_p.z).length()
			_max_foot_slide_error = maxf(_max_foot_slide_error, slide_d)
		leg["prev_world"] = target
		leg["has_prev"] = true
		targets.append(target)
		offsets_y.append(target.y - fw.y)

	_last_locked_count = locked_cnt
	if offsets_y.size() >= 2:
		_last_ground_offsets = Vector2(offsets_y[0], offsets_y[1])

	# Drop pelvis so lower foot can comfortably reach uneven sidewalk/curb elevations
	var want_pelvis: float = 0.0
	if ground_alignment and offsets_y.size() >= 2:
		want_pelvis = clampf(minf(minf(offsets_y[0], offsets_y[1]), 0.0), -max_pelvis_offset, 0.0)
	_pelvis_offset = lerpf(_pelvis_offset, want_pelvis * _weight, 1.0 - exp(-delta * 14.0))
	if _hips >= 0 and absf(_pelvis_offset) > 0.0005:
		var d_skel: Vector3 = inv.basis * (Vector3.UP * _pelvis_offset)
		var hp: int = skel.get_bone_parent(_hips)
		var local_d: Vector3 = d_skel
		if hp >= 0:
			local_d = skel.get_bone_global_pose(hp).basis.inverse() * d_skel
		skel.set_bone_pose_position(_hips, skel.get_bone_pose_position(_hips) + local_d)

	# Solve analytic two-bone leg IK (adapted from MMIK.two_bone, MIT)
	var fwd_w: Vector3 = -_body.global_basis.z if _body != null else xf.basis.z
	var fwd_skel: Vector3 = (inv.basis * fwd_w).normalized()
	for i: int in range(_legs.size()):
		var leg: Dictionary = _legs[i]
		var t: Vector3 = anim_feet[i].lerp(targets[i], _weight)
		_two_bone_ik(skel, int(leg["thigh"]), int(leg["calf"]), int(leg["foot"]), inv * t, fwd_skel)

static func _decay_spring_v3(x: Vector3, v: Vector3, halflife: float, dt: float) -> Array[Vector3]:
	var y: float = (4.0 * 0.69314718056) / maxf(halflife, 1e-5)
	var j1: Vector3 = v + x * y
	var eydt: float = exp(-y * dt)
	return [eydt * (x + j1 * dt), eydt * (v - j1 * y * dt)]

static func _two_bone_ik(skel: Skeleton3D, ia: int, ib: int, ic: int, target: Vector3, bend_hint: Vector3) -> void:
	var ta: Transform3D = skel.get_bone_global_pose(ia)
	var tb: Transform3D = skel.get_bone_global_pose(ib)
	var tc: Transform3D = skel.get_bone_global_pose(ic)
	var a: Vector3 = ta.origin
	var b: Vector3 = tb.origin
	var c: Vector3 = tc.origin
	var c_gr: Quaternion = tc.basis.get_rotation_quaternion()
	if c.distance_to(target) > 0.0002:
		var a_gr: Quaternion = ta.basis.get_rotation_quaternion()
		var b_gr: Quaternion = tb.basis.get_rotation_quaternion()
		var lab: float = (b - a).length()
		var lcb: float = (c - b).length()
		if lab < 0.01 or lcb < 0.01:
			return
		var lat: float = clampf((target - a).length(), 0.01, (lab + lcb) * 0.999)
		var ac: Vector3 = (c - a).normalized()
		var ab: Vector3 = (b - a).normalized()
		var ba: Vector3 = (a - b).normalized()
		var bc: Vector3 = (c - b).normalized()
		var at: Vector3 = (target - a).normalized()
		var ac_ab_0: float = acos(clampf(ac.dot(ab), -1.0, 1.0))
		var ba_bc_0: float = acos(clampf(ba.dot(bc), -1.0, 1.0))
		var ac_at_0: float = acos(clampf(ac.dot(at), -1.0, 1.0))
		var ac_ab_1: float = acos(clampf((lcb * lcb - lab * lab - lat * lat) / (-2.0 * lab * lat), -1.0, 1.0))
		var ba_bc_1: float = acos(clampf((lat * lat - lab * lab - lcb * lcb) / (-2.0 * lab * lcb), -1.0, 1.0))
		var bend: Vector3 = (b - a) - ac * (b - a).dot(ac)
		var d: Vector3 = bend + bend_hint.normalized() * (lab * 0.05)
		var axis0: Vector3 = ac.cross(d)
		if axis0.length_squared() < 1e-10:
			return
		axis0 = axis0.normalized()
		var axis1: Vector3 = (c - a).cross(target - a)
		var r2: Quaternion = Quaternion.IDENTITY
		if axis1.length_squared() > 1e-10:
			r2 = Quaternion(a_gr.inverse() * axis1.normalized(), ac_at_0)
		var r0: Quaternion = Quaternion(a_gr.inverse() * axis0, ac_ab_1 - ac_ab_0)
		var r1: Quaternion = Quaternion(b_gr.inverse() * axis0, ba_bc_1 - ba_bc_0)
		skel.set_bone_pose_rotation(ia, (skel.get_bone_pose_rotation(ia) * (r0 * r2)).normalized())
		skel.set_bone_pose_rotation(ib, (skel.get_bone_pose_rotation(ib) * r1).normalized())
	var new_b_g: Quaternion = skel.get_bone_global_pose(ib).basis.get_rotation_quaternion()
	skel.set_bone_pose_rotation(ic, (new_b_g.inverse() * c_gr).normalized())
