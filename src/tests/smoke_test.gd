extends SceneTree
## Headless smoke test for v0.8.0 — anatomical palms & natural finger curl across Walk/Run/Jump/Driving,
## Ackermann steering & realistic cornering body roll, smooth roof-duck car entry & grounded exit,
## and AAA dark frosted vector HUD with circular RPM tachometer + micro FPS readout.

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
	print("=== Shadows of Novara Smoke Test (v0.8.0 Anatomical Hands + Realistic Car Roll/Turn + AAA Vector HUD) ===")

	# 1. Core Project Settings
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

	# 3. AAA Vector HUD, Circular RPM Gauge & Minimal Top Bar
	var on_foot_hud: Control = hud.get_node("SafeMargin/OnFootHUD") as Control
	var driving_hud: Control = hud.get_node("SafeMargin/DrivingHUD") as Control
	var vj: Control = on_foot_hud.get_node("VirtualJoystick") as Control
	_assert_true(int(vj.get("visibility_mode")) == 1 and int(vj.get("joystick_mode")) == 1, "VirtualJoystick hidden until touched & anchored Dynamic")
	_assert_true(float(vj.get("deadzone_ratio")) >= 0.14, "VirtualJoystick deadzone prevents jitter (%.2f)" % float(vj.get("deadzone_ratio")))
	_assert_true(float(player.get_node("CameraPivot").get("look_zone_start_ratio")) >= 0.48, "Camera drag isolated to right half")
	_assert_true(hud.get_node_or_null("SafeMargin/TopBar/FpsBadge/FpsLabel") != null, "Minimal corner FPS badge present")
	_assert_true(hud.get_node_or_null("SafeMargin/TopBar/ModePanel") == null, "Bulky debug ModePanel removed from TopBar")
	_assert_true(on_foot_hud.get_node("RightActions/JumpButton") is HudIconButton, "JumpButton uses AAA vector HudIconButton")
	_assert_true(on_foot_hud.get_node("RightActions/SprintButton") is HudIconButton, "SprintButton uses AAA vector HudIconButton")
	_assert_true(driving_hud.get_node("RightControls/GasBtn") is HudIconButton, "GasBtn uses realistic vector pedal HudIconButton")
	_assert_true(driving_hud.get_node("RightControls/BrakeBtn") is HudIconButton, "BrakeBtn uses realistic vector pedal HudIconButton")
	_assert_true(driving_hud.get_node_or_null("RpmGauge") is RpmGauge, "DrivingHUD contains circular RpmGauge")

	# 4. Stride-Locked Walk/Sprint + Ground Contact + Door/Wheel Setup
	_assert_true(float(player.get("walk_speed")) >= 1.75 and float(player.get("walk_speed")) <= 2.0, "Brisk natural walk speed (%.2f m/s)" % float(player.get("walk_speed")))
	_assert_true(float(player.get("sprint_speed")) <= 4.25, "Controlled sprint speed (%.2f m/s)" % float(player.get("sprint_speed")))
	_assert_true(player.global_position.y > -0.15 and player.global_position.y < 0.8, "Player settled cleanly (y=%.3f)" % player.global_position.y)
	_assert_true(vehicle.global_position.y > -0.05 and vehicle.global_position.y < 0.30, "Hatchback stance flush (y=%.3f)" % vehicle.global_position.y)
	_assert_true(vehicle.center_of_mass.y < 0.0, "Low natural center of mass (y=%.2f)" % vehicle.center_of_mass.y)
	_assert_true(vehicle.collision_mask == 5, "Vehicle excludes player layer so player cannot push car (mask=%d)" % vehicle.collision_mask)

	var dfr_mi: MeshInstance3D = vehicle.get_node("CarModel").find_child("Door_FR_Mesh", true, false) as MeshInstance3D
	var dfr_cull_ok: bool = false
	if dfr_mi != null and dfr_mi.mesh != null:
		for s: int in range(dfr_mi.mesh.get_surface_count()):
			var sm: Material = dfr_mi.get_surface_override_material(s)
			if sm is StandardMaterial3D and (sm as StandardMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED:
				dfr_cull_ok = true
	_assert_true(dfr_cull_ok, "Door_FR/RR CarPaint uses CULL_DISABLED (right-side doors visible!)")

	# 5. Anatomical Animation Verification: Zero T-Pose, Straight Wrists, True Inward Palms & Natural Finger Curl!
	var ap: AnimationPlayer = player.get("_anim_player") as AnimationPlayer
	_assert_true(ap != null, "RocketboxAnimationPlayer ready")
	var rb_bip: Node3D = player.find_child("Bip01", true, false) as Node3D
	var rb_sk: Skeleton3D = rb_bip.get_node("Skeleton3D") as Skeleton3D if rb_bip != null else null
	if ap != null and rb_sk != null:
		for req_clip: String in ["ual_walk", "sprint", "jog", "jump_start", "jump_air", "car_enter", "car_exit"]:
			var anim: Animation = ap.get_animation(req_clip) if ap.has_animation(req_clip) else null
			var thigh_range: float = _bone_rot_range(anim, "Bip01 L Thigh")
			_assert_true(anim != null and thigh_range > 0.15, "Clip '%s' has real motion (zero T-pose)" % req_clip)

		# Driving clip pose sanity
		var drv_anim: Animation = ap.get_animation("driving") if ap.has_animation("driving") else null
		_assert_true(drv_anim != null, "Clip 'driving' exists")
		if drv_anim != null:
			_sample_pose_at(drv_anim, rb_sk, drv_anim.length * 0.5)
			var l_hip: Vector3 = rb_bip.transform * rb_sk.get_bone_global_pose(rb_sk.find_bone("Bip01 L Thigh")).origin
			var l_knee: Vector3 = rb_bip.transform * rb_sk.get_bone_global_pose(rb_sk.find_bone("Bip01 L Calf")).origin
			_assert_true((l_knee - l_hip).normalized().z > 0.45, "Clip 'driving' is a valid seated driving pose (thighs forward)")

		# Footstep method tracks
		var walk_anim: Animation = ap.get_animation("ual_walk")
		var has_method_track: bool = false
		for ti: int in range(walk_anim.get_track_count()):
			if walk_anim.track_get_type(ti) == Animation.TYPE_METHOD and walk_anim.track_get_key_count(ti) >= 2:
				has_method_track = true
		_assert_true(has_method_track, "ual_walk has exact foot-plant TYPE_METHOD footstep track")

		# Natural tucked arms + zero leg splay
		for ac: String in ["ual_walk", "sprint", "jog", "jump_start", "jump_air"]:
			var a: Animation = ap.get_animation(ac)
			var max_ax: float = _max_lateral_arm_x(a, rb_sk, rb_bip)
			var lim: float = 0.35 if ac in ["ual_walk", "sprint", "jog"] else 0.38
			_assert_true(max_ax <= lim, "Clip '%s' arms tucked naturally (max|x|=%.2f <= %.2f)" % [ac, max_ax, lim])
		var max_jx: float = _max_lateral_thigh_x(ap.get_animation("jump_air"), rb_sk, rb_bip)
		_assert_true(max_jx <= 0.14, "Clip 'jump_air' has zero leg splay (max|x|=%.2f)" % max_jx)

		# Straight wrists + true anatomical inward palms across Walk, Jog, Sprint, Jump & Driving!
		for wc: String in ["ual_walk", "sprint", "jog", "jump_start", "jump_air", "jump_land", "driving"]:
			var wa: Animation = ap.get_animation(wc)
			var w_deg: float = _max_wrist_bend_deg(wa, rb_sk, rb_bip)
			_assert_true(w_deg <= 18.0, "Clip '%s' wrists straight & natural (max_bend=%.1f deg <= 18)" % [wc, w_deg])
			var min_inward: float = _min_palm_inward_dot(wa, rb_sk, rb_bip)
			_assert_true(min_inward >= 0.55, "Clip '%s' anatomical palms face inward (min_inward=%.2f >= 0.55)" % [wc, min_inward])

		# Natural finger curl (non-zero relaxed curl on Walk/Idle, semi-fist on Sprint/Driving)
		var walk_curl: float = _avg_finger_curl_deg(ap.get_animation("ual_walk"), rb_sk)
		var sprint_curl: float = _avg_finger_curl_deg(ap.get_animation("sprint"), rb_sk)
		var drive_curl: float = _avg_finger_curl_deg(ap.get_animation("driving"), rb_sk)
		_assert_true(walk_curl >= 12.0 and walk_curl <= 40.0, "Walk has relaxed natural finger curl (%.1f deg)" % walk_curl)
		_assert_true(sprint_curl >= 38.0, "Sprint has athletic semi-fist finger curl (%.1f deg)" % sprint_curl)
		_assert_true(drive_curl >= 45.0, "Driving has wheel-grip finger curl (%.1f deg)" % drive_curl)

	# 6. On-Foot Movement, Sprint & Jump Test
	var start_pos: Vector3 = player.global_position
	Input.action_press("move_forward")
	await _step_physics(24)
	_assert_true(String(player.call("get_current_animation")) == "ual_walk", "ual_walk active")
	player.call("set_sprint_override", true)
	await _step_physics(28)
	_assert_true(String(player.call("get_current_animation")) == "sprint", "sprint active")
	Input.action_press("jump")
	await _step_physics(4)
	Input.action_release("jump")
	await _step_physics(6)
	var j_anim: String = String(player.call("get_current_animation"))
	_assert_true(j_anim == "jump_start" or j_anim == "jump_air", "jump clip active (%s)" % j_anim)
	player.call("set_sprint_override", false)
	Input.action_release("move_forward")
	await _step_physics(45)
	_assert_true(start_pos.distance_to(player.global_position) > 1.8, "Player walked/sprinted/jumped smoothly (dist=%.2fm)" % start_pos.distance_to(player.global_position))

	# 7. Verify Player Cannot Push Parked Car Alone
	player.global_position = vehicle.global_position + Vector3(-1.45, 0.05, 0.0)
	var parked_before: Vector3 = vehicle.global_position
	for _i: int in range(36):
		player.velocity = Vector3(4.0, 0.0, 0.0)
		player.move_and_slide()
		await physics_frame
	var pushed_dist: float = Vector2(vehicle.global_position.x - parked_before.x, vehicle.global_position.z - parked_before.z).length()
	_assert_true(pushed_dist < 0.03, "Player cannot push parked car (disp=%.4fm)" % pushed_dist)
	_assert_true(player.global_position.x < vehicle.global_position.x - 1.0, "Player still stops solidly outside car body (px=%.2f)" % player.global_position.x)

	# 8. Real Hinged Door Open -> Roof-Duck Seat Entry -> Ackermann Turn & Body Roll -> Grounded Exit
	_assert_true(vehicle.get("_door_fl") != null and vehicle.get("_door_fr") != null, "Real hinged Door_FL and Door_FR nodes bound")
	_assert_true((vehicle.get("_model_wheels") as Array).size() == 4, "All 4 hatchback wheels bound")

	player.global_position = vehicle.global_position + Vector3(-1.95, 0.05, 0.36)
	await _step_physics(8)
	var sensor: Area3D = player.get_node("InteractionSensor") as Area3D
	_assert_true(sensor.call("get_current_target") != null, "InteractionSensor detected car door")
	var event_bus: Node = root.get_node("EventBus")
	event_bus.emit_signal("interact_requested")
	await _step_physics(38)
	var door_open_mid: float = float(vehicle.call("get_door_open_amount", true))
	_assert_true(door_open_mid > 0.50, "Real Door_FL physically swung open (open=%.2f)" % door_open_mid)
	await _step_physics(22)
	var mid_seat_dist: float = Vector2(player.global_position.x - vehicle.global_position.x, player.global_position.z - vehicle.global_position.z).length()
	_assert_true(player.visible and mid_seat_dist < 1.40, "Player visibly stepping through open doorframe toward seat (dist=%.2fm)" % mid_seat_dist)
	await _step_physics(90)
	_assert_true(bool(vehicle.call("is_driven")), "Vehicle entered after door open, roof-duck seat step & close")
	_assert_true(player.visible and String(player.call("get_current_animation")) == "driving", "Driver VISIBLE inside car playing 'driving' clip")
	_assert_true(float(vehicle.call("get_door_open_amount", true)) < 0.15, "Door_FL cleanly closed after entering")
	_assert_true(not on_foot_hud.visible and driving_hud.visible, "HUD switched to DrivingHUD")

	# Test free orbit camera inside vehicle
	var vcam: Node3D = vehicle.get_node("VehicleCamera") as Node3D
	vcam.call("apply_look_delta", Vector2(0.45, -0.10))
	await _step_physics(6)
	_assert_true(absf(float(vcam.call("get_user_yaw_offset"))) > 0.35, "VehicleCamera orbits freely inside car (yaw_off=%.2f)" % float(vcam.call("get_user_yaw_offset")))
	vcam.call("apply_look_delta", Vector2(-0.45, 0.10))

	# Test realistic balanced acceleration, Ackermann wheel angles, visible body roll & RpmGauge telemetry
	var car_start: Vector3 = vehicle.global_position
	var max_roll_deg: float = 0.0
	var ackermann_ok: bool = false
	Input.action_press("move_forward")
	await _step_physics(45)
	Input.action_press("move_left")
	for _i: int in range(65):
		await physics_frame
		max_roll_deg = maxf(max_roll_deg, absf(float(vehicle.call("get_body_roll_deg"))))
		var angles: Vector2 = vehicle.call("get_front_steer_angles") as Vector2
		if angles.x > 0.05 and angles.x > angles.y + 0.01:
			ackermann_ok = true
	Input.action_release("move_left")
	await _step_physics(35)
	Input.action_release("move_forward")

	var speed_kmh: float = vehicle.linear_velocity.length() * 3.6
	var rpm_gauge: RpmGauge = driving_hud.get_node("RpmGauge") as RpmGauge
	_assert_true(ackermann_ok, "Ackermann front steering active (inner front wheel turns sharper than outer)")
	_assert_true(car_start.distance_to(vehicle.global_position) > 8.0 and speed_kmh > 22.0 and speed_kmh < 78.0, "Balanced realistic car acceleration & turn (dist=%.2fm, speed=%.1f km/h)" % [car_start.distance_to(vehicle.global_position), speed_kmh])
	_assert_true(max_roll_deg >= 1.5 and max_roll_deg <= 12.0, "Realistic visible cornering body roll (max_roll=%.2f deg)" % max_roll_deg)
	_assert_true(vehicle.global_transform.basis.y.dot(Vector3.UP) > 0.90, "Vehicle stayed upright safely (up_dot=%.2f)" % vehicle.global_transform.basis.y.dot(Vector3.UP))
	_assert_true(int(rpm_gauge.get_speed_text()) >= 15, "RpmGauge live digital speed synced (%s km/h, gear=%s)" % [rpm_gauge.get_speed_text(), rpm_gauge.get_gear_text()])

	# Test grounded exit & door lifecycle
	vehicle.call("exit_vehicle")
	await _step_physics(8)
	var seat_exit_dist: float = Vector2(player.global_position.x - vehicle.global_position.x, player.global_position.z - vehicle.global_position.z).length()
	_assert_true(seat_exit_dist < 0.85, "Exit starts seated INSIDE cabin doorway (dist=%.2fm)" % seat_exit_dist)
	_assert_true(float(vehicle.call("get_door_open_amount", true)) > 0.35, "Door_FL swung open on exit")
	await _step_physics(78)
	_assert_true(not bool(vehicle.call("is_driven")) and on_foot_hud.visible and player.visible, "Smooth grounded exit restored player & OnFootHUD")
	_assert_true(absf(player.global_position.y) < 0.20, "Player feet grounded flush on asphalt after exit (y=%.3f)" % player.global_position.y)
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


func _min_palm_inward_dot(anim: Animation, sk: Skeleton3D, bip: Node3D) -> float:
	var min_dot: float = 1.0
	for frac: float in [0.0, 0.25, 0.5, 0.75]:
		_sample_pose_at(anim, sk, anim.length * frac)
		for side_sign: float in [1.0, -1.0]:
			var s_lbl: String = "L" if side_sign > 0.0 else "R"
			var h_xf: Transform3D = bip.transform * sk.get_bone_global_pose(sk.find_bone("Bip01 %s Hand" % s_lbl))
			var palm_normal: Vector3 = h_xf.basis.y.normalized()
			# Inward toward torso is -X for Left (+1) and +X for Right (-1), allowing natural downward tilt.
			var inward_score: float = palm_normal.dot(Vector3(-side_sign, -0.35, 0.0).normalized())
			min_dot = minf(min_dot, inward_score)
	return min_dot


func _avg_finger_curl_deg(anim: Animation, sk: Skeleton3D) -> float:
	var total_deg: float = 0.0
	var count: int = 0
	for side: String in ["L", "R"]:
		for fg: String in ["Finger1", "Finger2", "Finger3", "Finger4"]:
			var bname: String = "Bip01 %s %s" % [side, fg]
			var bi: int = sk.find_bone(bname)
			if bi == -1:
				continue
			var ti: int = anim.find_track(NodePath("Bip01/Skeleton3D:" + bname), Animation.TYPE_ROTATION_3D)
			if ti == -1:
				continue
			var rest_q: Quaternion = sk.get_bone_rest(bi).basis.orthonormalized().get_rotation_quaternion()
			var pose_q: Quaternion = anim.rotation_track_interpolate(ti, anim.length * 0.5)
			total_deg += rad_to_deg(rest_q.angle_to(pose_q))
			count += 1
	return total_deg / float(maxi(count, 1))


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
		print("=== ALL v0.8.0 SMOKE TESTS PASSED ===")
		quit(0)
	else:
		print("=== SMOKE TESTS FAILED (%d) ===" % _failures.size())
		for f: String in _failures:
			print("  - ", f)
		quit(1)
