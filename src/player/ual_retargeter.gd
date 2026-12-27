class_name UalRetargeter
extends RefCounted
## Pure in-memory retargeter from Quaternius Universal Animation Library (CC0) to Microsoft Rocketbox Skeleton3D.
## Samples Animation track keyframes directly via rotation_track_interpolate / position_track_interpolate
## WITHOUT calling add_child() or relying on AnimationPlayer.seek() — 100% safe during Android startup!

const UAL_PATH: String = "res://src/assets/cc0/quaternius_ual/ual1.glb"

## [rocketbox_bone, ual_bone, align_child_rb, align_child_ual]
const BONE_MAP: Array = [
	["Bip01 Pelvis", "DEF-hips", "", ""],
	["Bip01 Spine", "DEF-spine.001", "", ""],
	["Bip01 Spine1", "DEF-spine.002", "", ""],
	["Bip01 Spine2", "DEF-spine.003", "", ""],
	["Bip01 Neck", "DEF-neck", "", ""],
	["Bip01 Head", "DEF-head", "", ""],
	["Bip01 L Clavicle", "DEF-shoulder.L", "", ""],
	["Bip01 L UpperArm", "DEF-upper_arm.L", "Bip01 L Forearm", "DEF-forearm.L"],
	["Bip01 L Forearm", "DEF-forearm.L", "Bip01 L Hand", "DEF-hand.L"],
	["Bip01 L Hand", "DEF-hand.L", "Bip01 L Finger2", "DEF-f_middle.01.L"],
	["Bip01 R Clavicle", "DEF-shoulder.R", "", ""],
	["Bip01 R UpperArm", "DEF-upper_arm.R", "Bip01 R Forearm", "DEF-forearm.R"],
	["Bip01 R Forearm", "DEF-forearm.R", "Bip01 R Hand", "DEF-hand.R"],
	["Bip01 R Hand", "DEF-hand.R", "Bip01 R Finger2", "DEF-f_middle.01.R"],
	["Bip01 L Thigh", "DEF-thigh.L", "Bip01 L Calf", "DEF-shin.L"],
	["Bip01 L Calf", "DEF-shin.L", "Bip01 L Foot", "DEF-foot.L"],
	["Bip01 L Foot", "DEF-foot.L", "", ""],
	["Bip01 L Toe0", "DEF-toe.L", "", ""],
	["Bip01 R Thigh", "DEF-thigh.R", "Bip01 R Calf", "DEF-shin.R"],
	["Bip01 R Calf", "DEF-shin.R", "Bip01 R Foot", "DEF-foot.R"],
	["Bip01 R Foot", "DEF-foot.R", "", ""],
	["Bip01 R Toe0", "DEF-toe.R", "", ""],
]

## [output_name, source_ual_clip, loop_mode, sample_fps]
const CLIP_SPECS: Array = [
	["ual_walk", "Walk", Animation.LOOP_LINEAR, 24.0],
	["sprint", "Sprint", Animation.LOOP_LINEAR, 24.0],
	["jog", "Jog_Fwd", Animation.LOOP_LINEAR, 24.0],
	["jump_start", "Jump_Start", Animation.LOOP_NONE, 24.0],
	["jump_air", "Jump", Animation.LOOP_LINEAR, 20.0],
	["jump_land", "Jump_Land", Animation.LOOP_NONE, 24.0],
	["car_enter", "Sitting_Enter", Animation.LOOP_NONE, 24.0],
	["car_exit", "Sitting_Exit", Animation.LOOP_NONE, 24.0],
	["driving", "Driving", Animation.LOOP_LINEAR, 20.0],
]


