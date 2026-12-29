class_name HudIconButton
extends Button
## Reusable AAA dark frosted-glass touch button with crisp anti-aliased vector icons
## and spring press-scale feedback for Android multi-touch HUDs.

enum IconKind {
	NONE = 0,
	JUMP = 1,
	SPRINT = 2,
	ENTER_CAR = 3,
	EXIT_CAR = 4,
	STEER_LEFT = 5,
	STEER_RIGHT = 6,
	PEDAL_GAS = 7,
	PEDAL_BRAKE = 8,
	HANDBRAKE = 9,
	RESET = 10,
}

@export var icon_kind: IconKind = IconKind.NONE:
	set(value):
		icon_kind = value
		queue_redraw()

@export var circular: bool = true:
	set(value):
		circular = value
		_apply_styles()
		queue_redraw()

@export var corner_radius: int = 20:
	set(value):
		corner_radius = value
		_apply_styles()

@export var accent_color: Color = Color(0.95, 0.75, 0.36, 1.0)
@export var danger_tint: bool = false

var _is_down: bool = false
var _press_scale: float = 1.0


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	flat = false
	clip_contents = false
	_apply_styles()
	button_down.connect(_on_down)
	button_up.connect(_on_up)
	toggled.connect(func(_on: bool) -> void: queue_redraw())
	resized.connect(_sync_pivot)
	_sync_pivot()


func _sync_pivot() -> void:
	pivot_offset = size * 0.5
	if circular:
		_apply_styles()


func _on_down() -> void:
	_is_down = true
	queue_redraw()


func _on_up() -> void:
	_is_down = false
	queue_redraw()


func _process(delta: float) -> void:
	var target_s: float = 0.92 if _is_down else 1.0
	if absf(_press_scale - target_s) > 0.002:
		_press_scale = lerpf(_press_scale, target_s, minf(22.0 * delta, 1.0))
		scale = Vector2(_press_scale, _press_scale)


func _apply_styles() -> void:
	var r: int = int(minf(size.x, size.y) * 0.5) if (circular and minf(size.x, size.y) > 4.0) else (64 if circular else corner_radius)
	var base_bg: Color = Color(0.24, 0.09, 0.10, 0.68) if danger_tint else Color(0.05, 0.08, 0.12, 0.60)
	var base_border: Color = Color(0.96, 0.44, 0.40, 0.58) if danger_tint else Color(0.92, 0.95, 1.0, 0.24)
	var pressed_bg: Color = Color(0.76, 0.18, 0.18, 0.72) if danger_tint else Color(accent_color.r * 0.52, accent_color.g * 0.42, accent_color.b * 0.18, 0.72)
	var pressed_border: Color = Color(1.0, 0.58, 0.52, 0.96) if danger_tint else Color(accent_color.r, accent_color.g, accent_color.b, 0.95)

	var st_normal: StyleBoxFlat = _make_box(base_bg, base_border, 2, r)
	var st_pressed: StyleBoxFlat = _make_box(pressed_bg, pressed_border, 2, r)
	add_theme_stylebox_override("normal", st_normal)
	add_theme_stylebox_override("hover", st_normal)
	add_theme_stylebox_override("pressed", st_pressed)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.96))
	add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 1.0))


func _make_box(bg: Color, border: Color, bw: int, rad: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = rad
	sb.corner_radius_top_right = rad
	sb.corner_radius_bottom_right = rad
	sb.corner_radius_bottom_left = rad
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 2.0)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.5
	if icon_kind == IconKind.ENTER_CAR:
		sb.content_margin_left = 18.0
		sb.content_margin_right = 56.0
		sb.content_margin_top = 8.0
		sb.content_margin_bottom = 8.0
	return sb


func _draw() -> void:
	if icon_kind == IconKind.NONE:
		return
	var active: bool = _is_down or (toggle_mode and button_pressed)
	var c: Vector2 = size * 0.5
	var u: float = minf(size.x, size.y) * 0.30
	var fg: Color = Color(1.0, 0.96, 0.86, 1.0) if active else Color(0.94, 0.96, 0.99, 0.92)
	var sub: Color = Color(accent_color.r, accent_color.g, accent_color.b, 0.95) if active else Color(0.92, 0.95, 1.0, 0.45)

	# Subtle top specular inner sheen for frosted glass depth.
	if circular:
		draw_arc(c, minf(size.x, size.y) * 0.46, deg_to_rad(-148.0), deg_to_rad(-32.0), 20, Color(1.0, 1.0, 1.0, 0.14), 1.5, true)
		if toggle_mode and button_pressed:
			draw_arc(c, minf(size.x, size.y) * 0.44, 0.0, TAU, 36, accent_color, 2.6, true)

	match icon_kind:
		IconKind.JUMP:
			_draw_jump(c, u, fg, sub)
		IconKind.SPRINT:
			_draw_sprint(c, u, fg, sub)
		IconKind.ENTER_CAR:
			_draw_enter_car(Vector2(size.x - 32.0, c.y), minf(size.y * 0.28, 15.0), fg, sub)
		IconKind.EXIT_CAR:
			_draw_exit_car(c, u, fg)
		IconKind.STEER_LEFT:
			_draw_steer_arrow(c, u, -1.0, fg, sub)
		IconKind.STEER_RIGHT:
			_draw_steer_arrow(c, u, 1.0, fg, sub)
		IconKind.PEDAL_GAS:
			_draw_pedal_gas(c, size, fg, sub, active)
		IconKind.PEDAL_BRAKE:
			_draw_pedal_brake(c, size, fg, active)
		IconKind.HANDBRAKE:
			_draw_handbrake(c, u, fg, active)
		IconKind.RESET:
			_draw_reset(c, u, fg)


