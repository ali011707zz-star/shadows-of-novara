class_name SpecialVehiclePhysics
extends RefCounted

## Handles specialized physics for Motorcycles (leaning), Boats/Jet Skis (water buoyancy & hydroplaning),
## and Helicopters/Jets (3D mobile-friendly flight with lift, hover/afterburner, and bank-roll).

const SEA_LEVEL_Y: float = 0.08
const MAX_FLIGHT_ALTITUDE: float = 185.0

static func is_in_water_zone(pos: Vector3) -> bool:
	return pos.z > 1300.0 or (pos.x > 1650.0 and pos.z > 660.0) or (absf(pos.z - 1024.0) < 88.0 and absf(pos.x) < 1080.0)

static func step_boat(
	body: RigidBody3D,
	delta: float,
	throttle: float,
	steer: float,
	boost: bool,
	is_driven: bool,
	max_speed_kmh: float
) -> Dictionary:
	var pos: Vector3 = body.global_position
	var fwd: Vector3 = -body.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var right: Vector3 = body.global_transform.basis.x
	right.y = 0.0
	right = right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT

	# Buoyancy spring keeps boat riding cleanly on turquoise water (or resting gently on beach sand)
	var target_y: float = SEA_LEVEL_Y + sin(float(Time.get_ticks_msec()) * 0.003 + pos.x * 0.05) * 0.06
	var submerge: float = target_y - pos.y
	if submerge > -0.6:
		var buoy_f: float = (submerge * 14.0 - body.linear_velocity.y * 4.5) * body.mass
		body.apply_central_force(Vector3(0.0, maxf(buoy_f, -body.mass * 4.0), 0.0))

	var fwd_spd: float = body.linear_velocity.dot(fwd)
	var lat_spd: float = body.linear_velocity.dot(right)
	var max_ms: float = (max_speed_kmh * (1.28 if boost else 1.0)) / 3.6

	if is_driven:
		var thrust: float = throttle * body.mass * (24.0 if boost else 17.5)
		if absf(fwd_spd) < max_ms or signf(throttle) != signf(fwd_spd):
			body.apply_central_force(fwd * thrust)
		var turn_rate: float = steer * (2.15 if absf(fwd_spd) > 2.0 else 1.25)
		body.angular_velocity.y = lerpf(body.angular_velocity.y, turn_rate, minf(delta * 5.5, 1.0))
	else:
		body.angular_velocity.y = lerpf(body.angular_velocity.y, 0.0, minf(delta * 4.0, 1.0))

	# Water lateral keel grip + hydrodynamic drag
	body.apply_central_force(-right * lat_spd * body.mass * 3.8)
	body.apply_central_force(-fwd * fwd_spd * body.mass * (0.35 if is_driven else 1.4))

	# Keep boat upright against pitch/roll
	var up_err: Vector3 = body.global_transform.basis.y.cross(Vector3.UP)
	body.apply_torque(up_err * body.mass * 18.0 - Vector3(body.angular_velocity.x, 0.0, body.angular_velocity.z) * body.mass * 5.0)
	return {
		"visual_roll": clampf(-steer * clampf(absf(fwd_spd) / 14.0, 0.0, 1.0) * 0.24, -0.28, 0.28),
		"visual_pitch": clampf(throttle * 0.10, -0.06, 0.14),
		"speed_kmh": absf(fwd_spd) * 3.6,
	}

