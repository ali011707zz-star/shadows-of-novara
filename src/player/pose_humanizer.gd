class_name PoseHumanizer
extends RefCounted
## Anatomical pose refinement for Rocketbox retargeted clips:
## - Natural arm swing, shoulder tuck & torso lean across Walk, Jog, Sprint, Jump & Driving.
## - Exact wrist alignment & true anatomical palm-inward orientation derived from Rocketbox's
##   own hand basis (+Y = anatomical palm normal in Rocketbox rest pose).
## - Natural procedural finger curl tracks (Finger0..4 + phalanges) so hands never look like flat paddles.

const FINGER_GROUPS: Array[String] = ["Finger1", "Finger2", "Finger3", "Finger4"]


## Refines upper body, arms, legs, wrists, and exact anatomical palm roll in Rocketbox avatar space.
static func humanize_pose(
	src_name: String,
	t_norm: float,
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary
) -> void:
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
	elif src_name == "Driving":
		_humanize_driving(solved_g, rb_rest_g_inv, rb_dir_rest)

	_align_wrists_and_palms(src_name, solved_g, rb_rest_g_inv, rb_dir_rest)


static func _humanize_walk(
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary
) -> void:
	# Soften any UAL1 shoulder flare and enforce a relaxed ~16 deg natural elbow bend.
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
		var tgt_u: Vector3 = Vector3(out_x, y_u, swing_z).normalized()
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, u_name, tgt_u, 0.85)

		var phase: float = clampf((swing_z + 0.34) / 0.70, 0.0, 1.0)
		var fore_z: float = lerpf(swing_z + 0.16, swing_z + 0.36, phase)
		var fore_x: float = side * lerpf(0.09, 0.03, phase)
		var fore_y: float = -sqrt(maxf(0.18, 1.0 - clampf(fore_z * fore_z + fore_x * fore_x, 0.0, 0.82)))
		var tgt_f: Vector3 = Vector3(fore_x, fore_y, fore_z).normalized()
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, f_name, tgt_f, 0.82)


static func _humanize_run(
	src_name: String,
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary
) -> void:
	var is_sprint: bool = src_name == "Sprint"
	var max_z: float = 0.68 if is_sprint else 0.52
	# Subtle natural athletic forward torso lean on Spine1.
	if solved_g.has("Bip01 Spine1"):
		var lean_rad: float = deg_to_rad(8.5 if is_sprint else 4.5)
		var lean_q: Quaternion = Quaternion(Vector3.RIGHT, lean_rad)
		solved_g["Bip01 Spine1"] = (lean_q * (solved_g["Bip01 Spine1"] as Quaternion)).normalized()

	for side: float in [1.0, -1.0]:
		var prefix: String = "Bip01 L " if side > 0.0 else "Bip01 R "
		var u_name: String = prefix + "UpperArm"
		var f_name: String = prefix + "Forearm"
		if not solved_g.has(u_name) or not solved_g.has(f_name):
			continue
		var raw_u: Vector3 = get_bone_dir_global(solved_g, rb_rest_g_inv, rb_dir_rest, u_name)
		var swing_z: float = clampf(raw_u.z, -max_z, max_z)
		var out_x: float = side * (0.15 if is_sprint else 0.13)
		var y_u: float = -sqrt(maxf(0.20, 1.0 - swing_z * swing_z - out_x * out_x))
		var tgt_u: Vector3 = Vector3(out_x, y_u, swing_z).normalized()
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, u_name, tgt_u, 1.0)

		# Natural bent athletic elbow (~88-98 deg) pumping smoothly across chest midline.
		var phase: float = clampf((swing_z + max_z) / (2.0 * max_z), 0.0, 1.0)
		var y_f: float = lerpf(-0.28, 0.36 if is_sprint else 0.20, phase)
		var x_f: float = -side * lerpf(0.02, 0.16, phase)
		var z_f: float = lerpf(0.84, 0.92, phase)
		var tgt_f: Vector3 = Vector3(x_f, y_f, z_f).normalized()
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, f_name, tgt_f, 1.0)


