class_name RocketboxAnimator
extends RefCounted
## Builds an in-place Godot AnimationLibrary targeting a Microsoft Rocketbox Skeleton3D
## from the matching node-hierarchy GLB clips (MIT License, Copyright (c) 2020 Microsoft).

const ANIM_SOURCE_PATH: String = "res://src/assets/mit/rocketbox/rb_anims_male.glb"
const CLIPS_TO_LOAD: Array[String] = ["idle", "idle_breathe", "walk", "walk_start", "walk_stop", "stroll", "sit_chair_idle"]


## Attaches a retargeted AnimationPlayer onto a Rocketbox avatar root and fixes hair alpha.
static func setup_avatar(avatar_root: Node3D) -> AnimationPlayer:
	if avatar_root == null:
		return null

	_fix_avatar_materials(avatar_root)

	var bip: Node3D = avatar_root.get_node_or_null("Bip01") as Node3D
	var sk: Skeleton3D = avatar_root.get_node_or_null("Bip01/Skeleton3D") as Skeleton3D
	if bip == null or sk == null:
		return null

	var src_packed: PackedScene = load(ANIM_SOURCE_PATH) as PackedScene
	if src_packed == null:
		return null

	var src_root: Node = src_packed.instantiate()
	var src_players: Array[Node] = src_root.find_children("*", "AnimationPlayer", true, false)
	if src_players.is_empty():
		src_root.free()
		return null

	var src_ap: AnimationPlayer = src_players[0] as AnimationPlayer
	var bip_inv: Transform3D = bip.transform.affine_inverse()
	var bip_rot_inv: Quaternion = bip.transform.basis.orthonormalized().get_rotation_quaternion().inverse()

	var lib: AnimationLibrary = AnimationLibrary.new()
	for clip_name: String in CLIPS_TO_LOAD:
		if not src_ap.has_animation(clip_name):
			continue
		var src_anim: Animation = src_ap.get_animation(clip_name)
		var dst_anim: Animation = _convert_clip_in_place(src_anim, sk, bip_inv, bip_rot_inv)
		if clip_name == "walk_start" or clip_name == "walk_stop":
			dst_anim.loop_mode = Animation.LOOP_NONE
		lib.add_animation(clip_name, dst_anim)

	src_root.free()

	# Add genuine Sprint, Jog, Jump, and Car Enter/Exit clips retargeted from Quaternius UAL1 (CC0).
	UalRetargeter.add_retargeted_clips(avatar_root, bip, sk, lib)

	var ap: AnimationPlayer = AnimationPlayer.new()
	ap.name = "RocketboxAnimationPlayer"
	avatar_root.add_child(ap)
	ap.add_animation_library("", lib)
	return ap


static func _convert_clip_in_place(
	src: Animation,
	sk: Skeleton3D,
	bip_inv: Transform3D,
	bip_rot_inv: Quaternion
) -> Animation:
	var dst: Animation = Animation.new()
	dst.length = src.length
	dst.loop_mode = Animation.LOOP_LINEAR

	for ti: int in range(src.get_track_count()):
		var ttype: int = src.track_get_type(ti)
		if ttype != Animation.TYPE_POSITION_3D and ttype != Animation.TYPE_ROTATION_3D:
			continue
		var np: NodePath = src.track_get_path(ti)
		if np.get_name_count() == 0:
			continue
		var bname: String = np.get_name(np.get_name_count() - 1)
		if sk.find_bone(bname) == -1:
			continue

		var dti: int = dst.add_track(ttype)
		dst.track_set_path(dti, NodePath("Bip01/Skeleton3D:" + bname))
		dst.track_set_interpolation_type(dti, src.track_get_interpolation_type(ti))

		var key_count: int = src.track_get_key_count(ti)
		for ki: int in range(key_count):
			var kt: float = src.track_get_key_time(ti, ki)
			var kv: Variant = src.track_get_key_value(ti, ki)
			if bname == "Bip01 Pelvis":
				if ttype == Animation.TYPE_POSITION_3D:
					var pos: Vector3 = kv as Vector3
					# Strip horizontal root drift so movement stays locked to the collision capsule.
					pos.x = 0.0
					pos.z = 0.0
					kv = bip_inv * pos
				else:
					kv = bip_rot_inv * (kv as Quaternion)
			dst.track_insert_key(dti, kt, kv)

	return dst


static func _fix_avatar_materials(avatar_root: Node3D) -> void:
	for node: Node in avatar_root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				var sm: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				if "opacity" in sm.resource_name.to_lower() or "hair" in sm.resource_name.to_lower():
					sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					sm.alpha_scissor_threshold = 0.42
					sm.cull_mode = BaseMaterial3D.CULL_DISABLED
					sm.roughness = 0.85
				else:
					sm.roughness = maxf(sm.roughness, 0.65)
				mi.set_surface_override_material(s, sm)
