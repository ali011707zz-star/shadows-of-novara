extends SceneTree
## Headless smoke test for v0.6.0 — cohesive realistic Old Town Novara,
## planar Poly Haven PBR (zero triplanar!), real HDRI sky, OpenGameArt audio,
## retargeted UAL1 Sprint/Jog/Jump/CarEnter/CarExit, 5-speed automatic sedan,
## stance height verification, smooth enter/exit transitions, and LTR HUD lock.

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
	print("=== Shadows of Novara Smoke Test (v0.6.0 Grand Novara Overhaul) ===")

	# 1. Mobile & Physics Settings
	_assert_true(String(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile")) == "mobile", "Mobile renderer is 'mobile' (Vulkan)")
	_assert_true(bool(ProjectSettings.get_setting("rendering/rendering_device/fallback_to_opengl3")) == true, "OpenGL ES 3 fallback enabled")
	_assert_true(String(ProjectSettings.get_setting("physics/3d/physics_engine")) == "Jolt Physics", "Physics engine is Jolt Physics")
	_assert_true(bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc")) == true, "ETC2/ASTC compression enabled")
	_assert_true(int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")) == 60, "Physics ticks locked at 60Hz")
	_assert_true(int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size.mobile")) == 1024, "Mobile shadow map optimized to 1024")
	_assert_true(int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/screen_space_aa")) == 0, "Mobile FXAA disabled for FPS")

	# 2. Arabic & Arrow Font Glyphs
	var custom_font_path: String = String(ProjectSettings.get_setting("gui/theme/custom_font"))
	var font: Font = load(custom_font_path) as Font
	_assert_true(font != null, "Custom font loaded: " + custom_font_path)
	if font != null:
		var missing: Array[String] = []
		for i: int in range("سمندقفزركض←→↑↓»".length()):
			if not font.has_char("سمندقفزركض←→↑↓»".unicode_at(i)):
				missing.append("سمندقفزركض←→↑↓»"[i])
		_assert_true(missing.is_empty(), "Bundled font has all Arabic & arrow glyphs")

	# 3. Scene & District Verification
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
	var city_blocks: Node3D = arena.get_node_or_null("CityBlocks") as Node3D
	var city_audio: Node = arena.get_node_or_null("CityAudio")
	var env_node: WorldEnvironment = arena.get_node_or_null("WorldEnvironment") as WorldEnvironment

	_assert_true(player != null and vehicle != null and hud != null, "Player, SalimSedan, HUDRoot present")
	_assert_true(city_audio != null and (city_audio.get("_foot_streams") as Array).size() >= 6, "CityAudio loaded real OpenGameArt footsteps")
	_assert_true(city_audio != null and (city_audio.get("_engine_players") as Array).size() >= 6, "CityAudio loaded 6 RPM car engine loops")
	_assert_true(env_node != null and env_node.environment.sky.sky_material is PanoramaSkyMaterial, "Real Poly Haven HDRI PanoramaSkyMaterial active")
	_assert_true(city_blocks != null and city_blocks.get_child_count() >= 45, "Realistic Novara district populated & batched (%d nodes)" % (city_blocks.get_child_count() if city_blocks else 0))

	# 4. LTR HUD Lock + Hidden Dynamic Following Joystick
	var safe_margin: Control = hud.get_node("SafeMargin") as Control
	var on_foot_hud: Control = hud.get_node("SafeMargin/OnFootHUD") as Control
	var driving_hud: Control = hud.get_node("SafeMargin/DrivingHUD") as Control
	var vj: Control = on_foot_hud.get_node("VirtualJoystick") as Control
	var cam_pivot: Node = player.get_node("CameraPivot")
	_assert_true(safe_margin.layout_direction == Control.LAYOUT_DIRECTION_LTR and on_foot_hud.layout_direction == Control.LAYOUT_DIRECTION_LTR and driving_hud.layout_direction == Control.LAYOUT_DIRECTION_LTR, "Touch HUD locked to LTR")
	_assert_true(int(vj.get("visibility_mode")) == 1 and int(vj.get("joystick_mode")) == 2, "VirtualJoystick hidden until touched & smoothly Following")
	_assert_true(float(cam_pivot.get("look_zone_start_ratio")) >= 0.48, "Camera look zone isolated to right half")

	# 5. Planar PBR (NO triplanar!) + Ground Stance Check
	var ground_mesh: MeshInstance3D = arena.get_node("Ground/MeshInstance3D") as MeshInstance3D
	var ground_mat: StandardMaterial3D = ground_mesh.material_override as StandardMaterial3D
	_assert_true(ground_mat != null and ground_mat.albedo_texture != null and ground_mat.normal_enabled, "Poly Haven PBR asphalt applied to Ground")
	_assert_true(ground_mat != null and not ground_mat.uv1_triplanar, "Ground PBR uses planar UV (zero triplanar GPU cost)")
	_assert_true(player.global_position.y > -0.15 and player.global_position.y < 0.8, "Player settled on ground (y=%.3f)" % player.global_position.y)
	_assert_true(vehicle.global_position.y > -0.045 and vehicle.global_position.y < 0.25, "OVCS Sedan stance flush (no tire sink, y=%.3f)" % vehicle.global_position.y)

	# 6. Rocketbox + UAL1 Retargeted Clips Check (with STRICT T-Pose Regression Guard!)
	var rb_ap: AnimationPlayer = player.get_node("VisualRoot").find_child("RocketboxAnimationPlayer", true, false) as AnimationPlayer
	_assert_true(rb_ap != null, "RocketboxAnimationPlayer created")
	if rb_ap != null:
		var missing_clips: Array[String] = []
		for clip: String in ["idle", "ual_walk", "sprint", "jog", "jump_start", "jump_air", "jump_land", "car_enter", "car_exit"]:
			if not rb_ap.has_animation(clip):
				missing_clips.append(clip)
		_assert_true(missing_clips.is_empty(), "All native & retargeted UAL1 clips loaded (missing=%s)" % str(missing_clips))
		for clip_chk: String in ["ual_walk", "sprint", "jog", "jump_start", "car_enter"]:
			var anim: Animation = rb_ap.get_animation(clip_chk)
			var thigh_range: float = _bone_rot_range(anim, "Bip01 L Thigh")
			var arm_range: float = _bone_rot_range(anim, "Bip01 L UpperArm")
			_assert_true(thigh_range > 0.35 or arm_range > 0.35, "Clip '%s' has real motion — zero T-pose (arm=%.2f thigh=%.2f rad)" % [clip_chk, arm_range, thigh_range])

	# 7. Real Walk -> Sprint -> Jump Test
	var start_pos: Vector3 = player.global_position
	Input.action_press("move_forward")
	await _step_physics(32)
	_assert_true(String(player.call("get_current_animation")) == "ual_walk", "Elegant UAL1 walk clip active (%s)" % String(player.call("get_current_animation")))
	Input.action_press("sprint")
	await _step_physics(30)
	_assert_true(String(player.call("get_current_animation")) == "sprint", "Real retargeted Sprint clip active (%s)" % String(player.call("get_current_animation")))
	Input.action_press("jump")
	await _step_physics(6)
	var jump_anim: String = String(player.call("get_current_animation"))
	_assert_true(jump_anim == "jump_start" or jump_anim == "jump_air", "Real retargeted Jump clip active (%s)" % jump_anim)
	Input.action_release("jump")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await _step_physics(40)
	_assert_true(start_pos.distance_to(player.global_position) > 2.5, "Player moved & jumped cleanly (dist=%.2fm)" % start_pos.distance_to(player.global_position))

	# 8. Smooth Multi-Stage Car Entry (outside door, zero roof clip!) -> 5-Speed Driving -> Smooth Exit -> Reset
	player.global_position = vehicle.global_position + Vector3(-2.1, 0.1, 0.0)
	await _step_physics(10)
	var sensor: Area3D = player.get_node("InteractionSensor") as Area3D
	_assert_true(sensor.call("get_current_target") != null, "InteractionSensor detected SalimSedan door")
	var event_bus: Node = root.get_node("EventBus")
	event_bus.emit_signal("interact_requested")
	await _step_physics(6)
	_assert_true(bool(player.call("is_transitioning_vehicle")), "Player started smooth walk-up & Sitting_Enter sequence")
	await _step_physics(28)
	var min_dist_to_car: float = Vector2(player.global_position.x - vehicle.global_position.x, player.global_position.z - vehicle.global_position.z).length()
	_assert_true(min_dist_to_car >= 1.25, "Player stays outside closed car door during entry (dist=%.2fm)" % min_dist_to_car)
	await _step_physics(65)
	_assert_true(bool(vehicle.call("is_driven")), "Vehicle entered after Sitting_Enter transition")
	_assert_true(not on_foot_hud.visible and driving_hud.visible, "HUD switched to DrivingHUD")

	var car_start: Vector3 = vehicle.global_position
	Input.action_press("move_forward")
	await _step_physics(130)
	Input.action_release("move_forward")
	var speed_kmh: float = vehicle.linear_velocity.length() * 3.6
	var drivetrain: RefCounted = vehicle.get("_drivetrain") as RefCounted
	var gear_now: int = int(drivetrain.get("gear")) if drivetrain else 0
	_assert_true(car_start.distance_to(vehicle.global_position) > 10.0 and speed_kmh > 25.0, "Sedan accelerated smoothly (dist=%.2fm, speed=%.1f km/h)" % [car_start.distance_to(vehicle.global_position), speed_kmh])
	_assert_true(gear_now >= 2, "5-speed automatic upshifted cleanly (gear=D%d)" % gear_now)
	_assert_true(speed_kmh < 78.0, "Realistic sedan acceleration (0->%.1f km/h in 2.2s, not rocket!)" % speed_kmh)
	_assert_true(vehicle.global_transform.basis.y.dot(Vector3.UP) > 0.88, "Vehicle remained upright")

	vehicle.call("exit_vehicle")
	await _step_physics(45)
	_assert_true(not bool(vehicle.call("is_driven")) and on_foot_hud.visible and player.visible, "Smooth car exit restored player & OnFootHUD")
	event_bus.emit_signal("reset_requested")
	await _step_physics(4)
	_assert_true(vehicle.linear_velocity.length() < 1.2, "Reset halted vehicle cleanly")

	_finish()


func _bone_rot_range(anim: Animation, bone_name: String) -> float:
	if anim == null:
		return 0.0
	var target_path: String = "Bip01/Skeleton3D:" + bone_name
	for ti: int in range(anim.get_track_count()):
		if anim.track_get_type(ti) != Animation.TYPE_ROTATION_3D:
			continue
		if String(anim.track_get_path(ti)) != target_path:
			continue
		var kc: int = anim.track_get_key_count(ti)
		if kc < 2:
			return 0.0
		var q0: Quaternion = anim.track_get_key_value(ti, 0) as Quaternion
		var max_angle: float = 0.0
		for ki: int in range(1, kc):
			var qk: Quaternion = anim.track_get_key_value(ti, ki) as Quaternion
			max_angle = maxf(max_angle, q0.angle_to(qk))
		return max_angle
	return 0.0


func _finish() -> void:
	if _failures.is_empty():
		print("=== ALL v0.6.0 SMOKE TESTS PASSED ===")
		quit(0)
	else:
		print("=== SMOKE TESTS FAILED (%d) ===" % _failures.size())
		for f: String in _failures:
			print("  - ", f)
		quit(1)