static func step_aircraft(
	body: RigidBody3D,
	delta: float,
	throttle: float,
	steer: float,
	lift_boost: bool,
	is_driven: bool,
	is_jet: bool,
	max_speed_kmh: float
) -> Dictionary:
	var pos: Vector3 = body.global_position
	var fwd: Vector3 = -body.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var right: Vector3 = body.global_transform.basis.x
	right.y = 0.0
	right = right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT

	if not is_driven:
		# Parked safely on apron / helipad with gentle damping
		body.linear_velocity.x = move_toward(body.linear_velocity.x, 0.0, delta * 8.0)
		body.linear_velocity.z = move_toward(body.linear_velocity.z, 0.0, delta * 8.0)
		body.angular_velocity *= 0.88
		return {"visual_roll": 0.0, "visual_pitch": 0.0, "speed_kmh": 0.0}

	# Counteract gravity smoothly during active flight
	body.apply_central_force(Vector3.UP * body.mass * 9.81)

	var max_ms: float = max_speed_kmh / 3.6
	var target_vy: float = 0.0
	if lift_boost:
		target_vy = 16.0 if not is_jet else 18.0
	elif throttle > 0.15:
		target_vy = (5.5 if not is_jet else 8.5) * throttle
	elif throttle < -0.15:
		target_vy = -12.0 * absf(throttle)
	else:
		# Gentle hover hold when airborne!
		target_vy = 0.0

	if pos.y >= MAX_FLIGHT_ALTITUDE and target_vy > 0.0:
		target_vy = 0.0
	var vy_force: float = (target_vy - body.linear_velocity.y) * body.mass * 4.5
	body.apply_central_force(Vector3.UP * vy_force)

	# Forward airspeed thrust
	var fwd_spd: float = body.linear_velocity.dot(fwd)
	var lat_spd: float = body.linear_velocity.dot(right)
	var desired_fwd: float = 0.0
	if is_jet:
		desired_fwd = maxf(throttle, 0.0) * max_ms * (1.25 if lift_boost else 0.85)
		if pos.y > 6.0 and desired_fwd < 18.0 and throttle >= 0.0:
			desired_fwd = 18.0
	else:
		desired_fwd = throttle * max_ms * (0.95 if not lift_boost else 1.15)
	body.apply_central_force(fwd * (desired_fwd - fwd_spd) * body.mass * 2.2)
	body.apply_central_force(-right * lat_spd * body.mass * 2.6)

	# Smooth yaw turn + automatic self-leveling stability (never flips upside down on mobile!)
	var yaw_rate: float = steer * (1.65 if not is_jet else 1.35)
	body.angular_velocity.y = lerpf(body.angular_velocity.y, yaw_rate, minf(delta * 5.0, 1.0))
	var up_err: Vector3 = body.global_transform.basis.y.cross(Vector3.UP)
	body.apply_torque(up_err * body.mass * 28.0 - Vector3(body.angular_velocity.x, 0.0, body.angular_velocity.z) * body.mass * 8.0)

	var bank_roll: float = clampf(-steer * 0.44, -0.48, 0.48)
	var nose_pitch: float = clampf((-0.18 if throttle > 0.1 and not is_jet else (0.16 if lift_boost else 0.0)), -0.26, 0.24)
	return {
		"visual_roll": bank_roll,
		"visual_pitch": nose_pitch,
		"speed_kmh": body.linear_velocity.length() * 3.6,
	}


