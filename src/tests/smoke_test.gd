extends SceneTree
## Headless smoke test verifying project settings, Arabic & arrow font glyphs,
## LTR touch HUD layout lock, CC0 animated character, CC0 RayCast3D vehicle,
## CC0 city blocks, enter/exit transitions, driving physics, and resets.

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
	print("=== Shadows of Novara Smoke Test (v0.5.0 Realistic Assets + PBR + Audio) ===")

	# 1. Verify critical mobile/physics settings.
	_assert_true(String(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile")) == "mobile", "Mobile renderer is 'mobile' (Vulkan)")
	_assert_true(bool(ProjectSettings.get_setting("rendering/rendering_device/fallback_to_opengl3")) == true, "OpenGL ES 3 fallback enabled")
	_assert_true(String(ProjectSettings.get_setting("physics/3d/physics_engine")) == "Jolt Physics", "Physics engine is Jolt Physics")
	_assert_true(bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc")) == true, "ETC2/ASTC compression enabled")
	_assert_true(int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")) == 60, "Physics ticks locked at 60Hz")

	# 2. Verify Arabic + HUD arrow glyphs are all inside bundled font.
	var custom_font_path: String = String(ProjectSettings.get_setting("gui/theme/custom_font"))
	var font: Font = load(custom_font_path) as Font
	_assert_true(font != null, "Custom font loaded: " + custom_font_path)
	if font != null:
		var required_chars: String = "سمندقفزركض←→↑↓»"
		var missing: Array[String] = []
		for i: int in range(required_chars.length()):
			var code: int = required_chars.unicode_at(i)
			if not font.has_char(code):
				missing.append(required_chars[i])
		_assert_true(missing.is_empty(), "Bundled font has all Arabic & arrow glyphs (missing=" + str(missing) + ")")

	# 3. Load main scene and settle physics.
	var packed: PackedScene = load("res://src/world/test_arena.tscn") as PackedScene
	_assert_true(packed != null, "test_arena.tscn loaded")
	if packed == null:
		_finish()
		return

	var arena: Node3D = packed.instantiate() as Node3D
	root.add_child(arena)
	await _step_physics(40)

	var player: CharacterBody3D = arena.get_node_or_null("Player") as CharacterBody3D
	var vehicle: RigidBody3D = arena.get_node_or_null("SalimSedan") as RigidBody3D
	var hud: CanvasLayer = arena.get_node_or_null("HUDRoot") as CanvasLayer
	var city_blocks: Node3D = arena.get_node_or_null("CityBlocks") as Node3D
	var city_audio: Node = arena.get_node_or_null("CityAudio")

	_assert_true(player != null and vehicle != null and hud != null, "Player, SalimSedan, HUDRoot present")
	_assert_true(city_audio != null, "CityAudio procedural synthesizer active")
	_assert_true(city_blocks != null and city_blocks.get_child_count() >= 35, "CityBlocks populated (%d nodes)" % (city_blocks.get_child_count() if city_blocks else 0))

	if player == null or vehicle == null or hud == null:
		_finish()
		return

	# 4. Verify LTR layout lock & physical left/right button ordering.
	var safe_margin: Control = hud.get_node("SafeMargin") as Control
	var on_foot_hud: Control = hud.get_node("SafeMargin/OnFootHUD") as Control
	var driving_hud: Control = hud.get_node("SafeMargin/DrivingHUD") as Control
	var joystick: Control = on_foot_hud.get_node("VirtualJoystick") as Control
	var right_actions: Control = on_foot_hud.get_node("RightActions") as Control
	var steer_l: Control = driving_hud.get_node("LeftControls/SteerLeftBtn") as Control
	var steer_r: Control = driving_hud.get_node("LeftControls/SteerRightBtn") as Control
	var brake_btn: Control = driving_hud.get_node("RightControls/BrakeBtn") as Control
	var gas_btn: Control = driving_hud.get_node("RightControls/GasBtn") as Control

	_assert_true(safe_margin.layout_direction == Control.LAYOUT_DIRECTION_LTR, "SafeMargin locked to LTR")
	_assert_true(on_foot_hud.layout_direction == Control.LAYOUT_DIRECTION_LTR, "OnFootHUD locked to LTR")
	_assert_true(driving_hud.layout_direction == Control.LAYOUT_DIRECTION_LTR, "DrivingHUD locked to LTR")
	_assert_true(joystick.is_class("VirtualJoystick"), "Built-in VirtualJoystick active")
	_assert_true(joystick.position.x < right_actions.position.x, "VirtualJoystick left of Jump/Sprint buttons")
	_assert_true(steer_l.position.x < steer_r.position.x, "Steer Left arrow physically left of Steer Right")
	_assert_true(brake_btn.position.x < gas_btn.position.x, "Reverse/Brake arrow physically left of Gas arrow")

	# 5. Verify ground settling, anti-clip probes, Poly Haven PBR ground, GarageSign & Rocketbox avatar.
	_assert_true(player.global_position.y > -0.2 and player.global_position.y < 1.0, "Player settled on ground (y=%.3f)" % player.global_position.y)
	_assert_true(vehicle.global_position.y > -0.2 and vehicle.global_position.y < 1.0, "Vehicle settled on ground (y=%.3f)" % vehicle.global_position.y)
	var player_arm: SpringArm3D = player.get_node("CameraPivot/SpringArm3D") as SpringArm3D
	var car_arm: SpringArm3D = vehicle.get_node("VehicleCamera/SpringArm3D") as SpringArm3D
	_assert_true(player_arm.shape != null and car_arm.shape != null, "SpringArm3D sphere anti-clip probes attached")
	var garage_sign: Node3D = arena.get_node("GarageSign") as Node3D
	_assert_true(garage_sign.position.z > -18.0, "GarageSign placed in front of garage facade (z=%.1f)" % garage_sign.position.z)
	var ground_mesh: MeshInstance3D = arena.get_node("Ground/MeshInstance3D") as MeshInstance3D
	_assert_true(ground_mesh.position.y < -0.04, "Ground visual mesh lowered below road asphalt (y=%.2f)" % ground_mesh.position.y)
	var ground_mat: StandardMaterial3D = ground_mesh.material_override as StandardMaterial3D
	_assert_true(ground_mat != null and ground_mat.albedo_texture != null and ground_mat.normal_enabled, "Poly Haven PBR asphalt applied to Ground")

	var rb_ap: AnimationPlayer = player.get_node("VisualRoot").find_child("RocketboxAnimationPlayer", true, false) as AnimationPlayer
	_assert_true(rb_ap != null, "RocketboxAnimationPlayer created")
	if rb_ap != null:
		var has_all_clips: bool = true
		for clip: String in ["idle", "idle_breathe", "walk", "stroll"]:
			if not rb_ap.has_animation(clip):
				has_all_clips = false
		_assert_true(has_all_clips, "Rocketbox MoCap clips loaded (idle/idle_breathe/walk/stroll)")

	var textured_body_mats: int = 0
	var opacity_scissor_ok: bool = false
	for n: Node in player.get_node("VisualRoot").find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var sm: StandardMaterial3D = mi.get_surface_override_material(s) as StandardMaterial3D
			if sm == null:
				continue
			var mname: String = sm.resource_name.to_lower()
			if ("body" in mname or "head" in mname) and sm.albedo_texture != null:
				textured_body_mats += 1
			if ("opacity" in mname or "hair" in mname) and sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				opacity_scissor_ok = true
	_assert_true(textured_body_mats >= 2, "Rocketbox body/head PBR textures bound (%d)" % textured_body_mats)
	_assert_true(opacity_scissor_ok, "Rocketbox hair/opacity uses ALPHA_SCISSOR")
	_assert_true(String(player.call("get_current_animation")) == "idle", "Rocketbox character starts in idle")

	var start_pos: Vector3 = player.global_position
	Input.action_press("move_forward")
	await _step_physics(25)
	var walk_anim: String = String(player.call("get_current_animation"))
	_assert_true(walk_anim == "walk", "Character switched to walk animation (%s)" % walk_anim)
	Input.action_press("sprint")
	await _step_physics(25)
	var sprint_anim: String = String(player.call("get_current_animation"))
	_assert_true(sprint_anim == "stroll", "Character switched to stroll sprint animation (%s)" % sprint_anim)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	_assert_true(start_pos.distance_to(player.global_position) > 2.5, "Player walked & sprinted (dist=%.2fm)" % start_pos.distance_to(player.global_position))

	# 6. Verify enter vehicle, HUD switch, OVCS rig, acceleration, turn, upright stability, exit, reset.
	player.global_position = vehicle.global_position + Vector3(-2.1, 0.1, 0.0)
	await _step_physics(8)
	var sensor: Area3D = player.get_node("InteractionSensor") as Area3D
	_assert_true(sensor.call("get_current_target") != null, "InteractionSensor detected SalimSedan door")

	var event_bus: Node = root.get_node("EventBus")
	event_bus.emit_signal("interact_requested")
	await _step_physics(4)
	_assert_true(bool(vehicle.call("is_driven")), "Vehicle entered via EventBus")
	_assert_true(not on_foot_hud.visible and driving_hud.visible, "HUD switched to DrivingHUD")

	# Check all 4 OVCS cloned wheels, steering wheel, and taillight emissive materials.
	var bound_wheels: Array = vehicle.get("_model_wheels")
	var valid_wheels: int = 0
	for w: Variant in bound_wheels:
		if w != null:
			valid_wheels += 1
	_assert_true(valid_wheels == 4, "All 4 OVCS sedan wheels bound (%d/4)" % valid_wheels)
	var taillight_mats: Array = vehicle.get("_taillight_mats")
	_assert_true(taillight_mats.size() >= 1, "OVCS taillight emissive materials active (%d)" % taillight_mats.size())
	_assert_true(vehicle.get("_steer_wheel") != null, "OVCS Cockpit_Steer wheel bound")

	var car_start: Vector3 = vehicle.global_position
	Input.action_press("move_forward")
	Input.action_press("move_left")
	await _step_physics(65)
	Input.action_release("move_left")
	await _step_physics(30)
	Input.action_release("move_forward")
	var driven_dist: float = car_start.distance_to(vehicle.global_position)
	_assert_true(driven_dist > 5.0, "OVCS Sedan accelerated & turned (dist=%.2fm)" % driven_dist)
	_assert_true(vehicle.global_transform.basis.y.dot(Vector3.UP) > 0.85, "Vehicle remained upright (up_dot=%.2f)" % vehicle.global_transform.basis.y.dot(Vector3.UP))

	vehicle.call("exit_vehicle")
	await _step_physics(6)
	_assert_true(not bool(vehicle.call("is_driven")) and on_foot_hud.visible and not driving_hud.visible, "Vehicle exited & OnFootHUD restored")
	_assert_true(player.visible and not bool(player.call("is_in_vehicle")), "Player visible outside vehicle")

	event_bus.emit_signal("reset_requested")
	await _step_physics(4)
	_assert_true(vehicle.linear_velocity.length() < 1.2, "Reset halted vehicle cleanly (v=%.2f)" % vehicle.linear_velocity.length())

	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("=== ALL SMOKE TESTS PASSED ===")
		quit(0)
	else:
		print("=== SMOKE TESTS FAILED (%d) ===" % _failures.size())
		for f: String in _failures:
			print("  - ", f)
		quit(1)
