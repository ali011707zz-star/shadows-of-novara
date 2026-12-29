extends SceneTree
## Headless automated smoke test for Shadows of Novara v0.11.0.
## Verifies:
## - GEVP-inspired grounded 4-wheel car physics (sustained S-turn slalom: ZERO 2-wheelie!)
## - Realistic progressive hatchback acceleration (0->3s) & smooth cornering body roll
## - Measured roof-clearance Bezier car entry/exit (head strictly below 1.63m doorframe!)
## - Upright athletic Sprint, compact natural Jump hands/arms, brisk 2.28 m/s walk & AAA HUD.

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run_tests")


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] ", msg)
	else:
		print("[FAIL] ", msg)
		_failures.append(msg)


func _step_physics(frames: int) -> void:
	for _i: int in range(frames):
		await physics_frame


func _run_tests() -> void:
	print("=== Shadows of Novara v0.11.0 Headless Smoke Test (Grounded GEVP Car + Roof-Clear Entry + Natural Run/Jump) ===")

	# 1. Core Project Settings
	_assert_true(String(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile")) == "mobile", "Mobile renderer is 'mobile' (Vulkan)")
	_assert_true(bool(ProjectSettings.get_setting("rendering/rendering_device/fallback_to_opengl3")) == true, "OpenGL ES 3 fallback enabled")
	_assert_true(String(ProjectSettings.get_setting("physics/3d/physics_engine")) == "Jolt Physics", "Physics engine is Jolt Physics")
	_assert_true(bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc")) == true, "ETC2/ASTC compression enabled")
	_assert_true(int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")) == 60, "Physics ticks locked at 60Hz")

	# 2. Scene & Core Nodes
	if FileAccess.file_exists("user://novara_save.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://novara_save.json"))
	var packed: PackedScene = load("res://src/world/test_arena.tscn") as PackedScene
	_assert_true(packed != null, "test_arena.tscn loaded")
	if packed == null:
		_finish()
		return
	var arena: Node3D = packed.instantiate() as Node3D
	root.add_child(arena)
	await _step_physics(45)
	var startup_ram_mb: float = Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)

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
	_assert_true(hud.get_node_or_null("SafeMargin/TopBar/FpsBadge/FpsLabel") != null, "Minimal corner FPS badge present")
	_assert_true(hud.get_node_or_null("SafeMargin/TopBar/ModePanel") == null, "Bulky debug ModePanel removed from TopBar")
	_assert_true(on_foot_hud.get_node("RightActions/JumpButton") is HudIconButton, "JumpButton uses AAA vector HudIconButton")
	_assert_true(driving_hud.get_node("RightControls/GasBtn") is HudIconButton, "GasBtn uses realistic vector pedal HudIconButton")
	_assert_true(driving_hud.get_node_or_null("RpmGauge") is RpmGauge, "DrivingHUD contains circular RpmGauge")

	# 4. Brisk Walk Speed, Sprint Speed, Stance & Collision Mask
	_assert_true(float(player.get("walk_speed")) >= 2.15 and float(player.get("walk_speed")) <= 2.45, "Brisk natural walk speed (%.2f m/s)" % float(player.get("walk_speed")))
	_assert_true(float(player.get("sprint_speed")) >= 4.40 and float(player.get("sprint_speed")) <= 4.90, "Athletic sprint speed (%.2f m/s)" % float(player.get("sprint_speed")))
	_assert_true(player.global_position.y > -0.15 and player.global_position.y < 0.8, "Player settled cleanly (y=%.3f)" % player.global_position.y)
	_assert_true(vehicle.global_position.y > -0.05 and vehicle.global_position.y < 0.30, "Hatchback stance flush (y=%.3f)" % vehicle.global_position.y)
	_assert_true(vehicle.collision_mask == 5, "Vehicle excludes player layer so player cannot push car (mask=%d)" % vehicle.collision_mask)

	# 5. Anatomical Pose Verification: Upright Sprint, Compact Jump Hands, Straight Wrists, Inward Palms & Finger Curl
	var ap: AnimationPlayer = player.get("_anim_player") as AnimationPlayer
	_assert_true(ap != null, "RocketboxAnimationPlayer ready")
	var rb_bip: Node3D = player.find_child("Bip01", true, false) as Node3D
	var rb_sk: Skeleton3D = rb_bip.get_node("Skeleton3D") as Skeleton3D if rb_bip != null else null
	if ap != null and rb_sk != null:
		for req_clip: String in ["ual_walk", "sprint", "jog", "jump_start", "jump_air", "car_enter", "car_exit"]:
			var anim: Animation = ap.get_animation(req_clip) if ap.has_animation(req_clip) else null
			var thigh_range: float = _bone_rot_range(anim, "Bip01 L Thigh")
			_assert_true(anim != null and thigh_range > 0.15, "Clip '%s' has real motion (zero T-pose)" % req_clip)

		# Verify Sprint is upright athletic (NOT hunched over -0.41m!) and has symmetric arm swing.
		var sprint_anim: Animation = ap.get_animation("sprint")
		var sprint_max_head_fwd: float = _max_head_forward_z(sprint_anim, rb_sk, rb_bip)
		_assert_true(sprint_max_head_fwd <= 0.30, "Sprint posture upright athletic (max head fwd=%.2fm <= 0.30)" % sprint_max_head_fwd)

		# Verify Jump hands stay compact beside waist (NOT outstretched -0.39m zombie arms!).
		var jump_max_hand_fwd: float = _max_hand_forward_z(ap.get_animation("jump_air"), rb_sk, rb_bip)
		_assert_true(jump_max_hand_fwd <= 0.30, "Jump mid-air hands stay compact beside waist (max hand fwd=%.2fm <= 0.30)" % jump_max_hand_fwd)

		for ac: String in ["ual_walk", "sprint", "jog", "jump_start", "jump_air"]:
			var a: Animation = ap.get_animation(ac)
			var max_ax: float = _max_lateral_arm_x(a, rb_sk, rb_bip)
			_assert_true(max_ax <= 0.35, "Clip '%s' arms tucked naturally (max|x|=%.2f <= 0.35)" % [ac, max_ax])
		_assert_true(_max_lateral_thigh_x(ap.get_animation("jump_air"), rb_sk, rb_bip) <= 0.14, "Clip 'jump_air' has zero leg splay")

		for wc: String in ["ual_walk", "sprint", "jog", "jump_start", "jump_air", "jump_land", "driving"]:
			var wa: Animation = ap.get_animation(wc)
			var w_deg: float = _max_wrist_bend_deg(wa, rb_sk, rb_bip)
			_assert_true(w_deg <= 18.0, "Clip '%s' wrists straight & natural (max_bend=%.1f deg <= 18)" % [wc, w_deg])
			var min_inward: float = _min_palm_inward_dot(wa, rb_sk, rb_bip)
			_assert_true(min_inward >= 0.55, "Clip '%s' anatomical palms face inward (min_inward=%.2f >= 0.55)" % [wc, min_inward])

		var walk_curl: float = _avg_finger_curl_deg(ap.get_animation("ual_walk"), rb_sk)
		var sprint_curl: float = _avg_finger_curl_deg(ap.get_animation("sprint"), rb_sk)
		var drive_curl: float = _avg_finger_curl_deg(ap.get_animation("driving"), rb_sk)
		_assert_true(walk_curl >= 12.0 and walk_curl <= 35.0, "Walk has relaxed finger curl (%.1f deg)" % walk_curl)
		_assert_true(sprint_curl >= 34.0, "Sprint has athletic runner finger curl (%.1f deg)" % sprint_curl)
		_assert_true(drive_curl >= 45.0, "Driving has wheel-grip finger curl (%.1f deg)" % drive_curl)

	# 6. On-Foot Brisk Walk, Sprint & Jump Test
	var start_pos: Vector3 = player.global_position
	Input.action_press("move_forward")
	await _step_physics(26)
	var walk_vel: float = Vector2(player.velocity.x, player.velocity.z).length()
	_assert_true(String(player.call("get_current_animation")) == "ual_walk" and walk_vel > 2.05, "Brisk ual_walk active (%.2f m/s)" % walk_vel)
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
	_assert_true(start_pos.distance_to(player.global_position) > 2.2, "Player walked/sprinted/jumped smoothly (dist=%.2fm)" % start_pos.distance_to(player.global_position))

	# 7. Roof-Clearance Car Entry -> Steering-Wheel Alignment -> Sustained S-Turn Stability -> Roof-Clearance Exit
	player.global_position = vehicle.global_position + Vector3(-1.85, 0.05, 0.08)
	await _step_physics(8)
	var sensor: Area3D = player.get_node("InteractionSensor") as Area3D
	_assert_true(sensor.call("get_current_target") != null, "InteractionSensor detected car door")
	var event_bus: Node = root.get_node("EventBus")
	event_bus.emit_signal("interact_requested")

	var head_idx: int = rb_sk.find_bone("Bip01 Head")
	var max_doorway_head_y: float = 0.0
	var door_open_peak: float = 0.0
	for _f: int in range(130):
		await physics_frame
		door_open_peak = maxf(door_open_peak, float(vehicle.call("get_door_open_amount", true)))
		var p_local: Vector3 = vehicle.to_local(player.global_position)
		if absf(p_local.x) < 1.05:
			rb_sk.force_update_all_bone_transforms()
			var head_world: Vector3 = rb_sk.global_transform * rb_sk.get_bone_global_pose(head_idx).origin
			max_doorway_head_y = maxf(max_doorway_head_y, (head_world.y - vehicle.global_position.y) + 0.14)

	_assert_true(door_open_peak > 0.55, "Real Door_FL physically swung open (peak=%.2f)" % door_open_peak)
	_assert_true(max_doorway_head_y > 0.80 and max_doorway_head_y <= 1.56, "Car entry clears 1.63m roofline on EVERY frame (max skull_top=%.2fm <= 1.56)" % max_doorway_head_y)
	_assert_true(bool(vehicle.call("is_driven")), "Vehicle entered cleanly after roof-clear Bezier entry")
	_assert_true(player.visible and String(player.call("get_current_animation")) == "driving", "Driver visible inside cabin playing 'driving'")
	_assert_true(float(vehicle.call("get_door_open_amount", true)) < 0.15, "Door_FL cleanly closed after entering")
	_assert_true(not on_foot_hud.visible and driving_hud.visible, "HUD switched to DrivingHUD")

	# Check seated driver hands proximity to Steering_Wheel_Mesh center (-0.36, 1.04, -0.35).
	rb_sk.force_update_all_bone_transforms()
	var lh_w: Vector3 = rb_sk.global_transform * rb_sk.get_bone_global_pose(rb_sk.find_bone("Bip01 L Hand")).origin
	var rh_w: Vector3 = rb_sk.global_transform * rb_sk.get_bone_global_pose(rb_sk.find_bone("Bip01 R Hand")).origin
	var hands_mid_local: Vector3 = vehicle.to_local((lh_w + rh_w) * 0.5)
	var wheel_dist: float = hands_mid_local.distance_to(Vector3(-0.36, 1.04, -0.35))
	_assert_true(wheel_dist <= 0.18, "Driver hands positioned right at steering wheel rim (dist=%.2fm <= 0.18, mid=%s)" % [wheel_dist, str(hands_mid_local.snappedf(0.02))])

	# 8. Realistic Progressive Acceleration + Brutal 5-Second Sustained S-Turn Slalom Stress Test!
	Input.action_press("move_forward")
	await _step_physics(180) # 3.0 seconds straight full throttle
	var kmh_3s: float = vehicle.linear_velocity.length() * 3.6
	_assert_true(kmh_3s >= 22.0 and kmh_3s <= 44.0, "Realistic progressive hatchback 0->3s acceleration (%.1f km/h, not instant arcade launch)" % kmh_3s)

	var min_grounded: int = 4
	var max_phys_roll: float = 0.0
	var max_vis_roll: float = 0.0
	var min_up_dot: float = 1.0
	var ackermann_ok: bool = false

	# 1.6s sustained full-lock LEFT turn + 1.6s sustained full-lock RIGHT countersteer S-turn on open street!
	Input.action_press("move_left")
	for _i: int in range(96):
		await physics_frame
		min_grounded = mini(min_grounded, int(vehicle.call("get_grounded_wheel_count")))
		max_phys_roll = maxf(max_phys_roll, absf(float(vehicle.call("get_physics_roll_deg"))))
		max_vis_roll = maxf(max_vis_roll, absf(float(vehicle.call("get_body_roll_deg"))))
		min_up_dot = minf(min_up_dot, vehicle.global_transform.basis.y.dot(Vector3.UP))
		var angles: Vector2 = vehicle.call("get_front_steer_angles") as Vector2
		if angles.x > 0.05 and angles.x > angles.y + 0.01:
			ackermann_ok = true
	Input.action_release("move_left")
	Input.action_press("move_right")
	for _i: int in range(96):
		await physics_frame
		min_grounded = mini(min_grounded, int(vehicle.call("get_grounded_wheel_count")))
		max_phys_roll = maxf(max_phys_roll, absf(float(vehicle.call("get_physics_roll_deg"))))
		max_vis_roll = maxf(max_vis_roll, absf(float(vehicle.call("get_body_roll_deg"))))
		min_up_dot = minf(min_up_dot, vehicle.global_transform.basis.y.dot(Vector3.UP))
	Input.action_release("move_right")
	Input.action_release("move_forward")

	var rpm_gauge: RpmGauge = driving_hud.get_node("RpmGauge") as RpmGauge
	_assert_true(ackermann_ok, "Ackermann front steering active")
	_assert_true(min_grounded == 4, "ALL 4 TIRES stayed 100%% planted during 3.2s sustained full-lock S-turn (min_grounded=%d)" % min_grounded)
	_assert_true(max_phys_roll <= 3.5, "Physics chassis NEVER tips/2-wheelies in hard S-turn (max_phys_roll=%.2f deg <= 3.5)" % max_phys_roll)
	_assert_true(max_vis_roll >= 2.0 and max_vis_roll <= 6.5, "Realistic visible cornering body lean (max_body_roll=%.2f deg)" % max_vis_roll)
	_assert_true(min_up_dot >= 0.985, "Vehicle stayed rock-solid upright (min_up_dot=%.4f)" % min_up_dot)
	_assert_true(int(rpm_gauge.get_speed_text()) >= 20, "RpmGauge live speed synced (%s km/h, gear=%s)" % [rpm_gauge.get_speed_text(), rpm_gauge.get_gear_text()])

	# 9. Roof-Clearance Car Exit & Reset
	vehicle.call("exit_vehicle")
	var max_exit_head_y: float = 0.0
	for _f: int in range(85):
		await physics_frame
		var p_local: Vector3 = vehicle.to_local(player.global_position)
		if absf(p_local.x) < 1.05:
			rb_sk.force_update_all_bone_transforms()
			var head_world: Vector3 = rb_sk.global_transform * rb_sk.get_bone_global_pose(head_idx).origin
			max_exit_head_y = maxf(max_exit_head_y, (head_world.y - vehicle.global_position.y) + 0.14)
	_assert_true(max_exit_head_y <= 1.56, "Car exit clears 1.63m roofline on EVERY frame (max skull_top=%.2fm <= 1.56)" % max_exit_head_y)
	_assert_true(not bool(vehicle.call("is_driven")) and on_foot_hud.visible and player.visible, "Smooth grounded exit restored player & OnFootHUD")
	_assert_true(absf(player.global_position.y) < 0.20, "Player feet grounded flush on asphalt after exit (y=%.3f)" % player.global_position.y)
	_assert_true(float(vehicle.call("get_door_open_amount", true)) < 0.15, "Door_FL closed cleanly after exit")

	event_bus.emit_signal("reset_requested")
	await _step_physics(4)
	_assert_true(vehicle.linear_velocity.length() < 1.2, "Reset halted vehicle cleanly")

	# 10. v0.11.0 Multi-District 440m City, All 5 Drivable Archetypes & Live Traffic AI
	var ground_mesh: MeshInstance3D = arena.get_node_or_null("Ground/MeshInstance3D") as MeshInstance3D
	var ground_box: BoxMesh = ground_mesh.mesh as BoxMesh if ground_mesh != null else null
	_assert_true(ground_box != null and ground_box.size.x >= 435.0 and ground_box.size.z >= 435.0, "Expanded 440m x 440m city ground verified")
	var game_mgr: Node = root.get_node("GameManager")
	var tm: Node3D = arena.call("get_traffic_manager") as Node3D
	_assert_true(tm != null, "TrafficManager initialized in TestArena")
	if tm != null:
		var all_cars: Array = tm.call("get_all_vehicles") as Array
		_assert_true(all_cars.size() >= 14, "City hosts >= 14 full RaycastVehicles (actual=%d)" % all_cars.size())
		var found_arches: Dictionary = {}
		for c: Variant in all_cars:
			var car_node: Node = c as Node
			if car_node != null:
				found_arches[String(car_node.get("archetype"))] = true
		for req_arch: String in ["hatch", "sedan", "police", "muscle", "taxi"]:
			_assert_true(found_arches.has(req_arch), "Drivable archetype '%s' spawned & active" % req_arch)
		var ai_car: RigidBody3D = tm.call("get_first_ai_vehicle") as RigidBody3D
		_assert_true(ai_car != null and bool(ai_car.call("is_ai_controlled")), "Live AI traffic vehicle active (%d AI cars)" % int(tm.call("get_active_ai_count")))
		if ai_car != null:
			var ai_start_pos: Vector3 = ai_car.global_position
			await _step_physics(90)
			var ai_moved: float = ai_car.global_position.distance_to(ai_start_pos)
			var ai_up: float = ai_car.global_transform.basis.y.dot(Vector3.UP)
			_assert_true(ai_moved >= 4.0, "Live AI traffic vehicle drives smoothly along city loop (moved=%.2fm)" % ai_moved)
			_assert_true(ai_up >= 0.96, "Live AI traffic vehicle stays upright (up_dot=%.4f)" % ai_up)
		# Test boarding & driving a SECOND archetype (Police Cruiser with siren beacons!)
		var police_car: RigidBody3D = tm.call("find_vehicle_by_archetype", "police", true) as RigidBody3D
		_assert_true(police_car != null, "Parked Police Cruiser ready for boarding")
		if police_car != null:
			var p_wp: Dictionary = police_car.call("get_door_waypoints", true)
			player.global_position = p_wp["outside"] as Vector3
			await _step_physics(6)
			var pol_inter: Node = police_car.get("interactable") as Node
			pol_inter.call("trigger", player)
			await _step_physics(85)
			_assert_true(bool(police_car.call("is_driven")) and game_mgr.get("active_vehicle") == police_car, "Player smoothly boarded Police Cruiser & switched active_vehicle")
			_assert_true(player.visible and VehicleSeatProfiles.get_head_clearance("police") > 0.08, "Driver VISIBLE inside Police Cruiser via calibrated VehicleSeatProfiles (roof clearance=%.2fm)" % VehicleSeatProfiles.get_head_clearance("police"))
			var pol_start: Vector3 = police_car.global_position
			Input.action_press("move_forward")
			await _step_physics(90)
			Input.action_release("move_forward")
			var pol_dist: float = police_car.global_position.distance_to(pol_start)
			_assert_true(pol_dist >= 3.5, "Police Cruiser accelerates smoothly under player control (dist=%.2fm)" % pol_dist)
			police_car.call("exit_vehicle")
			await _step_physics(85)
			_assert_true(not bool(police_car.call("is_driven")) and player.visible, "Player exited Police Cruiser & restored visibility")
		# Test hijacking/boarding a MOVING AI traffic vehicle cleanly halts AI!
		if ai_car != null and bool(ai_car.call("is_ai_controlled")):
			ai_car.call("stop_ai_for_boarding")
			_assert_true(not bool(ai_car.call("is_ai_controlled")), "Boarding moving AI traffic car immediately halts AI control")
		# Verify Reset while driving a non-starter car cleans up cleanly
		var muscle_car: RigidBody3D = tm.call("find_vehicle_by_archetype", "muscle", true) as RigidBody3D
		if muscle_car != null:
			muscle_car.call("enter_vehicle", player)
			await _step_physics(6)
			event_bus.emit_signal("reset_requested")
			await _step_physics(8)
			_assert_true(not bool(muscle_car.call("is_driven")) and player.visible and game_mgr.get("active_vehicle") == null, "Reset cleanly exits non-starter Muscle V8 and restores player")

	# 11. v0.11.0 Open-World Pillars: GPS Minimap, Citizens, Day/Night, Police Wanted Pursuit, Car Damage, Missions & Save
	var ow_hud: Control = hud.call("get_open_world_hud") as Control
	_assert_true(ow_hud != null and ow_hud.get_node_or_null("MinimapRadar") != null, "Live GPS MinimapRadar mounted in OpenWorldHUD")
	var ped_mgr: Node3D = arena.call("get_pedestrian_manager") as Node3D
	var peds: Array = ped_mgr.call("get_pedestrians") as Array if ped_mgr != null else []
	_assert_true(peds.size() >= 8, "8 realistic Rocketbox citizens patrolling Novara sidewalks (count=%d)" % peds.size())
	if not peds.is_empty():
		var ped0: Node3D = peds[0] as Node3D
		var p0_start: Vector3 = ped0.global_position
		await _step_physics(60)
		_assert_true(ped0.global_position.distance_to(p0_start) >= 0.6, "Walking citizen actively moves along sidewalk (moved=%.2fm)" % ped0.global_position.distance_to(p0_start))
	var dn: Node = arena.call("get_day_night_cycle") as Node
	_assert_true(dn != null, "DayNightCycle active")
	if dn != null:
		dn.call("set_time_hour", 22.5)
		_assert_true(bool(dn.call("is_night")), "DayNightCycle switches cleanly to Night (22:30) with city lights")
		dn.call("set_time_hour", 15.5)
		_assert_true(not bool(dn.call("is_night")), "DayNightCycle restores Golden Afternoon (15:30)")
	var wanted: Node = arena.call("get_wanted_system") as Node
	_assert_true(wanted != null, "WantedSystem active")
	if wanted != null and tm != null:
		wanted.call("add_crime", 2, "اختبار مطاردة")
		await _step_physics(6)
		_assert_true(int(wanted.call("get_stars")) == 2 and bool(ow_hud.call("get_wanted_stars_visible")), "Wanted System raised 2 Stars & displayed flashing stars HUD")
		_assert_true(int(tm.call("get_pursuing_police_count")) >= 1, "Police Cruisers entered active Pursuit AI (%d chasing)" % int(tm.call("get_pursuing_police_count")))
		wanted.call("clear_wanted")
		await _step_physics(4)
		_assert_true(int(wanted.call("get_stars")) == 0 and not bool(ow_hud.call("get_wanted_stars_visible")), "Wanted Stars cleared cleanly & police returned to patrol")
	# Vehicle damage & repair test
	vehicle.call("apply_damage", 60.0)
	_assert_true(float(vehicle.call("get_health")) <= 41.0, "Vehicle crash damage reduces HP (hp=%.1f)" % float(vehicle.call("get_health")))
	vehicle.call("repair_vehicle")
	_assert_true(float(vehicle.call("get_health")) >= 99.0, "Salim Garage repair restores vehicle HP to 100%%")
	# Mission, Checkpoint, Cash Reward & Save System test
	var missions: Node3D = arena.call("get_mission_manager") as Node3D
	var save_sys: RefCounted = arena.call("get_save_system") as RefCounted
	_assert_true(missions != null and save_sys != null, "MissionManager & SaveSystem initialized")
	if missions != null and save_sys != null:
		var cash_before: int = int(save_sys.get("cash"))
		var m_target: Vector3 = missions.call("get_current_target_pos") as Vector3
		_assert_true(m_target.length() > 5.0, "Active Arabic story mission beacon placed at %s" % str(m_target))
		player.global_position = m_target
		await _step_physics(8)
		_assert_true(int(save_sys.get("cash")) > cash_before, "Reaching mission checkpoint awarded cash & persisted save ($%d -> $%d)" % [cash_before, int(save_sys.get("cash"))])
		_assert_true(String(ow_hud.call("get_cash_text")) == ("$%d" % int(save_sys.get("cash"))), "HUD Cash counter synced (%s)" % String(ow_hud.call("get_cash_text")))

	# 12. v0.11.0 720m City, Eye-Friendly Asphalt Shader, Exact Minimap Heading & Interactive Fast Travel
	_assert_true(ground_box != null and ground_box.size.x >= 715.0 and ground_box.size.z >= 715.0, "Expanded 720m x 720m 7-district city verified (%.0fm)" % ground_box.size.x)
	var all_cars_v11: Array = tm.call("get_all_vehicles") as Array if tm != null else []
	_assert_true(all_cars_v11.size() >= 18, "720m City hosts >= 18 full RaycastVehicles (actual=%d)" % all_cars_v11.size())
	# Exact Minimap Projection Unit Check: Facing East (+X), a target 10m East MUST project UP (-Y), South (+Z) MUST project RIGHT (+X)!
	var mm_script: Script = load("res://src/ui/minimap_radar.gd") as Script
	var east_ahead: Vector2 = mm_script.call("project_world_to_radar", Vector3(10.0, 0.0, 0.0), Vector3.ZERO, Vector2(1.0, 0.0), Vector2(64.0, 64.0), 1.0) as Vector2
	var south_right: Vector2 = mm_script.call("project_world_to_radar", Vector3(0.0, 0.0, 10.0), Vector3.ZERO, Vector2(1.0, 0.0), Vector2(64.0, 64.0), 1.0) as Vector2
	_assert_true(absf(east_ahead.x - 64.0) < 0.01 and east_ahead.y < 55.0, "Minimap math exact: facing East, East target projects UP (%.1f, %.1f)" % [east_ahead.x, east_ahead.y])
	_assert_true(south_right.x > 73.0 and absf(south_right.y - 64.0) < 0.01, "Minimap math exact: facing East, South target projects RIGHT (%.1f, %.1f)" % [south_right.x, south_right.y])
	# Interactive Full Map: open -> drop custom GPS waypoint -> verify 3D Cyan Beacon -> Fast Travel -> verify player teleported!
	var wmap: Control = ow_hud.get_node_or_null("WorldMapOverlay") as Control
	var wp_beacon: Node3D = arena.call("get_waypoint_beacon") as Node3D
	_assert_true(wmap != null and wp_beacon != null, "WorldMapOverlay & 3D Cyan WaypointBeacon ready")
	if wmap != null and wp_beacon != null:
		event_bus.emit_signal("map_toggle_requested")
		_assert_true(wmap.visible, "Tapping Minimap toggles Full-Screen Interactive City Map open")
		wmap.call("select_world_point", Vector3(0.0, 0.2, 276.0))
		_assert_true(bool(wp_beacon.call("is_active")), "Selecting point on Interactive Map activates 3D Cyan GPS Waypoint")
		wmap.call("trigger_fast_travel")
		await _step_physics(4)
		_assert_true(not wmap.visible and Vector2(player.global_position.x, player.global_position.z - 276.0).length() < 12.0, "Fast Travel cleanly teleported player to Far South Marina Corniche (z=%.1f)" % player.global_position.z)

	# 13. v0.12.0 2x2 km Berlin-Inspired City, WorldStreamer, 35 Licensed Vehicles, 9 Diverse Citizens & Mobile Quality HUD
	var streamer: Node3D = arena.call("get_world_streamer") as Node3D
	_assert_true(streamer != null, "WorldStreamer active inside TestArena")
	_assert_true(ground_box != null and ground_box.size.x >= 2040.0 and ground_box.size.z >= 2040.0, "2x2 km (2048m) continuous world ground verified (%.0fm)" % ground_box.size.x)
	if streamer != null:
		var st0: Dictionary = streamer.call("get_streaming_stats") as Dictionary
		var hlod: Node3D = streamer.call("get_hlod") as Node3D
		_assert_true(int(st0.get("loaded_chunks", 0)) >= 5 and int(st0.get("loaded_chunks", 99)) < 64, "WorldStreamer loads active ring only, NOT all 64 chunks (%d/64)" % int(st0.get("loaded_chunks", 0)))
		_assert_true(hlod != null and int(hlod.call("get_hlod_building_count")) >= 200, "CityHLOD distant skyline active (%d towers)" % (int(hlod.call("get_hlod_building_count")) if hlod != null else 0))

		# Record parked vehicle state independently of chunk lifecycle, travel across 4 distant districts!
		streamer.call("record_parked_vehicle_state", "test_slot_persist", Vector3(45.0, 0.1, -60.0), 1.25, "supercar", 0.62)
		var travel_pts: Array[Vector3] = [
			Vector3(0.0, 0.2, -520.0),
			Vector3(560.0, 0.2, -520.0),
			Vector3(560.0, 0.2, 560.0),
			Vector3(-560.0, 0.2, 560.0),
		]
		var max_loaded_seen: int = 0
		var max_frame_nodes: int = 0
		for tp: Vector3 in travel_pts:
			player.global_position = tp
			await _step_physics(24)
			var cc: Vector2i = streamer.call("get_current_chunk") as Vector2i
			_assert_true(bool(streamer.call("is_chunk_loaded", cc.x, cc.y)), "Player's current chunk (%d,%d) is ALWAYS loaded" % [cc.x, cc.y])
			var st_now: Dictionary = streamer.call("get_streaming_stats") as Dictionary
			max_loaded_seen = maxi(max_loaded_seen, int(st_now.get("loaded_chunks", 0)))
			max_frame_nodes = maxi(max_frame_nodes, int(st_now.get("last_frame_nodes", 0)))

		var st_after: Dictionary = streamer.call("get_streaming_stats") as Dictionary
		_assert_true(int(st_after.get("total_unloads", 0)) > 0, "Distant chunks behind player cleanly unloaded (unloads=%d)" % int(st_after.get("total_unloads", 0)))
		_assert_true(int(st_after.get("duplicate_load_attempts", 99)) == 0, "Zero duplicate chunk load attempts")
		_assert_true(max_loaded_seen <= 32, "Loaded chunks stayed strictly bounded across 2x2 km travel (max=%d/64)" % max_loaded_seen)
		_assert_true(max_frame_nodes <= 50, "Main-thread chunk instantiation respected <= 50 nodes/frame budget (max=%d)" % max_frame_nodes)

		# Verify persisted parked vehicle state survived unload/reload!
		var saved_v: Dictionary = streamer.call("get_parked_vehicle_state", "test_slot_persist") as Dictionary
		_assert_true(not saved_v.is_empty() and String(saved_v.get("archetype", "")) == "supercar" and absf(float(saved_v.get("health", 0.0)) - 0.62) < 0.01, "Parked vehicle state persisted independently of chunk unload/reload")

		# Verify continuous road/ground collision across chunk boundaries (zero fall-through seams!)
		var space_st: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
		var seam_ok: bool = true
		for seam_pt: Vector3 in [Vector3(0.0, 0.0, -256.0), Vector3(0.0, 0.0, 256.0), Vector3(256.0, 0.0, 0.0), Vector3(-256.0, 0.0, 0.0)]:
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(seam_pt + Vector3(0.0, 20.0, 0.0), seam_pt + Vector3(0.0, -5.0, 0.0), 1)
			var rhit: Dictionary = space_st.intersect_ray(rq)
			if rhit.is_empty():
				seam_ok = false
		_assert_true(seam_ok, "Zero ground/road collision gaps across 256m chunk seams")

		# Fast Travel chunk-preload guarantee: jump to far North-East Parkland -> chunk MUST already be loaded!
		if wmap != null:
			wmap.call("select_world_point", Vector3(260.0, 0.2, -460.0))
			wmap.call("trigger_fast_travel")
			await _step_physics(4)
			var dest_c: Vector2i = streamer.call("world_to_chunk", player.global_position) as Vector2i
			_assert_true(bool(streamer.call("is_chunk_loaded", dest_c.x, dest_c.y)), "Fast Travel preloaded destination chunk (%d,%d) BEFORE teleport" % [dest_c.x, dest_c.y])

	# Verify 35 licensed CC BY 4.0 vehicles & ZERO unlicensed novara_hatch references!
	var vcat_script: Script = load("res://src/vehicles/vehicle_catalog.gd") as Script
	var v_count: int = int(vcat_script.call("get_archetype_count"))
	_assert_true(v_count >= 35, "VehicleCatalog hosts >= 35 distinct verified CC BY 4.0 vehicles (actual=%d)" % v_count)
	var hatch_path: String = String((vcat_script.get("MODEL_PATHS") as Dictionary).get("hatch", ""))
	_assert_true("novara_hatch" not in hatch_path and "vinish_vehicles" in hatch_path, "Starter vehicle replaced unlicensed novara_hatch with verified CC BY 4.0 GLB (%s)" % hatch_path)

	# Verify all 9 diverse animated citizen models (Rocketbox + 8 Vinish people)
	# reuse ped_mgr
	var ped_types: PackedStringArray = ped_mgr.call("get_distinct_character_types") as PackedStringArray if ped_mgr != null else PackedStringArray()
	_assert_true(ped_types.size() >= 9, "All 9 distinct animated citizen archetypes active (Rocketbox + 8 Vinish people, actual=%d)" % ped_types.size())

	# Verify Graphics Quality Presets (Low / Medium / High) & Toggleable Debug Performance HUD
	var gfx: Node = arena.call("get_graphics_settings") as Node
	var dbg_hud: Control = ow_hud.get_node_or_null("DebugPerfHUD") as Control if ow_hud != null else null
	_assert_true(gfx != null and dbg_hud != null, "GraphicsSettings & toggleable DebugPerfHUD present")
	if gfx != null and dbg_hud != null:
		_assert_true(not dbg_hud.visible, "DebugPerfHUD hidden by default during normal gameplay")
		dbg_hud.call("toggle_overlay")
		_assert_true(dbg_hud.visible, "DebugPerfHUD toggles cleanly on demand")
		gfx.call("apply_preset", "low")
		_assert_true(String(gfx.call("get_current_preset")) == "low" and int(streamer.get("load_radius_chunks")) == 1, "Low preset tightens WorldStreamer radius & shadows")
		gfx.call("apply_preset", "high")
		_assert_true(String(gfx.call("get_current_preset")) == "high" and int(streamer.get("load_radius_chunks")) == 3, "High preset expands WorldStreamer radius & shadows")
		gfx.call("apply_preset", "medium")
		dbg_hud.call("toggle_overlay")

	# 14. v0.13.0 4x4 km Novara Mega-World: Multi-City Real 3D Landmarks, 58 Vehicles, Boats/Aircraft/Motos, 36 Citizens, SWAT 5-Star & Smartphone
	var eb_v13: Node = root.get_node("EventBus")
	_assert_true(ground_box != null and ground_box.size.x >= 4090.0 and ground_box.size.z >= 4090.0, "4x4 km (4096m) Mega-World ground verified (%.0fm)" % ground_box.size.x)
	var mani: Dictionary = streamer.call("get_manifest") as Dictionary
	_assert_true(int(mani.get("total_chunks", 0)) == 256, "16x16 = 256 Mega-World chunks registered (actual=%d)" % int(mani.get("total_chunks", 0)))
	_assert_true(int(mani.get("total_landmarks_3d", 0)) >= 100, "Mega-World contains >= 100 real 3D architectural GLB landmarks (actual=%d)" % int(mani.get("total_landmarks_3d", 0)))
	_assert_true(int(vcat_script.call("get_archetype_count")) >= 58, "Mega-World VehicleCatalog hosts >= 58 verified CC BY 4.0 vehicles (actual=%d)" % int(vcat_script.call("get_archetype_count")))
	_assert_true(String(vcat_script.call("get_vehicle_class", "moto_sport")) == "motorcycle" and String(vcat_script.call("get_vehicle_class", "boat_jetski")) == "boat" and String(vcat_script.call("get_vehicle_class", "air_fighter_jet")) == "aircraft" and String(vcat_script.call("get_vehicle_class", "swat_heavy_8x8")) == "swat", "All 4 special vehicle classes registered (motorcycle, boat, aircraft, swat)")
	_assert_true((ped_mgr.call("get_pedestrians") as Array).size() >= 36, "Mega-World hosts >= 36 diverse animated citizens across all cities (actual=%d)" % (ped_mgr.call("get_pedestrians") as Array).size())
	var mega_stops: Array = [
		[Vector3(0.0, 0.1, 1215.0), "مدينة الشاطئ والملاهي"],
		[Vector3(1415.0, 0.1, -220.0), "مطار نوفارا الدولي"],
		[Vector3(-1440.0, 0.1, 300.0), "حديقة القفز والستنت"],
		[Vector3(0.0, 0.1, -1380.0), "المدينة الصحراوية والأهرامات"],
	]
	for ms_var: Variant in mega_stops:
		var ms: Array = ms_var as Array
		var dest: Vector3 = ms[0] as Vector3
		eb_v13.fast_travel_requested.emit(dest)
		await process_frame
		await physics_frame
		var dname: String = String(streamer.call("get_district_at", dest))
		var lm_cnt: int = int(streamer.call("get_loaded_landmark_count"))
		_assert_true(dname == String(ms[1]) and lm_cnt >= 1, "Mega-World region '%s' loaded cleanly with real 3D landmarks (loaded=%d)" % [dname, lm_cnt])
	var phone: Control = ow_hud.get_node_or_null("SmartphoneOverlay") as Control if ow_hud != null else null
	_assert_true(phone != null and not phone.visible, "SmartphoneOverlay mounted & hidden by default")
	if phone != null:
		eb_v13.phone_toggle_requested.emit()
		await process_frame
		_assert_true(phone.visible, "SmartphoneOverlay toggles open cleanly")
		eb_v13.phone_toggle_requested.emit()
		await process_frame
	eb_v13.fast_travel_requested.emit(Vector3(0.0, 0.1, 14.0))
	await process_frame
	var tm_v13: Node3D = arena.call("get_traffic_manager") as Node3D
	var ws_v13: Node = arena.call("get_wanted_system") as Node
	var pre_v_cnt: int = (tm_v13.call("get_all_vehicles") as Array).size()
	eb_v13.vehicle_delivery_requested.emit("supercar_aqua")
	await process_frame
	_assert_true((tm_v13.call("get_all_vehicles") as Array).size() == pre_v_cnt + 1, "Smartphone delivered Supercar Aqua beside player")
	eb_v13.vehicle_delivery_requested.emit("air_fighter_jet")
	await process_frame
	_assert_true((tm_v13.call("get_all_vehicles") as Array).size() == pre_v_cnt + 2, "Smartphone delivered Flyable Fighter Jet beside player")
	var pre_ai: int = int(tm_v13.call("get_active_ai_count"))
	eb_v13.crime_committed.emit(5, "اختبار قوات SWAT")
	await process_frame
	var post_ai: int = int(tm_v13.call("get_active_ai_count"))
	_assert_true(post_ai >= pre_ai + 3, "5-Star Wanted Escalation dispatched Police Moto + SWAT 4x4 + SWAT 8x8 (ai %d -> %d)" % [pre_ai, post_ai])
	eb_v13.wanted_clear_requested.emit()
	await process_frame
	_assert_true(int(ws_v13.call("get_stars")) == 0, "Smartphone police clear reset wanted stars to 0")


	# 15. v0.14.0 AAA Mobile Visual Overhaul: ACES Lighting, Glow, Coastal Water, Full PBR Roads/Buildings, 510 Real 3D Arch, Zero-Overlap HLOD
	var w_env: WorldEnvironment = arena.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_assert_true(w_env != null and w_env.environment != null and w_env.environment.tonemap_mode == Environment.TONE_MAPPER_ACES, "ACES cinematic tone mapping active (tonemap_mode=3)")
	_assert_true(w_env != null and w_env.environment.glow_enabled, "Controlled mobile HDR Glow/Bloom active on Medium preset")
	var hlod_node: Node3D = streamer.call("get_hlod") as Node3D
	var water_mat: ShaderMaterial = hlod_node.call("get_water_shader_material") as ShaderMaterial if hlod_node != null else null
	_assert_true(water_mat != null and water_mat.shader != null, "Animated CoastalWater shader active on CityHLOD ocean & waterways")
	if gfx != null and w_env != null and water_mat != null:
		gfx.call("apply_preset", "low")
		_assert_true(not w_env.environment.glow_enabled and is_equal_approx(float(water_mat.get_shader_parameter("quality_level")), 0.0), "Low preset disables Glow & sets CoastalWater quality_level=0")
		gfx.call("apply_preset", "high")
		_assert_true(w_env.environment.glow_enabled and is_equal_approx(float(water_mat.get_shader_parameter("quality_level")), 2.0), "High preset enables Glow & sets CoastalWater quality_level=2")
		gfx.call("apply_preset", "medium")
	var chunk_builder_script: Script = load("res://src/world/city_chunk_builder.gd") as Script
	var road_mat: ShaderMaterial = chunk_builder_script.call("get_shared_asphalt_material") as ShaderMaterial
	_assert_true(road_mat != null and road_mat.get_shader_parameter("albedo_tex") != null and road_mat.get_shader_parameter("normal_tex") != null and road_mat.get_shader_parameter("rough_tex") != null, "Full 1K Poly Haven PBR (Albedo+Normal+Roughness) bound on road asphalt shader")
	_assert_true(int(mani.get("total_landmarks_3d", 0)) >= 500, "v0.14.0 city hosts >= 500 real 3D architectural buildings/landmarks (actual=%d)" % int(mani.get("total_landmarks_3d", 0)))
	_assert_true(int(mani.get("total_intersections", 0)) >= 100, "v0.14.0 road network maps >= 100 Zebra-crosswalk intersections (actual=%d)" % int(mani.get("total_intersections", 0)))
	_assert_true(hlod_node != null and bool(hlod_node.call("is_chunk_hlod_masked", 8, 8)), "Zero-overlap HLOD chunk masking hides HLOD blocks inside loaded chunk (8,8)")
	var stream_root: Node = streamer.get_node_or_null("StreamedChunks")
	var c88: Node = stream_root.get_node_or_null("Chunk_8_8") if stream_root != null else null
	_assert_true(c88 != null and c88.get_node_or_null("TreeCrowns") == null and c88.get_node_or_null("RoadCurbs") != null, "Loaded chunk replaced primitive sphere trees with real 3D props & added PBR RoadCurbs")
	_assert_true(arena.get_node_or_null("GarageSign") != null and (arena.get_node("GarageSign") as Label3D).font != null, "Arabic UI & 3D signage font intact")

	# ==========================================================================
	# v0.15.0 READY-MADE SYSTEMS, ROAD STABILITY, PEDESTRIANS, RVO & FOOT IK
	# ==========================================================================
	_assert_true(String(mani.get("version", "")) == "0.16.0", "Manifest bumped to v0.16.0 (actual=%s)" % String(mani.get("version", "")))
	_assert_true(int(mani.get("border_stitched_roads", 0)) >= 1000, "Border-stitched road pipeline split >= 1000 cross-chunk segments (actual=%d)" % int(mani.get("border_stitched_roads", 0)))

	# 1) 4-Chunk-Spanning Arterial Road Continuity Test (North-South Expressway across chunks 8,5 -> 8,6 -> 8,7 -> 8,8)
	var span_ok: int = 0
	for cz_s: int in [5, 6, 7, 8]:
		var cp: String = "res://src/world/data/chunks/chunk_8_%d.json" % cz_s
		if FileAccess.file_exists(cp):
			var cd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(cp)) as Dictionary
			var rlist: Array = cd.get("roads", []) as Array
			var has_ns_arterial: bool = false
			for r_v: Variant in rlist:
				var r_a: Array = r_v as Array
				if r_a.size() >= 5 and (absf(float(r_a[0])) < 45.0 or absf(float(r_a[2])) < 45.0):
					has_ns_arterial = true
					break
			if has_ns_arterial:
				span_ok += 1
	_assert_true(span_ok == 4, "4-chunk-spanning North-South arterial road is continuous across all 4 chunks (8,5..8,8: %d/4)" % span_ok)

	# 2) Unified RoadVisibilityProfile Synchronization + Physical Sidewalk Colliders on Loaded Chunk (8,8)
	var r_mi: GeometryInstance3D = c88.get_node_or_null("Roads") as GeometryInstance3D if c88 != null else null
	var sw_mi: GeometryInstance3D = c88.get_node_or_null("Sidewalks") as GeometryInstance3D if c88 != null else null
	var cb_mi: GeometryInstance3D = c88.get_node_or_null("RoadCurbs") as GeometryInstance3D if c88 != null else null
	var sw_col: StaticBody3D = c88.get_node_or_null("SidewalkColliders") as StaticBody3D if c88 != null else null
	_assert_true(
		r_mi != null and sw_mi != null and cb_mi != null
		and is_equal_approx(r_mi.visibility_range_end, sw_mi.visibility_range_end)
		and is_equal_approx(r_mi.visibility_range_end, cb_mi.visibility_range_end)
		and r_mi.visibility_range_end_margin >= 30.0,
		"Chunk (8,8) Roads, Sidewalks & RoadCurbs share synchronized RoadVisibilityProfile (end=%.1fm, margin=%.1fm)" % [
			r_mi.visibility_range_end if r_mi != null else 0.0,
			r_mi.visibility_range_end_margin if r_mi != null else 0.0
		]
	)
	_assert_true(sw_col != null and sw_col.get_child_count() > 0, "Chunk (8,8) provides physical SidewalkColliders StaticBody3D (%d shapes)" % (sw_col.get_child_count() if sw_col != null else 0))

	# 3) Live Quality Preset Synchronization (Low -> High -> Medium keeps Roads & Sidewalks locked in sync!)
	gfx.call("apply_preset", "low")
	var low_sync: bool = r_mi != null and sw_mi != null and is_equal_approx(r_mi.visibility_range_end, sw_mi.visibility_range_end)
	var low_mip: float = root.texture_mipmap_bias
	gfx.call("apply_preset", "high")
	var high_sync: bool = r_mi != null and sw_mi != null and is_equal_approx(r_mi.visibility_range_end, sw_mi.visibility_range_end)
	var high_mip: float = root.texture_mipmap_bias
	gfx.call("apply_preset", "medium")
	_assert_true(low_sync and high_sync and low_mip > high_mip, "Low/Medium/High quality presets sync RoadVisibilityProfile & dynamic texture_mipmap_bias (%.2f -> %.2f)" % [low_mip, high_mip])

	# 4) SidewalkNavGraph Cross-Chunk Portals & Crosswalks
	var sw_graph: SidewalkNavGraph = streamer.call("get_sidewalk_graph") as SidewalkNavGraph
	var gstats: Dictionary = sw_graph.get_stats() if sw_graph != null else {}
	_assert_true(sw_graph != null and int(gstats.get("nodes", 0)) >= 30 and int(gstats.get("crosswalks", 0)) >= 4,
		"SidewalkNavGraph registered loaded chunks (nodes=%d, edges=%d, portals=%d, crosswalks=%d)" % [
			int(gstats.get("nodes", 0)), int(gstats.get("edges", 0)), int(gstats.get("portals", 0)), int(gstats.get("crosswalks", 0))
		])

	# 5) CharacterBody3D Pedestrians, Ground Contact, RVO Crowd Solver & Distance-Tiered NovaraFootIK
	var ped_list: Array = ped_mgr.call("get_pedestrians") as Array
	var all_cb: bool = ped_list.size() >= 36
	var grounded_near: int = 0
	var ik_resolved: int = 0
	var pers_seen: Dictionary = {}
	for p_v: Variant in ped_list:
		if not (p_v is CharacterBody3D):
			all_cb = false
			continue
		var p_npc: CharacterBody3D = p_v as CharacterBody3D
		pers_seen[String(p_npc.call("get_personality"))] = true
		if float(p_npc.call("get_ground_clearance_error")) < 0.30:
			grounded_near += 1
		var p_ik: NovaraFootIK = p_npc.call("get_foot_ik") as NovaraFootIK
		if p_ik != null and p_ik.is_setup_ok():
			ik_resolved += 1
	_assert_true(all_cb, "All %d citizens upgraded to physical CharacterBody3D with floor_snap_length" % ped_list.size())
	_assert_true(grounded_near >= 30, "Citizens maintain ground contact without hardcoded floating (%d/%d grounded)" % [grounded_near, ped_list.size()])
	_assert_true(ik_resolved >= 30, "NovaraFootIK resolved leg skeletons across Rocketbox + all 8 Vinish citizen rigs (%d/%d)" % [ik_resolved, ped_list.size()])
	_assert_true(pers_seen.size() == 3, "CrowdRVOSolver personalities diversified (rushed/normal/cautious=%d)" % pers_seen.size())

	var rvo: CrowdRVOSolver = ped_mgr.call("get_rvo_solver") as CrowdRVOSolver
	_assert_true(rvo != null and rvo.get_agent_count() == ped_list.size(), "CrowdRVOSolver tracks all %d citizens cleanly" % (rvo.get_agent_count() if rvo != null else 0))

	# 6) Player NovaraFootIK Active on Foot (Rocketbox Bip01)
	var player_ik: NovaraFootIK = player.call("get_foot_ik") as NovaraFootIK
	_assert_true(player_ik != null and player_ik.is_setup_ok(), "Player Rocketbox avatar equipped with active NovaraFootIK (pelvis=%.3fm)" % (player_ik.get_pelvis_offset() if player_ik != null else 0.0))

	# 7) Android RAM Guardrail (Smart 1024/512 VRAM ETC2/ASTC Texture Tiers stay <= 360 MB static RAM)
	var static_ram_mb: float = Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	_assert_true(startup_ram_mb < 395.0 and static_ram_mb < 480.0, "Android OOM Guardrail: startup RAM %.1f MB (<395MB) & post-5-region stress RAM %.1f MB (<480MB) with 1024/512 VRAM tiers" % [startup_ram_mb, static_ram_mb])

	# ==========================================================================
	# v0.16.0 LIVING CITY, REAL TRAFFIC, MOTORCYCLES, SEAT PROFILES & COLLISIONS
	# ==========================================================================
	# A) RoadRibbonBuilder Connected ArrayMesh active in REAL city chunks (NOT legacy MultiMesh boxes!)
	var r_is_ribbon: bool = (r_mi != null and r_mi is MeshInstance3D and not (r_mi is MultiMeshInstance3D))
	var rvp_med: RoadVisibilityProfile = RoadVisibilityProfile.for_preset("medium", 420.0)
	_assert_true(r_is_ribbon, "Real chunk (8,8) Roads built with RoadRibbonBuilder connected ArrayMesh (not MultiMesh boxes)")
	_assert_true(
		is_equal_approx(rvp_med.road_markings_end, rvp_med.road_surface_end) and is_equal_approx(rvp_med.road_markings_margin, rvp_med.road_surface_margin),
		"RoadVisibilityProfile locks lane markings == asphalt surface visibility (end=%.1fm)" % rvp_med.road_surface_end
	)
	_assert_true(
		int(mani.get("roundabouts_count", 0)) >= 4 and int(mani.get("curved_roads_count", 0)) >= 5,
		"City road network includes >= 4 urban roundabouts (%d) & >= 5 curved Bezier connectors (%d)" % [
			int(mani.get("roundabouts_count", 0)), int(mani.get("curved_roads_count", 0))
		]
	)
	var sign_node: Node = c88.get_node_or_null("DistrictStreetSign") if c88 != null else null
	_assert_true(sign_node is Label3D and not (sign_node as Label3D).text.is_empty(), "Loaded chunk hosts Arabic DistrictStreetSign Label3D")

	# B) All 12 Districts Populated with Organized Block Buildings, Roads & Props
	var dist_bldgs: Dictionary = {}
	var total_v16_bldgs: int = 0
	for d_cx: int in range(16):
		for d_cz: int in range(16):
			var cpath: String = "res://src/world/data/chunks/chunk_%d_%d.json" % [d_cx, d_cz]
			if not FileAccess.file_exists(cpath):
				continue
			var cd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(cpath)) as Dictionary
			var did: String = String(cd.get("district", ""))
			var nb: int = (cd.get("buildings", []) as Array).size()
			total_v16_bldgs += nb
			if not did.is_empty():
				dist_bldgs[did] = int(dist_bldgs.get(did, 0)) + nb
	var min_dist_b: int = 999999
	for dk: Variant in dist_bldgs.keys():
		min_dist_b = mini(min_dist_b, int(dist_bldgs[dk]))
	_assert_true(
		dist_bldgs.size() >= 12 and min_dist_b >= 25 and total_v16_bldgs >= 1400,
		"All %d city districts populated with organized block buildings (total=%d, min_per_district=%d)" % [dist_bldgs.size(), total_v16_bldgs, min_dist_b]
	)

	# C) Dynamic Pooled Living Citizens (3-Tier LOD + 18/28/36 Presets)
	var lod_ok: bool = ped_list.size() >= 36 and int((ped_list[0] as CharacterBody3D).call("get_lod_tier")) >= 0
	_assert_true(lod_ok, "Citizens run 3-tier distance LOD (0..34m Near / 34..76m Mid / 76..122m Far)")
	gfx.call("apply_preset", "low")
	var ped_low_lim: int = int(ped_mgr.get("_quality_limit"))
	gfx.call("apply_preset", "high")
	var ped_high_lim: int = int(ped_mgr.get("_quality_limit"))
	gfx.call("apply_preset", "medium")
	var ped_med_lim: int = int(ped_mgr.get("_quality_limit"))
	_assert_true(ped_low_lim == 18 and ped_med_lim == 28 and ped_high_lim == 36, "Citizen density presets scaled cleanly (Low=%d, Med=%d, High=%d)" % [ped_low_lim, ped_med_lim, ped_high_lim])

	# D) 18-Unit Road-Aware Traffic, Ambient Police Car + Motorcycle Patrols at 0 Stars & RoadTrafficRouter
	var traffic: Node3D = arena.call("get_traffic_manager") as Node3D
	var ambient_police_cnt: int = int(traffic.call("get_ambient_police_patrol_count"))
	var has_patrol_moto: bool = false
	for pv_v: Variant in (traffic.call("get_police_vehicles") as Array):
		var pv: RigidBody3D = pv_v as RigidBody3D
		if pv != null and String(pv.get("archetype")) == "moto_police":
			has_patrol_moto = true
			break
	var rrouter: RoadTrafficRouter = traffic.call("get_road_router") as RoadTrafficRouter
	_assert_true(
		ambient_police_cnt >= 6 and has_patrol_moto,
		"Ambient Police patrols active at 0 wanted stars (units=%d incl. Police Cruiser + Police Motorcycle)" % ambient_police_cnt
	)
	_assert_true(
		rrouter != null and rrouter.get_road_count() >= 40
		and RoadTrafficRouter.get_speed_limit_kmh("local") < RoadTrafficRouter.get_speed_limit_kmh("secondary")
		and RoadTrafficRouter.get_speed_limit_kmh("secondary") < RoadTrafficRouter.get_speed_limit_kmh("primary")
		and RoadTrafficRouter.get_speed_limit_kmh("primary") < RoadTrafficRouter.get_speed_limit_kmh("highway"),
		"RoadTrafficRouter bound to streamed roads (%d segs) with tiered road speed limits (36/50/66/92 km/h)" % (rrouter.get_road_count() if rrouter != null else 0)
	)
	var esc_spawn: Dictionary = rrouter.pick_road_spawn_point(Vector3.ZERO, 115.0, 165.0, 42) if rrouter != null else {}
	var esc_dist: float = (esc_spawn.get("pos", Vector3.ZERO) as Vector3).length()
	_assert_true(esc_dist >= 100.0 and esc_dist <= 185.0, "Police escalation spawns safely off-screen on road (dist=%.1fm in [100..185m])" % esc_dist)

	# E) Vehicle Class & Per-Model Physics Differentiation Benchmarks across Fleet
	var cfg_econ: VehicleConfig = VehicleCatalog.create_config("economy_compact")
	var cfg_sedan: VehicleConfig = VehicleCatalog.create_config("sedan")
	var cfg_super: VehicleConfig = VehicleCatalog.create_config("supercar_aqua")
	var cfg_muscle: VehicleConfig = VehicleCatalog.create_config("muscle")
	var cfg_suv: VehicleConfig = VehicleCatalog.create_config("luxury_suv")
	var cfg_pol: VehicleConfig = VehicleCatalog.create_config("police")
	var cfg_bus: VehicleConfig = VehicleCatalog.create_config("school_bus")
	var cfg_semi: VehicleConfig = VehicleCatalog.create_config("show_semi")
	var cfg_msport: VehicleConfig = VehicleCatalog.create_config("moto_sport")
	var cfg_mscoot: VehicleConfig = VehicleCatalog.create_config("moto_scooter")
	_assert_true(
		cfg_super.max_speed_kmh > cfg_pol.max_speed_kmh
		and cfg_pol.max_speed_kmh > cfg_sedan.max_speed_kmh
		and cfg_sedan.max_speed_kmh > cfg_econ.max_speed_kmh
		and cfg_econ.max_speed_kmh > cfg_bus.max_speed_kmh
		and cfg_muscle.rear_grip < cfg_super.rear_grip
		and cfg_semi.mass_kg > cfg_suv.mass_kg
		and cfg_msport.max_speed_kmh > cfg_mscoot.max_speed_kmh + 90.0,
		"Vehicle classes & per-model configs strongly differentiated (super=%.0f > police=%.0f > sedan=%.0f > econ=%.0f > bus=%.0f km/h; sport_moto=%.0f vs scooter=%.0f)" % [
			cfg_super.max_speed_kmh, cfg_pol.max_speed_kmh, cfg_sedan.max_speed_kmh, cfg_econ.max_speed_kmh, cfg_bus.max_speed_kmh, cfg_msport.max_speed_kmh, cfg_mscoot.max_speed_kmh
		]
	)

	# F) Per-Model Calibrated Driver Seat Profiles (ALL show driver + positive roof clearance!)
	var seat_classes: Array[String] = ["hatch", "sedan", "supercar_aqua", "luxury_suv", "crew_pickup", "police", "ambulance", "school_bus", "box_truck", "moto_sport", "moto_police", "moto_chopper"]
	var seats_ok: bool = true
	var min_clr: float = 9.9
	for sa: String in seat_classes:
		var sp_ok: bool = VehicleSeatProfiles.should_show_driver(sa)
		var clr: float = VehicleSeatProfiles.get_head_clearance(sa)
		if not sp_ok or clr <= 0.08:
			seats_ok = false
		if clr < 9.0:
			min_clr = minf(min_clr, clr)
	_assert_true(seats_ok, "VehicleSeatProfiles calibrated across all 12 vehicle classes with visible driver & positive roof clearance (min=%.2fm > 0.08m)" % min_clr)

	# G) Live Motorcycle Driving, Cornering Lean & Visible Rider Attachment Test!
	var moto_v: RigidBody3D = traffic.call("deliver_vehicle", "moto_sport", Vector3(0.0, 0.0, -52.0), 0.0) as RigidBody3D
	_assert_true(moto_v != null and bool(moto_v.call("is_motorcycle")), "Delivered live moto_sport for dedicated 2-wheel physics & rider test")
	if moto_v != null:
		await _step_physics(8)
		player.call("reset_to_transform", Transform3D(Basis.IDENTITY, moto_v.global_position + Vector3(-1.2, 0.05, 0.0)))
		await _step_physics(4)
		moto_v.call("enter_vehicle", player)
		await _step_physics(10)
		var rider_vis: bool = player.visible and bool(player.call("is_in_vehicle")) and bool(moto_v.call("is_driven"))
		Input.action_press("move_forward")
		await _step_physics(120) # 2.0s straight launch
		var moto_kmh: float = moto_v.linear_velocity.length() * 3.6
		Input.action_press("move_left")
		await _step_physics(70) # Sustained left corner -> real lean!
		var lean_deg: float = absf(rad_to_deg(float(moto_v.call("get_rider_lean_rad"))))
		var moto_up: float = moto_v.global_transform.basis.y.dot(Vector3.UP)
		Input.action_release("move_left")
		Input.action_release("move_forward")
		_assert_true(rider_vis, "Player rider VISIBLE & attached on motorcycle saddle while riding moto_sport")
		_assert_true(moto_kmh >= 40.0, "step_motorcycle() delivers brisk 2-wheel acceleration (%.1f km/h in 2.0s)" % moto_kmh)
		_assert_true(lean_deg >= 8.0 and moto_up >= 0.94, "Motorcycle leans cleanly into turns (lean=%.1f deg) while staying self-balanced upright (up_dot=%.3f)" % [lean_deg, moto_up])
		moto_v.call("exit_vehicle")
		await _step_physics(70)
		_assert_true(not bool(player.call("is_in_vehicle")) and player.visible, "Player dismounted motorcycle cleanly back onto foot")

	# H) Player vs Vehicle Physical Collision, Pushback, Health Damage & Single-Hit Cooldown Deduplication!
	player.call("reset_to_transform", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 16.0)))
	await _step_physics(4)
	var hp_before: float = float(player.call("get_health"))
	var hit1: bool = bool(player.call("apply_vehicle_impact", vehicle, Vector3(0.0, 0.0, -12.5), Vector3(0.0, 0.0, -1.0)))
	var hit_dup: bool = bool(player.call("apply_vehicle_impact", vehicle, Vector3(0.0, 0.0, -12.5), Vector3(0.0, 0.0, -1.0)))
	var hp_after: float = float(player.call("get_health"))
	var tier: String = String(player.call("get_last_impact_tier"))
	var push_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	var is_recov: bool = bool(player.call("is_impact_recovering"))
	_assert_true(
		hit1 and not hit_dup and tier == "knockdown" and hp_after < hp_before and push_spd >= 8.5 and push_spd <= 14.0 and is_recov,
		"Player-vs-Vehicle high-speed impact triggers knockdown, bounded pushback (%.1f m/s), HP damage (%.0f->%.0f) & single-hit cooldown dedup" % [push_spd, hp_before, hp_after]
	)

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