## Dedicated 2-Wheel Motorcycle Physics (v0.16.0):
## - Front & rear centerline raycast suspension (handles curbs & small jumps smoothly)
## - Automatic gyroscopic self-balancing upright stabilization (never falls over at standstill or flips unnaturally)
## - Speed- & steer-proportional lean into corners (up to +-30 deg on sportbikes, +-20 deg on scooters/choppers)
## - Distinct low-speed agile tight steering vs high-speed stable lean steering
## - Works seamlessly for BOTH player-ridden bikes AND AI Police Patrol Motorcycles!
static func step_motorcycle(
	body: RigidBody3D,
	rays: Array[RayCast3D],
	config: VehicleConfig,
	archetype: String,
	delta: float,
	throttle: float,
	steer: float,
	handbrake: bool,
	engine_active: bool
) -> Dictionary:
	var fwd: Vector3 = -body.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var right: Vector3 = body.global_transform.basis.x
	right.y = 0.0
	right = right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT
	var up: Vector3 = body.global_transform.basis.y

	# 1. Two-wheel suspension using front/rear raycast pairs averaged onto centerline
	var grounded: int = 0
	var rest_len: float = config.suspension_rest_dist + config.wheel_radius
	var total_susp_y: float = 0.0
	var front_grounded: bool = false
	var rear_grounded: bool = false
	for i: int in range(mini(rays.size(), 4)):
		var ray: RayCast3D = rays[i]
		ray.force_raycast_update()
		if ray.is_colliding():
			var dist: float = ray.global_position.distance_to(ray.get_collision_point())
			var comp: float = clampf(rest_len - dist, 0.0, config.suspension_rest_dist)
			var k_spring: float = config.spring_strength * 0.55
			var c_damp: float = config.spring_damper * 0.55
			var f_y: float = maxf(comp * k_spring - body.linear_velocity.y * c_damp * 0.25, 0.0)
			total_susp_y += f_y
			if i < 2:
				front_grounded = true
			else:
				rear_grounded = true
	if front_grounded:
		grounded += 1
	if rear_grounded:
		grounded += 1
	if grounded > 0:
		# Normalize for 2 contact wheels (4 raycasts averaged by 0.5)
		body.apply_central_force(Vector3.UP * clampf(total_susp_y * 0.5, 0.0, body.mass * 28.0))

	var fwd_spd: float = body.linear_velocity.dot(fwd)
	var lat_spd: float = body.linear_velocity.dot(right)
	var abs_spd: float = absf(fwd_spd)
	var max_ms: float = config.max_speed_kmh / 3.6

	# Bike sub-type tuning (lean angle, responsiveness, wheelie tendency)
	var max_lean_deg: float = 28.0
	var accel_mult: float = 1.0
	var steer_agility: float = 2.45
	var wheelie_pitch: float = 0.09
	match archetype:
		"moto_sport":
			max_lean_deg = 31.0; accel_mult = 1.18; steer_agility = 2.65; wheelie_pitch = 0.13
		"moto_police":
			max_lean_deg = 27.0; accel_mult = 1.08; steer_agility = 2.55; wheelie_pitch = 0.09
		"moto_dirt":
			max_lean_deg = 26.0; accel_mult = 1.04; steer_agility = 2.85; wheelie_pitch = 0.12
		"moto_chopper":
			max_lean_deg = 21.0; accel_mult = 0.94; steer_agility = 2.05; wheelie_pitch = 0.07
		"moto_scooter":
			max_lean_deg = 19.0; accel_mult = 0.80; steer_agility = 2.70; wheelie_pitch = 0.04

	# 2. Longitudinal acceleration, braking & reverse walk-back
	if grounded > 0:
		if engine_active and not handbrake:
			if throttle > 0.04:
				if fwd_spd < -0.6:
					body.apply_central_force(fwd * config.brake_force * 0.85)
				elif fwd_spd < max_ms:
					var speed_taper: float = clampf(1.0 - (fwd_spd / maxf(max_ms, 1.0)) * 0.45, 0.35, 1.0)
					body.apply_central_force(fwd * throttle * config.engine_force * accel_mult * speed_taper)
			elif throttle < -0.04:
				if fwd_spd > 0.8:
					body.apply_central_force(-fwd * absf(throttle) * config.brake_force * 0.92)
				elif fwd_spd > -5.5:
					body.apply_central_force(-fwd * absf(throttle) * config.reverse_force * 0.72)
			else:
				# Gentle engine braking when coasting
				body.apply_central_force(-fwd * fwd_spd * body.mass * 0.55)
		else:
			# Handbrake / parked kickstand stop
			body.apply_central_force(-fwd * fwd_spd * body.mass * (5.2 if handbrake else 3.2))

		# 3. High lateral tire grip (with controlled rear slip if handbrake tapped)
		var grip_k: float = config.rear_handbrake_grip if handbrake else config.rear_grip
		var lat_f: float = clampf(-lat_spd * body.mass * grip_k * 0.95, -config.max_lateral_force, config.max_lateral_force)
		body.apply_central_force(right * lat_f)

		# 4. Low-speed agile handlebar turning vs high-speed lean turning
		var low_speed_blend: float = clampf(abs_spd / 7.5, 0.0, 1.0)
		var high_speed_damp: float = clampf(1.0 - (abs_spd / maxf(max_ms, 10.0)) * 0.52, 0.38, 1.0)
		var dir_sign: float = -1.0 if fwd_spd < -0.4 else 1.0
		var target_yaw_rate: float = steer * steer_agility * low_speed_blend * high_speed_damp * dir_sign
		body.angular_velocity.y = lerpf(body.angular_velocity.y, target_yaw_rate, minf(delta * 8.5, 1.0))
	else:
		# Airborne jump stability: keep nose level and prevent wild tumbles
		body.angular_velocity.y = lerpf(body.angular_velocity.y, 0.0, minf(delta * 3.0, 1.0))

	# 5. Aerodynamic drag
	var spd_sq: float = body.linear_velocity.length_squared()
	if spd_sq > 0.2:
		body.apply_central_force(-body.linear_velocity * sqrt(spd_sq) * config.aero_drag)

	# 6. Gyroscopic self-balancing upright physics torque (physics hull stays upright while bike visual + rider lean!)
	var up_err: Vector3 = up.cross(Vector3.UP)
	body.apply_torque(up_err * body.mass * 34.0 - Vector3(body.angular_velocity.x, 0.0, body.angular_velocity.z) * body.mass * 10.5)

	# 7. Real cornering lean angle (positive steer = left turn -> lean LEFT = +Z roll in Godot -Z forward space!)
	var speed_lean_factor: float = clampf(abs_spd / 16.0, 0.0, 1.0)
	var target_lean_rad: float = steer * deg_to_rad(max_lean_deg) * (0.18 + 0.82 * speed_lean_factor)
	if abs_spd < 0.8:
		target_lean_rad = 0.0
	var target_pitch_rad: float = 0.0
	if engine_active and grounded > 0:
		if throttle > 0.2 and abs_spd < max_ms * 0.75:
			target_pitch_rad = throttle * wheelie_pitch
		elif (throttle < -0.2 and fwd_spd > 2.0) or (handbrake and fwd_spd > 2.0):
			target_pitch_rad = -0.10

	return {
		"visual_roll": target_lean_rad,
		"visual_pitch": target_pitch_rad,
		"speed_kmh": abs_spd * 3.6,
		"grounded": grounded,
		"front_steer_rad": steer * deg_to_rad(28.0) * clampf(1.0 - abs_spd / 45.0, 0.35, 1.0),
	}