## Bakes retargeted UAL1 clips directly into `target_lib` for the given Rocketbox Skeleton3D.
static func add_retargeted_clips(
	avatar_root: Node3D,
	rb_bip: Node3D,
	rb_sk: Skeleton3D,
	target_lib: AnimationLibrary
) -> void:
	var ual_packed: PackedScene = load(UAL_PATH) as PackedScene
	if ual_packed == null or avatar_root == null or rb_bip == null or rb_sk == null:
		return
	var ual_root: Node3D = ual_packed.instantiate() as Node3D
	var ual_sks: Array[Node] = ual_root.find_children("*", "Skeleton3D", true, false)
	var ual_aps: Array[Node] = ual_root.find_children("*", "AnimationPlayer", true, false)
	if ual_sks.is_empty() or ual_aps.is_empty():
		ual_root.free()
		return
	var ual_sk: Skeleton3D = ual_sks[0] as Skeleton3D
	var ual_ap: AnimationPlayer = ual_aps[0] as AnimationPlayer
	var ual_root_xform: Transform3D = _compute_relative_transform(ual_sk, ual_root)

	var bip_inv: Transform3D = rb_bip.transform.affine_inverse()
	var bip_rot: Quaternion = rb_bip.transform.basis.orthonormalized().get_rotation_quaternion()
	var bip_rot_inv: Quaternion = bip_rot.inverse()

	# Precompute UAL1 skeleton rest hierarchy strictly from Skeleton3D data (no SceneTree needed!).
	var ual_count: int = ual_sk.get_bone_count()
	var ual_parents: PackedInt32Array = PackedInt32Array()
	ual_parents.resize(ual_count)
	var ual_rest_pos: Array[Vector3] = []
	var ual_rest_rot: Array[Quaternion] = []
	ual_rest_pos.resize(ual_count)
	ual_rest_rot.resize(ual_count)
	for bi: int in range(ual_count):
		ual_parents[bi] = ual_sk.get_bone_parent(bi)
		var r: Transform3D = ual_sk.get_bone_rest(bi)
		ual_rest_pos[bi] = r.origin
		ual_rest_rot[bi] = r.basis.orthonormalized().get_rotation_quaternion()

	var rb_rest_g: Dictionary = {}
	var rb_rest_parent_g: Dictionary = {}
	for i: int in range(rb_sk.get_bone_count()):
		var bname: String = rb_sk.get_bone_name(i)
		var g_xf: Transform3D = rb_bip.transform * rb_sk.get_bone_global_rest(i)
		rb_rest_g[bname] = g_xf.basis.orthonormalized().get_rotation_quaternion()
		var pi: int = rb_sk.get_bone_parent(i)
		if pi >= 0:
			var pg_xf: Transform3D = rb_bip.transform * rb_sk.get_bone_global_rest(pi)
			rb_rest_parent_g[bname] = pg_xf.basis.orthonormalized().get_rotation_quaternion()
		else:
			rb_rest_parent_g[bname] = bip_rot

	var ual_rest_cache: Dictionary = {}
	for bi: int in range(ual_count):
		_eval_bone_global(bi, -1.0, null, {}, {}, ual_parents, ual_rest_pos, ual_rest_rot, ual_root_xform, ual_rest_cache)

	var ual_rest_g_inv: Dictionary = {}
	var tpose_align: Dictionary = {}
	var rb_idx_map: Dictionary = {}
	var ual_idx_map: Dictionary = {}
	for entry: Array in BONE_MAP:
		var rname: String = String(entry[0])
		var uname: String = String(entry[1])
		var ri: int = rb_sk.find_bone(rname)
		var ui: int = ual_sk.find_bone(uname)
		if ri == -1 or ui == -1:
			continue
		rb_idx_map[rname] = ri
		ual_idx_map[rname] = ui
		var ug: Quaternion = (ual_rest_cache[ui] as Transform3D).basis.orthonormalized().get_rotation_quaternion()
		ual_rest_g_inv[rname] = ug.inverse()

		var align_q: Quaternion = Quaternion.IDENTITY
		var rc: String = String(entry[2])
		var uc: String = String(entry[3])
		if not rc.is_empty() and not uc.is_empty():
			var rci: int = rb_sk.find_bone(rc)
			var uci: int = ual_sk.find_bone(uc)
			if rci != -1 and uci != -1:
				var rv: Vector3 = (rb_bip.transform * rb_sk.get_bone_global_rest(rci).origin) - (rb_bip.transform * rb_sk.get_bone_global_rest(ri).origin)
				var uv: Vector3 = (ual_rest_cache[uci] as Transform3D).origin - (ual_rest_cache[ui] as Transform3D).origin
				if rv.length_squared() > 0.0001 and uv.length_squared() > 0.0001:
					align_q = PoseHumanizer.shortest_arc(rv.normalized(), uv.normalized())
		tpose_align[rname] = align_q

	var rb_pelvis_rest_y: float = (rb_bip.transform * rb_sk.get_bone_global_rest(rb_sk.find_bone("Bip01 Pelvis")).origin).y
	var ual_hips_idx: int = ual_sk.find_bone("DEF-hips")
	var ual_hips_rest_y: float = (ual_rest_cache[ual_hips_idx] as Transform3D).origin.y
	var hip_scale: float = rb_pelvis_rest_y / maxf(ual_hips_rest_y, 0.2)

	for spec: Array in CLIP_SPECS:
		var out_name: String = String(spec[0])
		var src_name: String = String(spec[1])
		if not ual_ap.has_animation(src_name):
			continue
		var src_anim: Animation = ual_ap.get_animation(src_name)
		if src_anim == null or src_anim.length <= 0.01:
			continue
		var dst: Animation = _bake_clip_pure(
			src_anim, src_name, int(spec[2]) as Animation.LoopMode, float(spec[3]),
			ual_sk, ual_parents, ual_rest_pos, ual_rest_rot, ual_root_xform,
			rb_sk, bip_inv, bip_rot, bip_rot_inv,
			rb_rest_g, rb_rest_parent_g, ual_rest_g_inv, tpose_align,
			rb_idx_map, ual_idx_map, hip_scale, rb_pelvis_rest_y
		)
		target_lib.add_animation(out_name, dst)

	ual_root.free()


