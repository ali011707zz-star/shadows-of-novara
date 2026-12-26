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
	print("=== Shadows of Novara Smoke Test (v0.7.0 Real Doors + Natural Stride) ===")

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

	# 3. HUD & Hidden Dynamic Joystick
	var on_foot_hud: Control = hud.get_node("SafeMargin/OnFootHUD") as Control
	var driving_hud: Control = hud.get_node("SafeMargin/DrivingHUD") as Control
	var vj: Control = on_foot_hud.get_node("VirtualJoystick") as Control
	_assert_true(int(vj.get("visibility_mode")) == 1 and int(vj.get("joystick_mode")) == 2, "VirtualJoystick hidden until touched & Following")
	_assert_true(float(player.get_node("CameraPivot").get("look_zone_start_ratio")) >= 0.48, "Camera drag isolated to right half")

	# 4. Stride-Locked Walk/Sprint + Ground Contact + Footstep Method Events
	_assert_true(float(player.get("walk_speed")) <= 1.65, "Natural slower walk speed locked (%.2f m/s)" % float(player.get("walk_speed")))
	_assert_true(player.global_position.y > -0.15 and player.global_position.y < 0.8, "Player settled cleanly (y=%.3f)" % player.global_position.y)
	_assert_true(vehicle.global_position.y > -0.05 and vehicle.global_position.y < 0.25, "Hatchback stance flush (y=%.3f)" % vehicle.global_position.y)
	_assert_true(vehicle.center_of_mass.y < 0.0, "Low natural center of mass (y=%.2f)" % vehicle.center_of_mass.y)

	var rb_ap: AnimationPlayer = player.get_node("VisualRoot").find_child("RocketboxAnimationPlayer", true, false) as AnimationPlayer
	_assert_true(rb_ap != null, "RocketboxAnimationPlayer ready")
	if rb_ap != null:
		for clip_chk: String in ["ual_walk", "sprint", "jog", "jump_start", "car_enter"]:
			var anim: Animation = rb_ap.get_animation(clip_chk)
			_assert_true(anim != null and (_bone_rot_range(anim, "Bip01 L Thigh") > 0.35 or _bone_rot_range(anim, "Bip01 L UpperArm") > 0.35), "Clip '%s' has real motion (zero T-pose)" % clip_chk)
		var walk_a: Animation = rb_ap.get_animation("ual_walk")
		var has_method_track: bool = false
		for ti: int in range(walk_a.get_track_count()):
			if walk_a.track_get_type(ti) == Animation.TYPE_METHOD:
				has_method_track = true
		_assert_true(has_method_track, "ual_walk has exact foot-plant TYPE_METHOD footstep track")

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

	# 5. Real Hinged Door Open -> Enter -> Close -> Calm Driving -> Exit -> Door Open/Close
	_assert_true(vehicle.get("_door_fl") != null and vehicle.get("_door_fr") != null, "Real hinged Door_FL and Door_FR nodes bound")
	_assert_true((vehicle.get("_model_wheels") as Array).size() == 4, "All 4 hatchback wheels bound")
	player.global_position = vehicle.global_position + Vector3(-2.1, 0.05, 0.08)
	await _step_physics(8)
	var sensor: Area3D = player.get_node("InteractionSensor") as Area3D
	_assert_true(sensor.call("get_current_target") != null, "InteractionSensor detected car door")

	var event_bus: Node = root.get_node("EventBus")
	event_bus.emit_signal("interact_requested")
	await _step_physics(46)
	var door_open_mid: float = float(vehicle.call("get_door_open_amount", true))
	_assert_true(door_open_mid > 0.55, "Real Door_FL physically swung open (open=%.2f)" % door_open_mid)
	await _step_physics(70)
	_assert_true(bool(vehicle.call("is_driven")), "Vehicle entered after door open & close")
	_assert_true(float(vehicle.call("get_door_open_amount", true)) < 0.15, "Door_FL cleanly closed after entering")
	_assert_true(not on_foot_hud.visible and driving_hud.visible, "HUD switched to DrivingHUD")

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
	await _step_physics(10)
	_assert_true(float(vehicle.call("get_door_open_amount", true)) > 0.45, "Door_FL swung open on exit")
	await _step_physics(42)
	_assert_true(not bool(vehicle.call("is_driven")) and on_foot_hud.visible and player.visible, "Smooth exit restored player & OnFootHUD")
	_assert_true(float(vehicle.call("get_door_open_amount", true)) < 0.15, "Door_FL closed cleanly after exit")

	event_bus.emit_signal("reset_requested")
	await _step_physics(4)
	_assert_true(vehicle.linear_velocity.length() < 1.2, "Reset halted vehicle cleanly")
	_finish()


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
		print("=== ALL v0.7.0 SMOKE TESTS PASSED ===")
		quit(0)
	else:
		print("=== SMOKE TESTS FAILED (%d) ===" % _failures.size())
		for f: String in _failures:
			print("  - ", f)
		quit(1)