func _draw_jump(c: Vector2, u: float, fg: Color, sub: Color) -> void:
	# Clean athletic upward jump arrow + subtle ground arc.
	draw_line(c + Vector2(0.0, u * 0.72), c + Vector2(0.0, -u * 0.72), fg, 3.0, true)
	draw_polyline(PackedVector2Array([
		c + Vector2(-u * 0.62, -u * 0.12),
		c + Vector2(0.0, -u * 0.76),
		c + Vector2(u * 0.62, -u * 0.12),
	]), fg, 3.2, true)
	draw_arc(c + Vector2(0.0, u * 1.15), u * 0.85, deg_to_rad(-140.0), deg_to_rad(-40.0), 16, sub, 2.2, true)


func _draw_sprint(c: Vector2, u: float, fg: Color, sub: Color) -> void:
	# Stylized forward-leaning sprinter silhouette + motion lines.
	draw_circle(c + Vector2(u * 0.26, -u * 0.66), u * 0.22, fg)
	draw_line(c + Vector2(u * 0.16, -u * 0.36), c + Vector2(-u * 0.14, u * 0.16), fg, 3.0, true)
	# Arms
	draw_polyline(PackedVector2Array([
		c + Vector2(-u * 0.42, -u * 0.12),
		c + Vector2(u * 0.08, -u * 0.28),
		c + Vector2(u * 0.56, -u * 0.14),
	]), fg, 2.6, true)
	# Legs
	draw_polyline(PackedVector2Array([
		c + Vector2(-u * 0.58, u * 0.68),
		c + Vector2(-u * 0.14, u * 0.16),
		c + Vector2(u * 0.34, u * 0.36),
		c + Vector2(u * 0.22, u * 0.82),
	]), fg, 2.8, true)
	# Speed streaks
	draw_line(c + Vector2(-u * 0.92, -u * 0.32), c + Vector2(-u * 0.56, -u * 0.32), sub, 2.0, true)
	draw_line(c + Vector2(-u * 0.98, u * 0.04), c + Vector2(-u * 0.64, u * 0.04), sub, 2.0, true)


func _draw_enter_car(c: Vector2, u: float, fg: Color, sub: Color) -> void:
	# Compact sedan silhouette + inward door entry arrow.
	draw_polyline(PackedVector2Array([
		c + Vector2(-u * 1.05, u * 0.35),
		c + Vector2(-u * 0.90, -u * 0.15),
		c + Vector2(-u * 0.48, -u * 0.68),
		c + Vector2(u * 0.48, -u * 0.68),
		c + Vector2(u * 0.90, -u * 0.15),
		c + Vector2(u * 1.05, u * 0.35),
		c + Vector2(-u * 1.05, u * 0.35),
	]), fg, 2.2, true)
	draw_circle(c + Vector2(-u * 0.58, u * 0.48), u * 0.22, sub)
	draw_circle(c + Vector2(u * 0.58, u * 0.48), u * 0.22, sub)


func _draw_exit_car(c: Vector2, u: float, fg: Color) -> void:
	# Door frame + outward arrow.
	draw_polyline(PackedVector2Array([
		c + Vector2(u * 0.12, -u * 0.72),
		c + Vector2(-u * 0.66, -u * 0.72),
		c + Vector2(-u * 0.66, u * 0.72),
		c + Vector2(u * 0.12, u * 0.72),
	]), fg, 2.6, true)
	draw_line(c + Vector2(-u * 0.20, 0.0), c + Vector2(u * 0.76, 0.0), fg, 2.8, true)
	draw_polyline(PackedVector2Array([
		c + Vector2(u * 0.38, -u * 0.38),
		c + Vector2(u * 0.78, 0.0),
		c + Vector2(u * 0.38, u * 0.38),
	]), fg, 2.8, true)