static func _bake_clip_pure(
	src_anim: Animation,
	src_name: String,
	loop_mode: Animation.LoopMode,
	fps: float,
	ual_sk: Skeleton3D,
	ual_parents: PackedInt32Array,
	ual_rest_pos: Array[Vector3],
	ual_rest_rot: Array[Quaternion],
	ual_root_xform: Transform3D,
	rb_sk: Skeleton3D,
	bip_inv: Transform3D,
	bip_rot: Quaternion,
	bip_rot_inv: Quaternion,
	rb_rest_g: Dictionary,
	rb_rest_parent_g: Dictionary,
	ual_rest_g_inv: Dictionary,
	tpose_align: Dictionary,
	rb_idx_map: Dictionary,
	ual_idx_map: Dictionary,
	hip_scale: float,
	rb_pelvis_rest_y: float
) -> Animation:
	var pos_tracks: Dictionary = {}
	var rot_tracks: Dictionary = {}
	for ti: int in range(src_anim.get_track_count()):
		var tt: int = src_anim.track_get_type(ti)
		if tt != Animation.TYPE_POSITION_3D and tt != Animation.TYPE_ROTATION_3D:
			continue
		var np: NodePath = src_anim.track_get_path(ti)
		if np.get_subname_count() == 0:
			continue
		var bi: int = ual_sk.find_bone(np.get_subname(0))
		if bi == -1:
			continue
		if tt == Animation.TYPE_POSITION_3D:
			pos_tracks[bi] = ti
		else:
			rot_tracks[bi] = ti

	var dst: Animation = Animation.new()
	dst.length = src_anim.length
	dst.loop_mode = loop_mode

	var pelvis_pos_ti: int = dst.add_track(Animation.TYPE_POSITION_3D)
	dst.track_set_path(pelvis_pos_ti, NodePath("Bip01/Skeleton3D:Bip01 Pelvis"))

	var out_rot_tracks: Dictionary = {}
	for entry: Array in BONE_MAP:
		var rname: String = String(entry[0])
		if not rb_idx_map.has(rname):
			continue
		var oti: int = dst.add_track(Animation.TYPE_ROTATION_3D)
		dst.track_set_path(oti, NodePath("Bip01/Skeleton3D:" + rname))
		out_rot_tracks[rname] = oti

	var steps: int = maxi(int(ceil(src_anim.length * fps)), 2)
	var dt: float = src_anim.length / float(steps)
	var ual_hips_idx: int = int(ual_idx_map["Bip01 Pelvis"])
	var ual_lf_idx: int = ual_sk.find_bone("DEF-foot.L")
	var ual_rf_idx: int = ual_sk.find_bone("DEF-foot.R")
	var lf_ys: PackedFloat32Array = PackedFloat32Array()
	var rf_ys: PackedFloat32Array = PackedFloat32Array()
	var sample_times: PackedFloat32Array = PackedFloat32Array()

	var rb_dir_rest: Dictionary = {}
	var rb_rest_g_inv: Dictionary = {}
	var bip_xf: Transform3D = bip_inv.affine_inverse()
	for entry: Array in BONE_MAP:
		var rname: String = String(entry[0])
		var rchild: String = String(entry[2])
		if not rb_idx_map.has(rname):
			continue
		rb_rest_g_inv[rname] = (rb_rest_g[rname] as Quaternion).inverse()
		if not rchild.is_empty():
			var rci: int = rb_sk.find_bone(rchild)
			if rci != -1:
				var p0: Vector3 = bip_xf * rb_sk.get_bone_global_rest(int(rb_idx_map[rname])).origin
				var p1: Vector3 = bip_xf * rb_sk.get_bone_global_rest(rci).origin
				if p0.distance_squared_to(p1) > 0.0001:
					rb_dir_rest[rname] = (p1 - p0).normalized()

	for step_i: int in range(steps + 1):
		var t: float = minf(float(step_i) * dt, src_anim.length)
		var t_norm: float = t / maxf(src_anim.length, 0.001)
		var g_cache: Dictionary = {}
		var hips_g: Transform3D = _eval_bone_global(ual_hips_idx, t, src_anim, pos_tracks, rot_tracks, ual_parents, ual_rest_pos, ual_rest_rot, ual_root_xform, g_cache)
		if ual_lf_idx != -1 and ual_rf_idx != -1:
			sample_times.append(t)
			lf_ys.append(_eval_bone_global(ual_lf_idx, t, src_anim, pos_tracks, rot_tracks, ual_parents, ual_rest_pos, ual_rest_rot, ual_root_xform, g_cache).origin.y)
			rf_ys.append(_eval_bone_global(ual_rf_idx, t, src_anim, pos_tracks, rot_tracks, ual_parents, ual_rest_pos, ual_rest_rot, ual_root_xform, g_cache).origin.y)

		var avatar_pelvis: Vector3 = Vector3(0.0, hips_g.origin.y * hip_scale, 0.0)
		if src_name == "Walk" or src_name == "Sprint" or src_name == "Jog_Fwd":
			avatar_pelvis.y = clampf(avatar_pelvis.y, rb_pelvis_rest_y - 0.14, rb_pelvis_rest_y + 0.12)
		elif src_name == "Jump_Start" or src_name == "Jump_Land":
			avatar_pelvis.y = clampf(avatar_pelvis.y, rb_pelvis_rest_y - 0.14, rb_pelvis_rest_y + 0.10)
		dst.track_insert_key(pelvis_pos_ti, t, bip_inv * avatar_pelvis)

		var solved_g: Dictionary = {}
		for entry: Array in BONE_MAP:
			var rname: String = String(entry[0])
			if not rb_idx_map.has(rname):
				continue
			var ui: int = int(ual_idx_map[rname])
			var u_g: Transform3D = _eval_bone_global(ui, t, src_anim, pos_tracks, rot_tracks, ual_parents, ual_rest_pos, ual_rest_rot, ual_root_xform, g_cache)
			var u_rot_g: Quaternion = u_g.basis.orthonormalized().get_rotation_quaternion()
			var delta_g: Quaternion = u_rot_g * (ual_rest_g_inv[rname] as Quaternion)
			var align_q: Quaternion = tpose_align[rname] as Quaternion
			solved_g[rname] = (delta_g * align_q * (rb_rest_g[rname] as Quaternion)).normalized()

		PoseHumanizer.humanize_pose(src_name, t_norm, solved_g, rb_rest_g_inv, rb_dir_rest)

		for entry: Array in BONE_MAP:
			var rname: String = String(entry[0])
			if not rb_idx_map.has(rname):
				continue
			var ri: int = int(rb_idx_map[rname])
			var target_g: Quaternion = solved_g[rname] as Quaternion
			var parent_g: Quaternion = bip_rot
			var pi: int = rb_sk.get_bone_parent(ri)
			if pi >= 0:
				var pname: String = rb_sk.get_bone_name(pi)
				if solved_g.has(pname):
					parent_g = solved_g[pname] as Quaternion
				elif rb_rest_parent_g.has(rname):
					parent_g = rb_rest_parent_g[rname] as Quaternion
			var local_q: Quaternion = (bip_rot_inv * target_g).normalized() if rname == "Bip01 Pelvis" else (parent_g.inverse() * target_g).normalized()
			dst.track_insert_key(int(out_rot_tracks[rname]), t, local_q)

	PoseHumanizer.add_finger_curl_tracks(dst, rb_sk, src_name)

	if src_name == "Walk" or src_name == "Sprint" or src_name == "Jog_Fwd":
		_add_footstep_method_track(dst, sample_times, lf_ys, rf_ys)

	return dst


