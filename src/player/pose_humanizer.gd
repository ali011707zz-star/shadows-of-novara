class_name PoseHumanizer
extends RefCounted
## Anatomical pose refinement for Rocketbox retargeted clips:
## - Upright athletic Sprint & Jog with symmetric centered arm swing (fixes UAL1 hunch & arm bias).
## - Natural compact Jump arms/hands beside waist (no zombie reach or spider-splay).
## - Head/spine doorway duck for Car Enter/Exit + exact palm-inward twist & finger curl tracks.

const FINGER_GROUPS: Array[String] = ["Finger1", "Finger2", "Finger3", "Finger4"]


static func humanize_pose(
	src_name: String,
	t_norm: float,
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary) -> void:
	if src_name == "Walk":
		_humanize_walk(solved_g, rb_rest_g_inv, rb_dir_rest)
	elif src_name == "Sprint" or src_name == "Jog_Fwd":
		_humanize_run(src_name, solved_g, rb_rest_g_inv, rb_dir_rest)
	elif src_name == "Jump_Start":
		_humanize_jump_start(t_norm, solved_g, rb_rest_g_inv, rb_dir_rest)
	elif src_name == "Jump":
		_humanize_jump_air(t_norm, solved_g, rb_rest_g_inv, rb_dir_rest)
	elif src_name == "Jump_Land":
		_humanize_jump_land(solved_g, rb_rest_g_inv, rb_dir_rest)
	elif src_name == "Sitting_Enter" or src_name == "Sitting_Exit":
		_humanize_car_transition(src_name, t_norm, solved_g, rb_rest_g_inv, rb_dir_rest)
	elif src_name == "Driving":
		_humanize_driving(solved_g, rb_rest_g_inv, rb_dir_rest)
	_align_wrists_and_palms(src_name, solved_g, rb_rest_g_inv, rb_dir_rest)


static func _humanize_walk(
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary) -> void:
	for side: float in [1.0, -1.0]:
		var prefix: String = "Bip01 L " if side > 0.0 else "Bip01 R "
		var u_name: String = prefix + "UpperArm"
		var f_name: String = prefix + "Forearm"
		if not solved_g.has(u_name) or not solved_g.has(f_name):
			continue
		var raw_u: Vector3 = get_bone_dir_global(solved_g, rb_rest_g_inv, rb_dir_rest, u_name)
		var swing_z: float = clampf(raw_u.z, -0.34, 0.36)
		var out_x: float = side * clampf(absf(raw_u.x), 0.11, 0.19)
		var y_u: float = -sqrt(maxf(0.25, 1.0 - swing_z * swing_z - out_x * out_x))
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, u_name, Vector3(out_x, y_u, swing_z).normalized(), 0.85)
		var phase: float = clampf((swing_z + 0.34) / 0.70, 0.0, 1.0)
		var fore_z: float = lerpf(swing_z + 0.14, swing_z + 0.32, phase)
		var fore_x: float = side * lerpf(0.09, 0.03, phase)
		var fore_y: float = -sqrt(maxf(0.22, 1.0 - clampf(fore_z * fore_z + fore_x * fore_x, 0.0, 0.78)))
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, f_name, Vector3(fore_x, fore_y, fore_z).normalized(), 0.80)


