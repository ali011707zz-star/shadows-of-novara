class_name UalRetargeter
extends RefCounted
## Retargets Quaternius Universal Animation Library (CC0) clips onto a Microsoft Rocketbox Skeleton3D
## using global rest-pose delta rotations with A-pose -> T-pose limb alignment.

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
	["Bip01 L Hand", "DEF-hand.L", "", ""],
	["Bip01 R Clavicle", "DEF-shoulder.R", "", ""],
	["Bip01 R UpperArm", "DEF-upper_arm.R", "Bip01 R Forearm", "DEF-forearm.R"],
	["Bip01 R Forearm", "DEF-forearm.R", "Bip01 R Hand", "DEF-hand.R"],
	["Bip01 R Hand", "DEF-hand.R", "", ""],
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
	["sprint", "Sprint", Animation.LOOP_LINEAR, 24.0],
	["jog", "Jog_Fwd", Animation.LOOP_LINEAR, 24.0],
	["jump_start", "Jump_Start", Animation.LOOP_NONE, 24.0],
	["jump_air", "Jump", Animation.LOOP_LINEAR, 20.0],
	["jump_land", "Jump_Land", Animation.LOOP_NONE, 24.0],
	["car_enter", "Sitting_Enter", Animation.LOOP_NONE, 24.0],
	["car_exit", "Sitting_Exit", Animation.LOOP_NONE, 24.0],
]


## Bakes retargeted UAL1 clips directly into `target_lib` for the given Rocketbox avatar root.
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

	# Add briefly inside tree so Skeleton3D & AnimationPlayer evaluate tracks cleanly.
	var tree_host: Node = avatar_root.get_tree().root if avatar_root.is_inside_tree() else avatar_root
	tree_host.add_child(ual_root)
	var ual_sk: Skeleton3D = ual_sks[0] as Skeleton3D
	var ual_ap: AnimationPlayer = ual_aps[0] as AnimationPlayer
	ual_sk.reset_bone_poses()

	var bip_inv: Transform3D = rb_bip.transform.affine_inverse()
	var bip_rot: Quaternion = rb_bip.transform.basis.orthonormalized().get_rotation_quaternion()
	var bip_rot_inv: Quaternion = bip_rot.inverse()

	# Precompute rest global orientations in avatar space (+Z forward, +Y up).
	var rb_rest_g: Dictionary = {}
	var rb_rest_parent_g: Dictionary = {}
	var ual_rest_g_inv: Dictionary = {}
	var tpose_align: Dictionary = {}
	var rb_idx_map: Dictionary = {}
	var ual_idx_map: Dictionary = {}

	for bi: int in range(rb_sk.get_bone_count()):
		var bname: String = rb_sk.get_bone_name(bi)
		var g_basis: Basis = (rb_bip.transform.basis * rb_sk.get_bone_global_rest(bi).basis).orthonormalized()
		rb_rest_g[bname] = g_basis.get_rotation_quaternion()
		var pi: int = rb_sk.get_bone_parent(bi)
		if pi >= 0:
			var pg: Basis = (rb_bip.transform.basis * rb_sk.get_bone_global_rest(pi).basis).orthonormalized()
			rb_rest_parent_g[bname] = pg.get_rotation_quaternion()
		else:
			rb_rest_parent_g[bname] = bip_rot

	for entry: Array in BONE_MAP:
		var rname: String = String(entry[0])
		var uname: String = String(entry[1])
		var ri: int = rb_sk.find_bone(rname)
		var ui: int = ual_sk.find_bone(uname)
		if ri == -1 or ui == -1:
			continue
		rb_idx_map[rname] = ri
		ual_idx_map[rname] = ui
		var ug: Quaternion = ual_sk.get_bone_global_rest(ui).basis.orthonormalized().get_rotation_quaternion()
		ual_rest_g_inv[rname] = ug.inverse()

		var rc: String = String(entry[2])
		var uc: String = String(entry[3])
		var align_q: Quaternion = Quaternion.IDENTITY
		if not rc.is_empty() and not uc.is_empty():
			var rci: int = rb_sk.find_bone(rc)
			var uci: int = ual_sk.find_bone(uc)
			if rci != -1 and uci != -1:
				var rv: Vector3 = (rb_bip.transform * rb_sk.get_bone_global_rest(rci).origin) - (rb_bip.transform * rb_sk.get_bone_global_rest(ri).origin)
				var uv: Vector3 = ual_sk.get_bone_global_rest(uci).origin - ual_sk.get_bone_global_rest(ui).origin
				if rv.length_squared() > 0.0001 and uv.length_squared() > 0.0001:
					align_q = _shortest_arc(rv.normalized(), uv.normalized())
		tpose_align[rname] = align_q

	var rb_pelvis_rest_y: float = (rb_bip.transform * rb_sk.get_bone_global_rest(rb_sk.find_bone("Bip01 Pelvis")).origin).y
	var ual_hips_rest_y: float = ual_sk.get_bone_global_rest(ual_sk.find_bone("DEF-hips")).origin.y
	var hip_scale: float = rb_pelvis_rest_y / maxf(ual_hips_rest_y, 0.2)

	for spec: Array in CLIP_SPECS:
		var out_name: String = String(spec[0])
		var src_name: String = String(spec[1])
		var loop_mode: Animation.LoopMode = int(spec[2]) as Animation.LoopMode
		var fps: float = float(spec[3])
		if not ual_ap.has_animation(src_name):
			continue
		var src_len: float = ual_ap.get_animation(src_name).length
		if src_len <= 0.01:
			continue

		var dst: Animation = _bake_clip(
			ual_ap, ual_sk, src_name, src_len, loop_mode, fps,
			rb_sk, bip_inv, bip_rot, bip_rot_inv,
			rb_rest_g, rb_rest_parent_g, ual_rest_g_inv, tpose_align,
			rb_idx_map, ual_idx_map, hip_scale, rb_pelvis_rest_y
		)
		target_lib.add_animation(out_name, dst)

	ual_root.get_parent().remove_child(ual_root)
	ual_root.free()