static func _add_footstep_method_track(
	anim: Animation,
	times: PackedFloat32Array,
	lf_ys: PackedFloat32Array,
	rf_ys: PackedFloat32Array
) -> void:
	var n: int = times.size()
	if n < 4:
		return
	var lf_min_i: int = 0
	var rf_min_i: int = 0
	for i: int in range(1, n - 1):
		if lf_ys[i] < lf_ys[lf_min_i]:
			lf_min_i = i
		if rf_ys[i] < rf_ys[rf_min_i]:
			rf_min_i = i
	var mti: int = anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(mti, NodePath("../.."))
	anim.track_insert_key(mti, times[lf_min_i], {"method": "on_anim_footstep", "args": []})
	if absi(lf_min_i - rf_min_i) >= 2:
		anim.track_insert_key(mti, times[rf_min_i], {"method": "on_anim_footstep", "args": []})


static func _eval_bone_global(
	bi: int,
	t: float,
	src_anim: Animation,
	pos_tracks: Dictionary,
	rot_tracks: Dictionary,
	parents: PackedInt32Array,
	rest_pos: Array[Vector3],
	rest_rot: Array[Quaternion],
	root_xform: Transform3D,
	cache: Dictionary
) -> Transform3D:
	if cache.has(bi):
		return cache[bi] as Transform3D
	var lpos: Vector3 = rest_pos[bi]
	var lrot: Quaternion = rest_rot[bi]
	if src_anim != null and t >= 0.0:
		if pos_tracks.has(bi):
			lpos = src_anim.position_track_interpolate(int(pos_tracks[bi]), t)
		if rot_tracks.has(bi):
			lrot = src_anim.rotation_track_interpolate(int(rot_tracks[bi]), t).normalized()
	var local_xf: Transform3D = Transform3D(Basis(lrot), lpos)
	var pi: int = parents[bi]
	var parent_xf: Transform3D = root_xform if pi < 0 else _eval_bone_global(pi, t, src_anim, pos_tracks, rot_tracks, parents, rest_pos, rest_rot, root_xform, cache)
	var out_xf: Transform3D = parent_xf * local_xf
	cache[bi] = out_xf
	return out_xf


static func _compute_relative_transform(node: Node3D, root_ancestor: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root_ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