static func _humanize_run(
	src_name: String,
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary) -> void:
	var is_sprint: bool = src_name == "Sprint"
	# Un-hunch UAL1 Sprint's excessive forward spine lean across all upper-body global bones.
	var spine_unhunch: Dictionary = {
		"Bip01 Spine": -6.0 if is_sprint else -2.0,
		"Bip01 Spine1": -14.0 if is_sprint else -5.0,
		"Bip01 Spine2": -16.0 if is_sprint else -6.0,
		"Bip01 Neck": -14.0 if is_sprint else -5.0,
		"Bip01 Head": -12.0 if is_sprint else -4.0,
	}
	for sb: String in spine_unhunch.keys():
		if solved_g.has(sb):
			var uq: Quaternion = Quaternion(Vector3.RIGHT, deg_to_rad(float(spine_unhunch[sb])))
			solved_g[sb] = (uq * (solved_g[sb] as Quaternion)).normalized()

	# UAL1 Sprint/Jog raw upper-arm Z oscillates around -0.50/-0.43; recenter to [-1..+1] for true symmetric swing!
	var center_z: float = -0.50 if is_sprint else -0.43
	var amp_z: float = 0.42 if is_sprint else 0.48
	var back_z: float = -0.56 if is_sprint else -0.44
	var fwd_z: float = 0.42 if is_sprint else 0.34
	for side: float in [1.0, -1.0]:
		var prefix: String = "Bip01 L " if side > 0.0 else "Bip01 R "
		var u_name: String = prefix + "UpperArm"
		var f_name: String = prefix + "Forearm"
		if not solved_g.has(u_name) or not solved_g.has(f_name):
			continue
		var raw_u: Vector3 = get_bone_dir_global(solved_g, rb_rest_g_inv, rb_dir_rest, u_name)
		var swing_sig: float = clampf((raw_u.z - center_z) / amp_z, -1.0, 1.0)
		var phase: float = (swing_sig + 1.0) * 0.5
		var swing_z: float = lerpf(back_z, fwd_z, phase)
		var out_x: float = side * (0.14 if is_sprint else 0.13)
		var y_u: float = -sqrt(maxf(0.28, 1.0 - swing_z * swing_z - out_x * out_x))
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, u_name, Vector3(out_x, y_u, swing_z).normalized(), 1.0)
		# Natural bent runner elbow: drops past hip on backswing, rises smoothly to lower ribs on upswing.
		var y_f: float = lerpf(-0.62, 0.12 if is_sprint else 0.02, phase)
		var x_f: float = side * lerpf(0.05, -0.09, phase)
		var z_f: float = lerpf(0.76, 0.95, phase)
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, f_name, Vector3(x_f, y_f, z_f).normalized(), 1.0)


static func _humanize_jump_start(
	t_norm: float,
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary) -> void:
	var p: float = clampf(t_norm * 1.35, 0.0, 1.0)
	# Compact athletic takeoff: lead right arm drives gently forward-down, left trails beside hip.
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R UpperArm", Vector3(-0.16, lerpf(-0.92, -0.84, p), lerpf(-0.18, 0.30, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Forearm", Vector3(-0.06, lerpf(-0.76, -0.36, p), lerpf(0.62, 0.86, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L UpperArm", Vector3(0.18, lerpf(-0.92, -0.86, p), lerpf(0.08, -0.22, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Forearm", Vector3(0.06, lerpf(-0.78, -0.64, p), lerpf(0.58, 0.72, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Thigh", Vector3(0.04, lerpf(-0.92, -0.74, p), lerpf(0.20, 0.60, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Calf", Vector3(0.02, -0.82, lerpf(-0.18, -0.52, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Thigh", Vector3(-0.04, lerpf(-0.96, -0.92, p), lerpf(-0.06, -0.22, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Calf", Vector3(-0.02, -0.88, lerpf(-0.14, -0.42, p)), 1.0)


static func _humanize_jump_air(
	t_norm: float,
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary) -> void:
	# Natural athletic airborne balance: bent arms close beside waist/hips (ZERO outstretched zombie arms!).
	var sway: float = cos(t_norm * TAU)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R UpperArm", Vector3(-0.17, -0.86 + 0.03 * sway, 0.24 + 0.06 * sway), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Forearm", Vector3(-0.05, -0.46 + 0.05 * sway, 0.84), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L UpperArm", Vector3(0.19, -0.88 - 0.03 * sway, -0.18 - 0.06 * sway), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Forearm", Vector3(0.05, -0.68 - 0.04 * sway, 0.68), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Thigh", Vector3(0.04, -0.78, 0.46 + 0.14 * sway), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Calf", Vector3(0.02, -0.82, -0.52), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Thigh", Vector3(-0.04, -0.94, -0.20 - 0.09 * sway), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Calf", Vector3(-0.02, -0.86, -0.46), 1.0)


static func _humanize_jump_land(
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary) -> void:
	for side: float in [1.0, -1.0]:
		var prefix: String = "Bip01 L " if side > 0.0 else "Bip01 R "
		var raw_u: Vector3 = get_bone_dir_global(solved_g, rb_rest_g_inv, rb_dir_rest, prefix + "UpperArm")
		var u_clamped: Vector3 = Vector3(side * clampf(absf(raw_u.x), 0.13, 0.21), minf(raw_u.y, -0.84), clampf(raw_u.z, -0.10, 0.28))
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, prefix + "UpperArm", u_clamped, 1.0)
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, prefix + "Forearm", Vector3(side * 0.06, -0.74, 0.62), 0.92)
	for lprefix: String in ["Bip01 L ", "Bip01 R "]:
		var raw_t: Vector3 = get_bone_dir_global(solved_g, rb_rest_g_inv, rb_dir_rest, lprefix + "Thigh")
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, lprefix + "Thigh", Vector3(clampf(raw_t.x, -0.09, 0.09), minf(raw_t.y, -0.74), clampf(raw_t.z, -0.30, 0.58)), 1.0)


static func _humanize_car_transition(
	src_name: String,
	t_norm: float,
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary) -> void:
	# Genuine roof-clearance bow of upper torso & head while crossing the hatchback doorframe.
	var win_lo: float = 0.14 if src_name == "Sitting_Enter" else 0.10
	var win_hi: float = 0.78 if src_name == "Sitting_Enter" else 0.76
	if t_norm >= win_lo and t_norm <= win_hi:
		var u: float = (t_norm - win_lo) / maxf(win_hi - win_lo, 0.01)
		var bow: float = sin(u * PI)
		var bow_map: Dictionary = {"Bip01 Spine": 8.0, "Bip01 Spine1": 16.0, "Bip01 Spine2": 20.0, "Bip01 Neck": 22.0, "Bip01 Head": 20.0}
		for bb: String in bow_map.keys():
			if solved_g.has(bb):
				solved_g[bb] = (Quaternion(Vector3.RIGHT, deg_to_rad(float(bow_map[bb]) * bow)) * (solved_g[bb] as Quaternion)).normalized()
	# Keep elbows tucked cleanly inside the doorway opening so arms never clip pillars.
	for side: float in [1.0, -1.0]:
		var prefix: String = "Bip01 L " if side > 0.0 else "Bip01 R "
		var u_name: String = prefix + "UpperArm"
		if solved_g.has(u_name):
			var raw_u: Vector3 = get_bone_dir_global(solved_g, rb_rest_g_inv, rb_dir_rest, u_name)
			var tucked: Vector3 = Vector3(side * clampf(absf(raw_u.x), 0.10, 0.22), minf(raw_u.y, -0.68), clampf(raw_u.z, -0.35, 0.45))
			aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, u_name, tucked, 0.85)