static func _humanize_jump_start(
	t_norm: float,
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary
) -> void:
	# Asymmetric athletic takeoff: left knee drives higher, right arm drives forward-upward, left balances.
	var p: float = smoothstep(0.0, 0.70, t_norm)
	# Right arm (opposite lead knee) drives forward/up.
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R UpperArm", Vector3(-0.18, lerpf(-0.88, -0.52, p), lerpf(0.16, 0.74, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Forearm", Vector3(-0.08, lerpf(-0.30, 0.24, p), 0.94), 1.0)
	# Left arm swings slightly lower/wider for natural balance.
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L UpperArm", Vector3(0.22, lerpf(-0.90, -0.74, p), lerpf(-0.12, 0.36, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Forearm", Vector3(0.12, lerpf(-0.42, -0.06, p), 0.90), 1.0)
	# Lead left leg drives forward; trail right leg extends down-back.
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Thigh", Vector3(0.04, lerpf(-0.92, -0.70, p), lerpf(0.24, 0.68, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Calf", Vector3(0.02, -0.82, lerpf(-0.20, -0.56, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Thigh", Vector3(-0.04, lerpf(-0.95, -0.92, p), lerpf(-0.08, -0.26, p)), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Calf", Vector3(-0.02, -0.88, lerpf(-0.14, -0.44, p)), 1.0)


static func _humanize_jump_air(
	t_norm: float,
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary
) -> void:
	# Relaxed natural airborne balance (asymmetric arms & legs, subtle breath sway, zero spider-splay).
	var sway: float = cos(t_norm * TAU)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R UpperArm", Vector3(-0.22, -0.68 + 0.04 * sway, 0.54), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Forearm", Vector3(-0.10, -0.04 + 0.05 * sway, 0.96), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L UpperArm", Vector3(0.24, -0.78 - 0.04 * sway, 0.34), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Forearm", Vector3(0.12, -0.22 - 0.04 * sway, 0.92), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Thigh", Vector3(0.04, -0.76, 0.50 + 0.15 * sway), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 L Calf", Vector3(0.02, -0.82, -0.54), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Thigh", Vector3(-0.04, -0.94, -0.24 - 0.10 * sway), 1.0)
	aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, "Bip01 R Calf", Vector3(-0.02, -0.86, -0.48), 1.0)


static func _humanize_jump_land(
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary
) -> void:
	for side: float in [1.0, -1.0]:
		var prefix: String = "Bip01 L " if side > 0.0 else "Bip01 R "
		var raw_u: Vector3 = get_bone_dir_global(solved_g, rb_rest_g_inv, rb_dir_rest, prefix + "UpperArm")
		var u_clamped: Vector3 = Vector3(side * clampf(absf(raw_u.x), 0.14, 0.24), minf(raw_u.y, -0.74), clampf(raw_u.z, 0.12, 0.42))
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, prefix + "UpperArm", u_clamped, 1.0)
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, prefix + "Forearm", Vector3(side * 0.08, -0.48, 0.86), 0.90)
	for lprefix: String in ["Bip01 L ", "Bip01 R "]:
		var raw_t: Vector3 = get_bone_dir_global(solved_g, rb_rest_g_inv, rb_dir_rest, lprefix + "Thigh")
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, lprefix + "Thigh", Vector3(clampf(raw_t.x, -0.09, 0.09), minf(raw_t.y, -0.74), clampf(raw_t.z, -0.30, 0.58)), 1.0)


static func _humanize_driving(
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary
) -> void:
	# Natural seated steering-wheel grip at 9-and-3 position.
	for side: float in [1.0, -1.0]:
		var prefix: String = "Bip01 L " if side > 0.0 else "Bip01 R "
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, prefix + "UpperArm", Vector3(side * 0.18, -0.58, 0.79), 0.70)
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, prefix + "Forearm", Vector3(-side * 0.12, 0.10, 0.98), 0.75)


