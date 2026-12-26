extends SceneTree
## Headless smoke test verifying project settings, Arabic font glyphs, scene instantiation,
## player physics, vehicle RayCast3D suspension stability, enter/exit transitions, and driving.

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
	print("=== Shadows of Novara Smoke Test ===")

	# 1. Verify critical mobile/physics settings.
	_assert_true(
		String(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile")) == "mobile",
		"Mobile renderer is set to 'mobile' (Vulkan)"
	)
	_assert_true(
		bool(ProjectSettings.get_setting("rendering/rendering_device/fallback_to_opengl3")) == true,
		"OpenGL ES 3 fallback is enabled"
	)
	_assert_true(
		String(ProjectSettings.get_setting("physics/3d/physics_engine")) == "Jolt Physics",
		"Physics engine is Jolt Physics"
	)
	_assert_true(
		bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_etc2_astc")) == true,
		"ETC2/ASTC VRAM compression is enabled"
	)
	_assert_true(
		int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")) == 60,
		"Physics ticks locked at 60Hz"
	)

	# 2. Verify Arabic font shaping glyphs are bundled.
	var custom_font_path: String = String(ProjectSettings.get_setting("gui/theme/custom_font"))
	var font: Font = load(custom_font_path) as Font
	_assert_true(font != null, "Custom Arabic font loaded: " + custom_font_path)
	if font != null:
		_assert_true(font.has_char(0x0633) and font.has_char(0x0645) and font.has_char(0x062F), "Custom font contains Arabic glyphs")

	# 3. Verify main TestArena scene loads and initializes cleanly.
	var packed: PackedScene = load("res://src/world/test_arena.tscn") as PackedScene
	_assert_true(packed != null, "test_arena.tscn loaded")
	if packed == null:
		_finish()
		return

	var arena: Node3D = packed.instantiate() as Node3D
	root.add_child(arena)
	await _step_physics(40) # Let player land and vehicle suspension settle.

	var player: CharacterBody3D = arena.get_node_or_null("Player") as CharacterBody3D
	var vehicle: RigidBody3D = arena.get_node_or_null("SalimSedan") as RigidBody3D
	var hud: CanvasLayer = arena.get_node_or_null("HUDRoot") as CanvasLayer
	var bollards: MultiMeshInstance3D = arena.get_node_or_null("CourtyardBollards") as MultiMeshInstance3D

	_assert_true(player != null, "Player node present")
	_assert_true(vehicle != null, "SalimSedan vehicle node present")
	_assert_true(hud != null, "HUDRoot node present")
	_assert_true(bollards != null and bollards.multimesh != null and bollards.multimesh.instance_count > 0, "CourtyardBollards MultiMesh populated")

	if player == null or vehicle == null or hud == null:
		_finish()
		return

	var on_foot_hud: Control = hud.get_node("SafeMargin/OnFootHUD") as Control
	var driving_hud: Control = hud.get_node("SafeMargin/DrivingHUD") as Control
	var joystick: Node = on_foot_hud.get_node_or_null("VirtualJoystick")
	_assert_true(joystick != null and joystick.is_class("VirtualJoystick"), "Built-in Godot 4.7 VirtualJoystick node active")

	# 4. Verify ground stability (neither player nor car fell through floor).
	_assert_true(player.global_position.y > -0.2 and player.global_position.y < 1.5, "Player settled on ground (y=%.3f)" % player.global_position.y)
	_assert_true(vehicle.global_position.y > -0.2 and vehicle.global_position.y < 1.0, "Vehicle suspension settled cleanly (y=%.3f)" % vehicle.global_position.y)

	# 5. Walk forward via Input Map and confirm player moved cleanly.
	var start_pos: Vector3 = player.global_position
	Input.action_press("move_forward")
	await _step_physics(30)
	Input.action_release("move_forward")
	var walked_dist: float = start_pos.distance_to(player.global_position)
	_assert_true(walked_dist > 1.2, "Player moved forward under input (dist=%.2fm)" % walked_dist)

	# 6. Move next to car, verify InteractionSensor detects it, enter vehicle.
	player.global_position = vehicle.global_position + Vector3(-2.0, 0.1, 0.0)
	await _step_physics(8)
	var sensor: Area3D = player.get_node("InteractionSensor") as Area3D
	var target: Object = sensor.call("get_current_target")
	_assert_true(target != null, "InteractionSensor detected SalimSedan door trigger")

	var event_bus: Node = root.get_node("EventBus")
	event_bus.emit_signal("interact_requested")
	await _step_physics(4)
	_assert_true(bool(vehicle.call("is_driven")), "Vehicle entered via EventBus interact_requested")
	_assert_true(not on_foot_hud.visible and driving_hud.visible, "HUD switched from OnFootHUD to DrivingHUD")

	# 7. Drive vehicle forward with steering and verify motion + upright stability.
	var car_start: Vector3 = vehicle.global_position
	Input.action_press("move_forward")
	Input.action_press("move_left")
	await _step_physics(60)
	Input.action_release("move_left")
	await _step_physics(30)
	Input.action_release("move_forward")
	var driven_dist: float = car_start.distance_to(vehicle.global_position)
	_assert_true(driven_dist > 3.5, "Vehicle accelerated and turned cleanly (dist=%.2fm)" % driven_dist)
	_assert_true(vehicle.global_transform.basis.y.dot(Vector3.UP) > 0.85, "Vehicle remained upright (up_dot=%.2f)" % vehicle.global_transform.basis.y.dot(Vector3.UP))

	# 8. Exit vehicle and verify HUD + player state restored.
	vehicle.call("exit_vehicle")
	await _step_physics(6)
	_assert_true(not bool(vehicle.call("is_driven")), "Vehicle exited cleanly")
	_assert_true(on_foot_hud.visible and not driving_hud.visible, "HUD switched back to OnFootHUD")
	_assert_true(player.visible and not bool(player.call("is_in_vehicle")), "Player restored and visible outside vehicle")

	# 9. Verify Reset button signal returns car and player to spawn.
	event_bus.emit_signal("reset_requested")
	await _step_physics(6)
	_assert_true(vehicle.linear_velocity.length() < 1.0, "Vehicle reset halted velocity (v=%.2f)" % vehicle.linear_velocity.length())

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