func _draw_steer_arrow(c: Vector2, u: float, dir: float, fg: Color, sub: Color) -> void:
	# Crisp dual-chevron automotive steering icon.
	var tip: float = dir * u * 0.55
	var back: float = -dir * u * 0.25
	draw_polyline(PackedVector2Array([
		c + Vector2(back, -u * 0.68),
		c + Vector2(tip, 0.0),
		c + Vector2(back, u * 0.68),
	]), fg, 3.8, true)
	var off: float = -dir * u * 0.42
	draw_polyline(PackedVector2Array([
		c + Vector2(back + off, -u * 0.46),
		c + Vector2(tip + off, 0.0),
		c + Vector2(back + off, u * 0.46),
	]), sub, 2.4, true)


func _draw_pedal_gas(c: Vector2, sz: Vector2, fg: Color, sub: Color, active: bool) -> void:
	# Authentic tall ribbed automotive accelerator pedal silhouette.
	var pw: float = sz.x * 0.44
	var ph: float = sz.y * 0.62
	var top_w: float = pw * 0.76
	var pts: PackedVector2Array = PackedVector2Array([
		c + Vector2(-top_w * 0.5, -ph * 0.5),
		c + Vector2(top_w * 0.5, -ph * 0.5),
		c + Vector2(pw * 0.5, ph * 0.5),
		c + Vector2(-pw * 0.5, ph * 0.5),
		c + Vector2(-top_w * 0.5, -ph * 0.5),
	])
	var fill: Color = Color(accent_color.r, accent_color.g, accent_color.b, 0.28) if active else Color(0.9, 0.94, 1.0, 0.08)
	draw_colored_polygon(pts.slice(0, 4), fill)
	draw_polyline(pts, fg, 2.4, true)
	for i: int in range(-2, 3):
		var y: float = c.y + float(i) * (ph * 0.145)
		var rw: float = lerpf(top_w, pw, (float(i) + 2.5) / 5.0) * 0.34
		draw_line(Vector2(c.x - rw, y), Vector2(c.x + rw, y), sub, 2.2, true)


func _draw_pedal_brake(c: Vector2, sz: Vector2, fg: Color, active: bool) -> void:
	# Authentic wider automotive brake pedal silhouette with red-tinted active glow.
	var pw: float = sz.x * 0.56
	var ph: float = sz.y * 0.46
	var r: Rect2 = Rect2(c - Vector2(pw * 0.5, ph * 0.5), Vector2(pw, ph))
	var fill: Color = Color(0.95, 0.24, 0.20, 0.38) if active else Color(0.95, 0.32, 0.28, 0.10)
	var rim: Color = Color(1.0, 0.42, 0.36, 1.0) if active else fg
	draw_rect(r, fill, true)
	draw_rect(r, rim, false, 2.4, true)
	for i: int in range(-1, 2):
		var x: float = c.x + float(i) * (pw * 0.22)
		draw_line(Vector2(x, r.position.y + 7.0), Vector2(x, r.end.y - 7.0), rim * Color(1, 1, 1, 0.62), 2.2, true)


func _draw_handbrake(c: Vector2, u: float, fg: Color, active: bool) -> void:
	# Automotive caliper + P drift brake icon.
	var col: Color = Color(1.0, 0.42, 0.34, 1.0) if active else fg
	draw_arc(c, u * 0.72, 0.0, TAU, 28, col, 2.2, true)
	draw_arc(c, u * 0.98, deg_to_rad(-42.0), deg_to_rad(42.0), 12, col, 2.6, true)
	draw_arc(c, u * 0.98, deg_to_rad(138.0), deg_to_rad(222.0), 12, col, 2.6, true)
	# Crisp vector 'P'
	var px: float = c.x - u * 0.20
	draw_line(Vector2(px, c.y + u * 0.36), Vector2(px, c.y - u * 0.36), col, 2.4, true)
	draw_polyline(PackedVector2Array([
		Vector2(px, c.y - u * 0.36),
		Vector2(px + u * 0.32, c.y - u * 0.36),
		Vector2(px + u * 0.40, c.y - u * 0.18),
		Vector2(px + u * 0.32, c.y + u * 0.02),
		Vector2(px, c.y + u * 0.02),
	]), col, 2.4, true)


func _draw_reset(c: Vector2, u: float, fg: Color) -> void:
	# Clean circular refresh arrow.
	var r: float = u * 0.78
	draw_arc(c, r, deg_to_rad(-55.0), deg_to_rad(235.0), 22, fg, 2.4, true)
	var tip: Vector2 = c + Vector2(cos(deg_to_rad(-55.0)), sin(deg_to_rad(-55.0))) * r
	draw_polyline(PackedVector2Array([
		tip + Vector2(-u * 0.42, -u * 0.06),
		tip + Vector2(u * 0.06, u * 0.08),
		tip + Vector2(-u * 0.04, -u * 0.42),
	]), fg, 2.4, true)
