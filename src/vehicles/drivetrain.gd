class_name VehicleDrivetrain
extends RefCounted
## Realistic 5-speed automatic transmission & progressive torque curve
## calibrated for a 1.6L compact hatchback (smooth 0-50 km/h in ~5.2s, top ~134 km/h).

const GEAR_MIN_KMH: Array[float] = [0.0, 22.0, 44.0, 70.0, 98.0]
const GEAR_MAX_KMH: Array[float] = [30.0, 56.0, 84.0, 112.0, 138.0]
const GEAR_TORQUE_MUL: Array[float] = [1.18, 0.90, 0.70, 0.56, 0.45]
const SHIFT_CUT_TIME: float = 0.18

var gear: int = 1
var rpm_norm: float = 0.12
var shift_timer: float = 0.0


func reset() -> void:
	gear = 1
	rpm_norm = 0.12
	shift_timer = 0.0


func update(delta: float, forward_speed_ms: float, throttle: float, is_driven: bool) -> float:
	shift_timer = maxf(shift_timer - delta, 0.0)
	if not is_driven:
		gear = 0
		rpm_norm = lerpf(rpm_norm, 0.0, minf(6.0 * delta, 1.0))
		return 0.0

	var speed_kmh: float = absf(forward_speed_ms) * 3.6
	if forward_speed_ms < -0.6 or (absf(forward_speed_ms) <= 0.6 and throttle < -0.1):
		gear = -1
		var rev_rpm: float = clampf(speed_kmh / 28.0, 0.14, 0.92)
		rpm_norm = lerpf(rpm_norm, rev_rpm, minf(9.0 * delta, 1.0))
		return 1.0

	if gear <= 0:
		gear = 1

	var g_idx: int = clampi(gear - 1, 0, GEAR_MAX_KMH.size() - 1)
	if shift_timer <= 0.0:
		if speed_kmh > GEAR_MAX_KMH[g_idx] * 0.90 and gear < 5:
			gear += 1
			shift_timer = SHIFT_CUT_TIME
		elif speed_kmh < GEAR_MIN_KMH[g_idx] * 0.78 and gear > 1:
			gear -= 1
			shift_timer = SHIFT_CUT_TIME * 0.65

	g_idx = clampi(gear - 1, 0, GEAR_MAX_KMH.size() - 1)
	var low_k: float = GEAR_MIN_KMH[g_idx] * 0.58
	var high_k: float = GEAR_MAX_KMH[g_idx]
	var raw_rpm: float = clampf((speed_kmh - low_k) / maxf(high_k - low_k, 1.0), 0.0, 1.0)
	var load_idle: float = 0.12 + (0.10 if absf(throttle) > 0.1 else 0.0)
	var target_rpm: float = clampf(lerpf(load_idle, 0.95, raw_rpm), 0.12, 1.0)
	if shift_timer > 0.0:
		target_rpm = maxf(target_rpm * 0.68, 0.18)
	rpm_norm = lerpf(rpm_norm, target_rpm, minf(9.5 * delta, 1.0))

	if shift_timer > 0.0:
		return 0.18
	var torque_curve: float = 0.74 + 0.34 * sin(clampf(rpm_norm, 0.0, 1.0) * PI * 0.85)
	return GEAR_TORQUE_MUL[g_idx] * torque_curve
