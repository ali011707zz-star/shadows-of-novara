class_name RpmGauge
extends Control
## Sleek dark frosted-glass circular RPM tachometer + digital speedometer & gear badge.

const START_ANGLE: float = deg_to_rad(145.0)
const SWEEP_ANGLE: float = deg_to_rad(250.0)

var _speed_kmh: float = 0.0
var _rpm_norm: float = 0.12
var _gear: int = 1
var _is_reversing: bool = false
var _is_handbraking: bool = false
var _display_rpm: float = 0.12


func set_telemetry(speed_kmh: float, is_reversing: bool, is_handbraking: bool) -> void:
	_speed_kmh = maxf(speed_kmh, 0.0)
	_is_reversing = is_reversing
	_is_handbraking = is_handbraking
	queue_redraw()


func set_drivetrain(rpm_norm: float, gear: int) -> void:
	_rpm_norm = clampf(rpm_norm, 0.0, 1.0)
	_gear = gear
	queue_redraw()


func get_speed_text() -> String:
	return "%d" % roundi(_speed_kmh)


func get_gear_text() -> String:
	if _is_reversing or _gear < 0:
		return "R"
	if _gear == 0:
		return "N"
	return "D%d" % _gear


func _process(delta: float) -> void:
	if not visible:
		return
	var next_rpm: float = lerpf(_display_rpm, _rpm_norm, minf(14.0 * delta, 1.0))
	if absf(next_rpm - _display_rpm) > 0.002:
		_display_rpm = next_rpm
		queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.46
	if radius < 16.0:
		return

	# Dark frosted circular dial backing + crisp metallic rim.
	draw_circle(c, radius, Color(0.05, 0.07, 0.11, 0.68))
	var rim_col: Color = Color(0.96, 0.34, 0.28, 0.85) if _is_handbraking else Color(0.90, 0.94, 1.0, 0.22)
	draw_arc(c, radius, 0.0, TAU, 48, rim_col, 1.8, true)

	# Background RPM track arc.
	var track_r: float = radius * 0.84
	draw_arc(c, track_r, START_ANGLE, START_ANGLE + SWEEP_ANGLE, 40, Color(1.0, 1.0, 1.0, 0.12), 5.5, true)

	# Redline zone highlight (top 18% of tachometer).
	var red_start: float = START_ANGLE + SWEEP_ANGLE * 0.82
	draw_arc(c, track_r, red_start, START_ANGLE + SWEEP_ANGLE, 14, Color(0.95, 0.24, 0.20, 0.38), 5.5, true)

	# Active sweeping RPM arc with smooth color ramp (white -> amber -> crimson).
	var active_end: float = START_ANGLE + SWEEP_ANGLE * clampf(_display_rpm, 0.03, 1.0)
	var arc_col: Color = Color(0.94, 0.97, 1.0, 0.94)
	if _display_rpm > 0.82:
		arc_col = Color(0.98, 0.28, 0.22, 1.0)
	elif _display_rpm > 0.60:
		arc_col = Color(0.96, 0.74, 0.30, 0.98)
	draw_arc(c, track_r, START_ANGLE, active_end, 36, arc_col, 5.8, true)

	# Crisp radial tachometer ticks.
	var tick_count: int = 16
	for i: int in range(tick_count + 1):
		var frac: float = float(i) / float(tick_count)
		var ang: float = START_ANGLE + SWEEP_ANGLE * frac
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var inner_r: float = radius * (0.68 if (i % 4 == 0) else 0.73)
		var outer_r: float = radius * 0.78
		var tcol: Color = Color(0.96, 0.30, 0.24, 0.85) if frac >= 0.82 else Color(0.92, 0.95, 1.0, 0.42)
		draw_line(c + dir * inner_r, c + dir * outer_r, tcol, 1.6 if (i % 4 == 0) else 1.1, true)

	var font: Font = get_theme_default_font()
	if font == null:
		return

	# Bold digital speed readout in center.
	var spd_str: String = get_speed_text()
	var spd_size: int = 28
	var spd_w: float = font.get_string_size(spd_str, HORIZONTAL_ALIGNMENT_CENTER, -1, spd_size).x
	draw_string(font, c + Vector2(-spd_w * 0.5, 6.0), spd_str, HORIZONTAL_ALIGNMENT_LEFT, -1, spd_size, Color(0.98, 0.99, 1.0, 1.0))

	# Compact unit label under speed.
	var unit_str: String = "كم/س"
	var unit_size: int = 11
	var unit_w: float = font.get_string_size(unit_str, HORIZONTAL_ALIGNMENT_CENTER, -1, unit_size).x
	draw_string(font, c + Vector2(-unit_w * 0.5, 22.0), unit_str, HORIZONTAL_ALIGNMENT_LEFT, -1, unit_size, Color(0.84, 0.89, 0.96, 0.70))

	# Illuminated Gear Pill at bottom of gauge.
	var gear_str: String = get_gear_text()
	var pill_rect: Rect2 = Rect2(c + Vector2(-20.0, radius * 0.54), Vector2(40.0, 20.0))
	var pill_col: Color = Color(0.85, 0.22, 0.20, 0.85) if gear_str == "R" else Color(0.95, 0.74, 0.32, 0.88)
	draw_rect(pill_rect, pill_col, true)
	var gw: float = font.get_string_size(gear_str, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x
	draw_string(font, Vector2(c.x - gw * 0.5, pill_rect.position.y + 15.0), gear_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.06, 0.08, 0.12, 1.0))