static func _humanize_driving(
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary) -> void:
	# Seated 9-and-3 steering-wheel grip aligned to novara_hatch Steering_Wheel_Mesh (-0.36, 1.04, -0.35).
	for side: float in [1.0, -1.0]:
		var prefix: String = "Bip01 L " if side > 0.0 else "Bip01 R "
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, prefix + "UpperArm", Vector3(side * 0.16, -0.58, 0.80), 0.72)
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, prefix + "Forearm", Vector3(-side * 0.10, 0.08, 0.98), 0.76)


static func _align_wrists_and_palms(
	src_name: String,
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary) -> void:
	for side: float in [1.0, -1.0]:
		var prefix: String = "Bip01 L " if side > 0.0 else "Bip01 R "
		var f_name: String = prefix + "Forearm"
		var h_name: String = prefix + "Hand"
		if not (solved_g.has(f_name) and solved_g.has(h_name) and rb_dir_rest.has(f_name) and rb_dir_rest.has(h_name)):
			continue
		var fore_dir: Vector3 = get_bone_dir_global(solved_g, rb_rest_g_inv, rb_dir_rest, f_name)
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, h_name, fore_dir, 1.0)
		var q_h: Quaternion = solved_g[h_name] as Quaternion
		var palm_cur: Vector3 = Basis(q_h).y.normalized()
		var palm_tgt: Vector3 = _desired_palm_target(src_name, side)
		var palm_cur_p: Vector3 = palm_cur - fore_dir * palm_cur.dot(fore_dir)
		var palm_tgt_p: Vector3 = palm_tgt - fore_dir * palm_tgt.dot(fore_dir)
		if palm_cur_p.length_squared() > 0.005 and palm_tgt_p.length_squared() > 0.005:
			var twist_q: Quaternion = shortest_arc(palm_cur_p.normalized(), palm_tgt_p.normalized())
			solved_g[h_name] = (twist_q * q_h).normalized()


static func _desired_palm_target(src_name: String, side: float) -> Vector3:
	match src_name:
		"Walk":
			return Vector3(-side, -0.14, 0.10).normalized()
		"Jog_Fwd", "Sprint":
			return Vector3(-side, -0.08, 0.06).normalized()
		"Jump_Start", "Jump", "Jump_Land":
			return Vector3(-side * 0.92, -0.28, 0.10).normalized()
		"Driving":
			return Vector3(-side * 0.78, -0.58, -0.18).normalized()
		_:
			return Vector3(-side * 0.90, -0.32, 0.12).normalized()


