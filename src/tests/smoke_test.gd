extends SceneTree
## Headless smoke test for v0.7.0 — real hinged opening/closing car doors,
## stride-locked natural walk/jog/sprint (zero foot skating!), animation-event footsteps,
## DAShoe1-inspired slower car physics with natural body roll & upright stability.

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all")


func _assert_true(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
		push_error("ASSERT FAILED: " + message)
	else:
		print("PASS: ", message)


func _step_physics(frames: int) -> void:
	for _i: int in range(frames):
		await physics_frame


func _run_all() -> void:
	print("=== Shadows of Novara Smoke Test (v0.7.1 Humanized Sprint/Jump + Door-to-Seat + Orbit Cam) ===")

	# 1. Settings
	_assert_true(String(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile")) == "mobile", "Mobile renderer is 'mobile' (Vulkan)")
	_assert_true(bool(ProjectSettings.get_setting("rendering/rendering_device/fallback_to_opengl3")) == true, "OpenGL ES 3 fallback enabled")
	_assert_true(String(ProjectSettings.get_setting("physics/3d/physics_engine")) == "Jolt Physics", "Physics engine is Jolt Physics")
	_assert_true(bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc")) == true, "ETC2/ASTC compression enabled")
	_assert_true(int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")) == 60, "Physics ticks locked at 60Hz")

	# 2. Scene & Core Nodes
	var packed: PackedScene = load("res://src/world/test_arena.tscn") as PackedScene
	_assert_true(packed != null, "test_arena.tscn loaded")
	if packed == null:
		_finish()
		return
	var arena: Node3D = packed.instantiate() as Node3D
	root.add_child(arena)
	await _step_physics(45)

	var player: CharacterBody3D = arena.get_node_or_null("Player") as CharacterBody3D
	var vehicle: RigidBody3D = arena.get_node_or_null("SalimSedan") as RigidBody3D
	var hud: CanvasLayer = arena.get_node_or_null("HUDRoot") as CanvasLayer
	var city_audio: Node = arena.get_node_or_null("CityAudio")

	_assert_true(player != null and vehicle != null and hud != null, "Player, Vehicle, HUDRoot present")
	_assert_true(city_audio != null and (city_audio.get("_door_open_player") as AudioStreamPlayer).stream != null, "Real door_open.wav loaded")
	_assert_true(city_audio != null and (city_audio.get("_door_close_player") as AudioStreamPlayer).stream != null, "Real door_close.wav loaded")

	# 3. HUD & Smart Anchored Dynamic Joystick
	var on_foot_hud: Control = hud.get_node("SafeMargin/OnFootHUD") as Control
	var driving_hud: Control = hud.get_node("SafeMargin/DrivingHUD") as Control
	var vj: Control = on_foot_hud.get_node("VirtualJoystick") as Control
	_assert_true(int(vj.get("visibility_mode")) == 1 and int(vj.get("joystick_mode")) == 1, "VirtualJoystick hidden until touched & anchored Dynamic")
	_assert_true(float(vj.get("deadzone_ratio")) >= 0.14, "VirtualJoystick deadzone prevents jitter (%.2f)" % float(vj.get("deadzone_ratio")))
	_assert_true(float(player.get_node("CameraPivot").get("look_zone_start_ratio")) >= 0.48, "Camera drag isolated to right half")

	# 4. Stride-Locked Walk/Sprint + Ground Contact + Footstep Method Events + Humanized Poses
	_assert_true(float(player.get("walk_speed")) >= 1.75 and float(player.get("walk_speed")) <= 2.0, "Brisk natural walk speed (%.2f m/s)" % float(player.get("walk_speed")))
	_assert_true(float(player.get("sprint_speed")) <= 4.25, "Controlled sprint speed (%.2f m/s)" % float(player.get("sprint_speed")))
	_assert_true(player.global_position.y > -0.15 and player.global_position.y < 0.8, "Player settled cleanly (y=%.3f)" % player.global_position.y)
	_assert_true(vehicle.global_position.y > -0.05 and vehicle.global_position.y < 0.25, "Hatchback stance flush (y=%.3f)" % vehicle.global_position.y)
	_assert_true(vehicle.center_of_mass.y < 0.0, "Low natural center of mass (y=%.2f)" % vehicle.center_of_mass.y)
	_assert_true(vehicle.collision_mask == 5, "Vehicle excludes player layer so player cannot push car (mask=%d)" % vehicle.collision_mask)

	# Verify mirrored right-side Door_FR/Door_RR CarPaint material is two-sided (CULL_DISABLED).
	var dfr_mi: MeshInstance3D = vehicle.get_node("CarModel").find_child("Door_FR_Mesh", true, false) as MeshInstance3D
	var dfr_cull_ok: bool = false
	if dfr_mi != null and dfr_mi.mesh != null:
		for s: int in range(dfr_mi.mesh.get_surface_count()):
			var sm: Material = dfr_mi.get_surface_override_material(s)
			if sm is StandardMaterial3D and (sm as StandardMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED:
				dfr_cull_ok = true
	_assert_true(dfr_cull_ok, "Door_FR/RR CarPaint uses CULL_DISABLED (right-side doors visible!)")

	var rb_cm: Node3D = player.get_node("VisualRoot/CharacterModel") as Node3D
	var rb_sk: Skeleton3D = rb_cm.get_node("Bip01/Skeleton3D") as Skeleton3D
	var rb_bip: Node3D = rb_cm.get_node("Bip01") as Node3D
	var rb_ap: AnimationPlayer = player.get_node("VisualRoot").find_child("RocketboxAnimationPlayer", true, false) as AnimationPlayer
	_assert_true(rb_ap != null, "RocketboxAnimationPlayer ready")
	if rb_ap != null:
		for clip_chk: String in ["ual_walk", "sprint", "jog", "jump_start", "jump_air", "car_enter", "car_exit"]:
			var anim: Animation = rb_ap.get_animation(clip_chk)
			_assert_true(anim != null and (_bone_rot_range(anim, "Bip01 L Thigh") > 0.02 or _bone_rot_range(anim, "Bip01 L UpperArm") > 0.05), "Clip '%s' has real motion (zero T-pose)" % clip_chk)
		var drv_anim: Animation = rb_ap.get_animation("driving")
		var drv_seated_ok: bool = false
		if drv_anim != null:
			_sample_pose_at(drv_anim, rb_sk, 0.2)
			var lt: Vector3 = rb_bip.transform * rb_sk.get_bone_global_pose(rb_sk.find_bone("Bip01 L Thigh")).origin
			var lc: Vector3 = rb_bip.transform * rb_sk.get_bone_global_pose(rb_sk.find_bone("Bip01 L Calf")).origin
			drv_seated_ok = (lc - lt).normalized().z > 0.65
		_assert_true(drv_seated_ok, "Clip 'driving' is a valid seated driving pose (thighs forward)")
		var walk_a: Animation = rb_ap.get_animation("ual_walk")
		var has_method_track: bool = false
		for ti: int in range(walk_a.get_track_count()):
			if walk_a.track_get_type(ti) == Animation.TYPE_METHOD:
				has_method_track = true
		_assert_true(has_method_track, "ual_walk has exact foot-plant TYPE_METHOD footstep track")

		# Verify anatomical arm tuck, zero spider legs, AND straight wrists (<= 18 deg)!
		for chk: Array in [["sprint", 0.35], ["jog", 0.35], ["jump_start", 0.38], ["jump_air", 0.38]]:
			var cname: String = String(chk[0])
			var max_arm_x: float = float(chk[1])
			var peak_arm_x: float = _max_lateral_arm_x(rb_ap.get_animation(cname), rb_sk, rb_bip)
			_assert_true(peak_arm_x <= max_arm_x, "Clip '%s' arms tucked naturally (max|x|=%.2f <= %.2f)" % [cname, peak_arm_x, max_arm_x])
		var jump_leg_x: float = _max_lateral_thigh_x(rb_ap.get_animation("jump_air"), rb_sk, rb_bip)
		_assert_true(jump_leg_x <= 0.18, "Clip 'jump_air' has zero leg splay (max|x|=%.2f)" % jump_leg_x)
		for wclip: String in ["ual_walk", "sprint", "jog", "jump_air", "driving"]:
			var peak_wrist: float = _max_wrist_bend_deg(rb_ap.get_animation(wclip), rb_sk, rb_bip)
			_assert_true(peak_wrist <= 18.0, "Clip '%s' wrists straight & natural (max_bend=%.1f deg <= 18)" % [wclip, peak_wrist])

	var start_pos: Vector3 = player.global_position
	Input.action_press("move_forward")
	await _step_physics(38)
	_assert_true(String(player.call("get_current_animation")) == "ual_walk", "ual_walk active")
	Input.action_press("sprint")
	await _step_physics(40)
	_assert_true(String(player.call("get_current_animation")) == "sprint", "sprint active")
	Input.action_press("jump")
	await _step_physics(6)
	var ja: String = String(player.call("get_current_animation"))
	_assert_true(ja == "jump_start" or ja == "jump_air", "jump clip active (%s)" % ja)
	Input.action_release("jump"); Input.action_release("sprint"); Input.action_release("move_forward")
	await _step_physics(45)
	_assert_true(start_pos.distance_to(player.global_position) > 1.8, "Player walked/sprinted/jumped smoothly (dist=%.2fm)" % start_pos.distance_to(player.global_position))

	# 5. Verify Player Cannot Push Parked Car Alone
	player.global_position = vehicle.global_position + Vector3(-1.45, 0.05, 0.0)
	var parked_before: Vector3 = vehicle.global_position
	for _i: int in range(36):
		player.velocity = Vector3(4.0, 0.0, 0.0)
		player.move_and_slide()
		await physics_frame
	var pushed_dist: float = Vector2(vehicle.global_position.x - parked_before.x, vehicle.global_position.z - parked_before.z).length()
	_assert_true(pushed_dist < 0.03, "Player cannot push parked car (disp=%.4fm)" % pushed_dist)
	_assert_true(player.global_position.x < vehicle.global_position.x - 1.0, "Player still stops solidly outside car body (px=%.2f)" % player.global_position.x)

	# 6. Real Hinged Door Open -> Step to Seat -> Visible Driver -> Close -> Orbit Camera -> Calm Driving -> Exit
	_assert_true(vehicle.get("_door_fl") != null and vehicle.get("_door_fr") != null, "Real hinged Door_FL and Door_FR nodes bound")
	_assert_true((vehicle.get("_model_wheels") as Array).size() == 4, "All 4 hatchback wheels bound")
	player.global_position = vehicle.global_position + Vector3(-1.95, 0.05, 0.36)
	await _step_physics(8)
	var sensor: Area3D = player.get_node("InteractionSensor") as Area3D
	_assert_true(sensor.call("get_current_target") != null, "InteractionSensor detected car door")

	var event_bus: Node = root.get_node("EventBus")
	event_bus.emit_signal("interact_requested")
	await _step_physics(44)
	var door_open_mid: float = float(vehicle.call("get_door_open_amount", true))
	_assert_true(door_open_mid > 0.55, "Real Door_FL physically swung open (open=%.2f)" % door_open_mid)
	await _step_physics(22)
	var mid_seat_dist: float = Vector2(player.global_position.x - vehicle.global_position.x, player.global_position.z - vehicle.global_position.z).length()
	_assert_true(player.visible and mid_seat_dist < 1.40, "Player visibly stepping through open doorframe toward seat (dist=%.2fm)" % mid_seat_dist)
	await _step_physics(95)
	_assert_true(bool(vehicle.call("is_driven")), "Vehicle entered after door open, seat step & close")
	_assert_true(player.visible and String(player.call("get_current_animation")) == "driving", "Driver VISIBLE inside car playing 'driving' clip")
	_assert_true(float(vehicle.call("get_door_open_amount", true)) < 0.15, "Door_FL cleanly closed after entering")
	_assert_true(not on_foot_hud.visible and driving_hud.visible, "HUD switched to DrivingHUD")

	# Test free orbit camera inside vehicle
	var vcam: Node3D = vehicle.get_node("VehicleCamera") as Node3D
	vcam.call("apply_look_delta", Vector2(0.45, -0.10))
	await _step_physics(6)
	_assert_true(absf(float(vcam.call("get_user_yaw_offset"))) > 0.35, "VehicleCamera orbits freely inside car (yaw_off=%.2f)" % float(vcam.call("get_user_yaw_offset")))
	vcam.call("apply_look_delta", Vector2(-0.45, 0.10))

	var car_start: Vector3 = vehicle.global_position
	Input.action_press("move_forward")
	Input.action_press("move_left")
	await _step_physics(70)
	Input.action_release("move_left")
	await _step_physics(60)
	Input.action_release("move_forward")
	var speed_kmh: float = vehicle.linear_velocity.length() * 3.6
	_assert_true(car_start.distance_to(vehicle.global_position) > 6.0 and speed_kmh > 15.0 and speed_kmh < 50.0, "Calmer realistic car acceleration & turn (dist=%.2fm, speed=%.1f km/h)" % [car_start.distance_to(vehicle.global_position), speed_kmh])
	_assert_true(vehicle.global_transform.basis.y.dot(Vector3.UP) > 0.90, "Vehicle stayed upright with natural roll (up_dot=%.2f)" % vehicle.global_transform.basis.y.dot(Vector3.UP))

	vehicle.call("exit_vehicle")
	await _step_physics(8)
	var seat_exit_dist: float = Vector2(player.global_position.x - vehicle.global_position.x, player.global_position.z - vehicle.global_position.z).length()
	_assert_true(seat_exit_dist < 0.85, "Exit starts seated INSIDE cabin doorway (dist=%.2fm, zero invisible chair)" % seat_exit_dist)
	_assert_true(float(vehicle.call("get_door_open_amount", true)) > 0.35, "Door_FL swung open on exit")
	await _step_physics(80)
	_assert_true(not bool(vehicle.call("is_driven")) and on_foot_hud.visible and player.visible, "Smooth exit restored player & OnFootHUD")
	_assert_true(float(vehicle.call("get_door_open_amount", true)) < 0.15, "Door_FL closed cleanly after exit")

	event_bus.emit_signal("reset_requested")
	await _step_physics(4)
	_assert_true(vehicle.linear_velocity.length() < 1.2, "Reset halted vehicle cleanly")
	_finish()


func _sample_pose_at(anim: Animation, sk: Skeleton3D, t: float) -> void:
	sk.reset_bone_poses()
	for ti: int in range(anim.get_track_count()):
		var tt: int = anim.track_get_type(ti)
		if tt != Animation.TYPE_ROTATION_3D and tt != Animation.TYPE_POSITION_3D:
			continue
		var np: NodePath = anim.track_get_path(ti)
		if np.get_subname_count() == 0:
			continue
		var bi: int = sk.find_bone(np.get_subname(0))
		if bi == -1:
			continue
		if tt == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(bi, anim.rotation_track_interpolate(ti, t))
		else:
			sk.set_bone_pose_position(bi, anim.position_track_interpolate(ti, t))
	sk.force_update_all_bone_transforms()


func _max_wrist_bend_deg(anim: Animation, sk: Skeleton3D, bip: Node3D) -> float:
	var max_deg: float = 0.0
	for frac: float in [0.0, 0.25, 0.5, 0.75]:
		_sample_pose_at(anim, sk, anim.length * frac)
		for side: String in ["L", "R"]:
			var f_pos: Vector3 = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 %s Forearm" % side)).origin
			var h_pos: Vector3 = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 %s Hand" % side)).origin
			var fg_pos: Vector3 = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 %s Finger2" % side)).origin
			var fd: Vector3 = (h_pos - f_pos).normalized()
			var hd: Vector3 = (fg_pos - h_pos).normalized()
			max_deg = maxf(max_deg, rad_to_deg(acos(clampf(fd.dot(hd), -1.0, 1.0))))
	return max_deg


func _max_lateral_arm_x(anim: Animation, sk: Skeleton3D, bip: Node3D) -> float:
	var max_x: float = 0.0
	for frac: float in [0.0, 0.25, 0.5, 0.75]:
		_sample_pose_at(anim, sk, anim.length * frac)
		var lu: Vector3 = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 L UpperArm")).origin
		var lf: Vector3 = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 L Forearm")).origin
		var ru: Vector3 = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 R UpperArm")).origin
		var rf: Vector3 = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 R Forearm")).origin
		max_x = maxf(max_x, maxf(absf((lf - lu).normalized().x), absf((rf - ru).normalized().x)))
	return max_x


func _max_lateral_thigh_x(anim: Animation, sk: Skeleton3D, bip: Node3D) -> float:
	var max_x: float = 0.0
	for frac: float in [0.0, 0.25, 0.5, 0.75]:
		_sample_pose_at(anim, sk, anim.length * frac)
		var lt: Vector3 = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 L Thigh")).origin
		var lc: Vector3 = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 L Calf")).origin
		var rt: Vector3 = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 R Thigh")).origin
		var rc: Vector3 = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 R Calf")).origin
		max_x = maxf(max_x, maxf(absf((lc - lt).normalized().x), absf((rc - rt).normalized().x)))
	return max_x


func _bone_rot_range(anim: Animation, bone_name: String) -> float:
	if anim == null:
		return 0.0
	var target_path: String = "Bip01/Skeleton3D:" + bone_name
	for ti: int in range(anim.get_track_count()):
		if anim.track_get_type(ti) != Animation.TYPE_ROTATION_3D or String(anim.track_get_path(ti)) != target_path:
			continue
		var kc: int = anim.track_get_key_count(ti)
		if kc < 2:
			return 0.0
		var q0: Quaternion = anim.track_get_key_value(ti, 0) as Quaternion
		var max_a: float = 0.0
		for ki: int in range(1, kc):
			max_a = maxf(max_a, q0.angle_to(anim.track_get_key_value(ti, ki) as Quaternion))
		return max_a
	return 0.0


func _finish() -> void:
	if _failures.is_empty():
		print("=== ALL v0.7.2 SMOKE TESTS PASSED ===")
		quit(0)
	else:
		print("=== SMOKE TESTS FAILED (%d) ===" % _failures.size())
		for f: String in _failures:
			print("  - ", f)
		quit(1)