## Aligns BOTH hands straight along their forearm axes and rotates the true anatomical palm normal
## (Rocketbox hand local +Y = inward palm face) to point naturally inward/downward across ALL clips.
static func _align_wrists_and_palms(
	src_name: String,
	solved_g: Dictionary,
	rb_rest_g_inv: Dictionary,
	rb_dir_rest: Dictionary
) -> void:
	for side: float in [1.0, -1.0]:
		var prefix: String = "Bip01 L " if side > 0.0 else "Bip01 R "
		var f_name: String = prefix + "Forearm"
		var h_name: String = prefix + "Hand"
		if not (solved_g.has(f_name) and solved_g.has(h_name) and rb_dir_rest.has(f_name) and rb_dir_rest.has(h_name)):
			continue
		var fore_dir: Vector3 = get_bone_dir_global(solved_g, rb_rest_g_inv, rb_dir_rest, f_name)
		aim_bone_global(solved_g, rb_rest_g_inv, rb_dir_rest, h_name, fore_dir, 1.0)

		# True anatomical palm normal in Rocketbox avatar space is Basis(q_h).y!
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
			# Palms face softly inward toward thighs with thumbs pointing forward.
			return Vector3(-side, -0.14, 0.10).normalized()
		"Jog_Fwd", "Sprint":
			# Runner's hands: palms face cleanly inward toward ribs, thumbs up-forward.
			return Vector3(-side, -0.06, 0.08).normalized()
		"Jump_Start", "Jump", "Jump_Land":
			# Natural airborne balance: palms face inward and slightly downward.
			return Vector3(-side * 0.88, -0.38, 0.14).normalized()
		"Driving":
			# Steering wheel grip: palms face inward & slightly downward onto wheel rim.
			return Vector3(-side * 0.78, -0.58, -0.18).normalized()
		_:
			# Car entry/exit & general motion: natural relaxed inward palm.
			return Vector3(-side * 0.90, -0.32, 0.12).normalized()


## Adds natural procedural finger curl tracks to a baked Animation clip for a Rocketbox Skeleton3D.
## In Rocketbox local bone space (+X along finger, +Y inward toward palm, +Z hinge axis):
## Rotating Finger1..4 phalanges by +angle around local +Z curls fingers cleanly into the palm on BOTH hands!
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
		# Index -> Pinky (slight progressive cascade: pinky curls a little tighter than index!).
		for fi: int in range(FINGER_GROUPS.size()):
			var fname: String = FINGER_GROUPS[fi]
			var cascade: float = 1.0 + float(fi) * 0.11
			_add_curl_track(anim, rb_sk, side_prefix + fname, deg_to_rad(base_deg * cascade), end_t)
			_add_curl_track(anim, rb_sk, side_prefix + fname + "1", deg_to_rad(mid_deg * cascade), end_t)
			_add_curl_track(anim, rb_sk, side_prefix + fname + "2", deg_to_rad(tip_deg * cascade), end_t)
		# Gentle thumb opposition curl along local +Z (keeps thumb naturally resting beside index).
		_add_curl_track(anim, rb_sk, side_prefix + "Finger0", deg_to_rad(-thumb_deg * 0.45), end_t)
		_add_curl_track(anim, rb_sk, side_prefix + "Finger01", deg_to_rad(-thumb_deg * 0.75), end_t)
		_add_curl_track(anim, rb_sk, side_prefix + "Finger02", deg_to_rad(-thumb_deg * 0.55), end_t)


static func _get_finger_curl_profile(clip_key: String) -> Dictionary:
	match clip_key:
		"Sprint":
			return {"base": 52.0, "mid": 64.0, "tip": 42.0, "thumb": 24.0}
		"Jog_Fwd":
			return {"base": 42.0, "mid": 52.0, "tip": 34.0, "thumb": 20.0}
		"Driving":
			return {"base": 56.0, "mid": 70.0, "tip": 46.0, "thumb": 28.0}
		"Jump_Start", "Jump", "Jump_Land":
			return {"base": 28.0, "mid": 36.0, "tip": 22.0, "thumb": 14.0}
		"Walk", "idle", "idle_breathe":
			return {"base": 18.0, "mid": 24.0, "tip": 16.0, "thumb": 10.0}
		_:
			return {"base": 24.0, "mid": 30.0, "tip": 18.0, "thumb": 12.0}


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
	blend: float = 1.0
) -> void:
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
	rname: String
) -> Vector3:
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