static func add_finger_curl_tracks(anim: Animation, rb_sk: Skeleton3D, clip_key: String) -> void:
	if anim == null or rb_sk == null:
		return
	var profile: Dictionary = _get_finger_curl_profile(clip_key)
	var base_deg: float = float(profile["base"])
	var mid_deg: float = float(profile["mid"])
	var tip_deg: float = float(profile["tip"])
	var thumb_deg: float = float(profile["thumb"])
	var end_t: float = maxf(anim.length, 0.05)
	for side_prefix: String in ["Bip01 L ", "Bip01 R "]:
		for fi: int in range(FINGER_GROUPS.size()):
			var fname: String = FINGER_GROUPS[fi]
			var cascade: float = 1.0 + float(fi) * 0.10
			_add_curl_track(anim, rb_sk, side_prefix + fname, deg_to_rad(base_deg * cascade), end_t)
			_add_curl_track(anim, rb_sk, side_prefix + fname + "1", deg_to_rad(mid_deg * cascade), end_t)
			_add_curl_track(anim, rb_sk, side_prefix + fname + "2", deg_to_rad(tip_deg * cascade), end_t)
		_add_curl_track(anim, rb_sk, side_prefix + "Finger0", deg_to_rad(-thumb_deg * 0.45), end_t)
		_add_curl_track(anim, rb_sk, side_prefix + "Finger01", deg_to_rad(-thumb_deg * 0.75), end_t)
		_add_curl_track(anim, rb_sk, side_prefix + "Finger02", deg_to_rad(-thumb_deg * 0.55), end_t)


static func _get_finger_curl_profile(clip_key: String) -> Dictionary:
	match clip_key:
		"Sprint":
			return {"base": 44.0, "mid": 56.0, "tip": 38.0, "thumb": 20.0}
		"Jog_Fwd":
			return {"base": 36.0, "mid": 46.0, "tip": 30.0, "thumb": 18.0}
		"Driving":
			return {"base": 56.0, "mid": 70.0, "tip": 46.0, "thumb": 28.0}
		"Jump_Start", "Jump", "Jump_Land":
			return {"base": 22.0, "mid": 28.0, "tip": 18.0, "thumb": 12.0}
		"Walk", "idle", "idle_breathe":
			return {"base": 18.0, "mid": 24.0, "tip": 16.0, "thumb": 10.0}
		_:
			return {"base": 22.0, "mid": 28.0, "tip": 18.0, "thumb": 12.0}


static func _add_curl_track(anim: Animation, rb_sk: Skeleton3D, bname: String, curl_rad: float, end_t: float) -> void:
	var bi: int = rb_sk.find_bone(bname)
	if bi == -1:
		return
	var np: NodePath = NodePath("Bip01/Skeleton3D:" + bname)
	if anim.find_track(np, Animation.TYPE_ROTATION_3D) != -1:
		return
	var rest_q: Quaternion = rb_sk.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion()
	var curled_q: Quaternion = (rest_q * Quaternion(Vector3.BACK, curl_rad)).normalized()
	var ti: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(ti, np)
	anim.track_insert_key(ti, 0.0, curled_q)
	anim.track_insert_key(ti, end_t, curled_q)


static func aim_bone_global(
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary,
	rname: String,
	desired_dir: Vector3,
	blend: float = 1.0) -> void:
	if not solved_g.has(rname) or not rb_dir_rest.has(rname):
		return
	var q_cur: Quaternion = solved_g[rname] as Quaternion
	var d_cur: Vector3 = (q_cur * (rb_rest_g_inv[rname] as Quaternion) * (rb_dir_rest[rname] as Vector3)).normalized()
	var d_tgt: Vector3 = d_cur.lerp(desired_dir.normalized(), blend).normalized()
	if d_tgt.length_squared() < 0.0001:
		return
	solved_g[rname] = (shortest_arc(d_cur, d_tgt) * q_cur).normalized()


static func get_bone_dir_global(
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary,
	rname: String) -> Vector3:
	return ((solved_g[rname] as Quaternion) * (rb_rest_g_inv[rname] as Quaternion) * (rb_dir_rest[rname] as Vector3)).normalized()


static func shortest_arc(from_dir: Vector3, to_dir: Vector3) -> Quaternion:
	var d: float = clampf(from_dir.dot(to_dir), -1.0, 1.0)
	if d > 0.9999:
		return Quaternion.IDENTITY
	if d < -0.9999:
		var ortho: Vector3 = Vector3.UP.cross(from_dir)
		if ortho.length_squared() < 0.0001:
			ortho = Vector3.RIGHT.cross(from_dir)
		return Quaternion(ortho.normalized(), PI)
	return Quaternion(from_dir.cross(to_dir).normalized(), acos(d)).normalized()
