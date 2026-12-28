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