static func _bake_clip(
	ual_ap: AnimationPlayer,
	ual_sk: Skeleton3D,
	src_name: String,
	src_len: float,
	loop_mode: Animation.LoopMode,
	fps: float,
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
	var dst: Animation = Animation.new()
	dst.length = src_len
	dst.loop_mode = loop_mode

	var pelvis_pos_ti: int = dst.add_track(Animation.TYPE_POSITION_3D)
	dst.track_set_path(pelvis_pos_ti, NodePath("Bip01/Skeleton3D:Bip01 Pelvis"))

	var rot_tracks: Dictionary = {}
	for entry: Array in BONE_MAP:
		var rname: String = String(entry[0])
		if not rb_idx_map.has(rname):
			continue
		var ti: int = dst.add_track(Animation.TYPE_ROTATION_3D)
		dst.track_set_path(ti, NodePath("Bip01/Skeleton3D:" + rname))
		rot_tracks[rname] = ti

	ual_ap.play(src_name)
	var steps: int = maxi(int(ceil(src_len * fps)), 2)
	var dt: float = src_len / float(steps)

	for step_i: int in range(steps + 1):
		var t: float = minf(float(step_i) * dt, src_len)
		ual_ap.seek(t, true)
		var ual_hips_idx: int = int(ual_idx_map["Bip01 Pelvis"])
		var hips_pos: Vector3 = ual_sk.get_bone_global_pose(ual_hips_idx).origin
		# In-place X/Z locked so character capsule drives horizontal travel accurately.
		var avatar_pelvis: Vector3 = Vector3(0.0, hips_pos.y * hip_scale, 0.0)
		if src_name == "Sprint" or src_name == "Jog_Fwd":
			avatar_pelvis.y = clampf(avatar_pelvis.y, rb_pelvis_rest_y - 0.16, rb_pelvis_rest_y + 0.14)
		dst.track_insert_key(pelvis_pos_ti, t, bip_inv * avatar_pelvis)

		var solved_g: Dictionary = {}
		for entry: Array in BONE_MAP:
			var rname: String = String(entry[0])
			if not rb_idx_map.has(rname):
				continue
			var ui: int = int(ual_idx_map[rname])
			var ri: int = int(rb_idx_map[rname])
			var u_pose_g: Quaternion = ual_sk.get_bone_global_pose(ui).basis.orthonormalized().get_rotation_quaternion()
			var delta_g: Quaternion = u_pose_g * (ual_rest_g_inv[rname] as Quaternion)
			var align_q: Quaternion = tpose_align[rname] as Quaternion
			var target_g: Quaternion = (delta_g * align_q * (rb_rest_g[rname] as Quaternion)).normalized()
			solved_g[rname] = target_g

			var parent_g: Quaternion = bip_rot
			var pi: int = rb_sk.get_bone_parent(ri)
			if pi >= 0:
				var pname: String = rb_sk.get_bone_name(pi)
				if solved_g.has(pname):
					parent_g = solved_g[pname] as Quaternion
				elif rb_rest_parent_g.has(rname):
					parent_g = rb_rest_parent_g[rname] as Quaternion
			var local_q: Quaternion = (parent_g.inverse() * target_g).normalized()
			if rname == "Bip01 Pelvis":
				local_q = (bip_rot_inv * target_g).normalized()
			dst.track_insert_key(int(rot_tracks[rname]), t, local_q)

	ual_ap.stop()
	return dst


static func _shortest_arc(from_dir: Vector3, to_dir: Vector3) -> Quaternion:
	var d: float = clampf(from_dir.dot(to_dir), -1.0, 1.0)
	if d > 0.9999:
		return Quaternion.IDENTITY
	if d < -0.9999:
		var ortho: Vector3 = Vector3.UP.cross(from_dir)
		if ortho.length_squared() < 0.0001:
			ortho = Vector3.RIGHT.cross(from_dir)
		return Quaternion(ortho.normalized(), PI)
	var axis: Vector3 = from_dir.cross(to_dir).normalized()
	return Quaternion(axis, acos(d)).normalized()