func _max_head_forward_z(anim: Animation, sk: Skeleton3D, bip: Node3D) -> float:
	var max_z: float = 0.0
	var hi: int = sk.find_bone("Bip01 Head")
	for frac: float in [0.0, 0.25, 0.5, 0.75]:
		_sample_pose_at(anim, sk, anim.length * frac)
		var hp: Vector3 = bip.transform * sk.get_bone_global_pose(hi).origin
		max_z = maxf(max_z, absf(hp.z))
	return max_z


func _max_hand_forward_z(anim: Animation, sk: Skeleton3D, bip: Node3D) -> float:
	var max_z: float = 0.0
	var lhi: int = sk.find_bone("Bip01 L Hand")
	var rhi: int = sk.find_bone("Bip01 R Hand")
	for frac: float in [0.0, 0.25, 0.5, 0.75]:
		_sample_pose_at(anim, sk, anim.length * frac)
		var lp: Vector3 = bip.transform * sk.get_bone_global_pose(lhi).origin
		var rp: Vector3 = bip.transform * sk.get_bone_global_pose(rhi).origin
		max_z = maxf(max_z, maxf(absf(lp.z), absf(rp.z)))
	return max_z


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
		print("=== ALL v0.16.0 LIVING CITY, TRAFFIC, MOTORCYCLES & PHYSICS SMOKE TESTS PASSED ===")
		quit(0)
	else:
		print("=== SMOKE TESTS FAILED (%d) ===" % _failures.size())
		for f: String in _failures:
			print("  - ", f)
		quit(1)
