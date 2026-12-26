class_name HUDRoot
extends CanvasLayer
## Hosts OnFootHUD, DrivingHUD, locked-LTR safe-area margins, FPS counter, and reset button.

@onready var safe_margin: MarginContainer = $SafeMargin
@onready var on_foot_hud: Control = $SafeMargin/OnFootHUD
@onready var driving_hud: Control = $SafeMargin/DrivingHUD
@onready var fps_label: Label = $SafeMargin/TopBar/StatsPanel/StatsLabel
@onready var mode_label: Label = $SafeMargin/TopBar/ModePanel/ModeLabel
@onready var reset_button: Button = $SafeMargin/TopBar/ResetButton

var _stats_timer: float = 0.0


func _ready() -> void:
	# Lock touch HUD layout to LTR so thumbs stay on physical Left/Right on Arabic phones.
	safe_margin.layout_direction = Control.LAYOUT_DIRECTION_LTR
	reset_button.pressed.connect(func() -> void: EventBus.reset_requested.emit())
	EventBus.game_mode_changed.connect(_on_game_mode_changed)
	_apply_safe_area_margins()
	_on_game_mode_changed(int(GameManager.current_mode))


func _process(delta: float) -> void:
	_stats_timer += delta
	if _stats_timer >= 0.25:
		_stats_timer = 0.0
		var fps: int = Engine.get_frames_per_second()
		var frame_ms: float = 1000.0 / maxf(float(fps), 1.0)
		fps_label.text = "%d FPS (%.1f ms)" % [fps, frame_ms]


func _on_game_mode_changed(new_mode: int) -> void:
	var driving: bool = new_mode == GameManager.Mode.DRIVING
	on_foot_hud.visible = not driving
	driving_hud.visible = driving
	mode_label.text = "الوضع: قيادة" if driving else "الوضع: مشي"


func _apply_safe_area_margins() -> void:
	var screen_size: Vector2i = DisplayServer.window_get_size()
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	var left: int = 24
	var top: int = 14
	var right: int = 24
	var bottom: int = 16

	if screen_size.x > 0 and screen_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
		var viewport_size: Vector2 = get_viewport().get_visible_rect().size
		var scale_x: float = viewport_size.x / float(screen_size.x)
		var scale_y: float = viewport_size.y / float(screen_size.y)
		left = maxi(left, clampi(int(round(float(safe_rect.position.x) * scale_x)), 0, 96))
		top = maxi(top, clampi(int(round(float(safe_rect.position.y) * scale_y)), 0, 56))
		var right_px: int = max(0, screen_size.x - (safe_rect.position.x + safe_rect.size.x))
		var bottom_px: int = max(0, screen_size.y - (safe_rect.position.y + safe_rect.size.y))
		right = maxi(right, clampi(int(round(float(right_px) * scale_x)), 0, 96))
		bottom = maxi(bottom, clampi(int(round(float(bottom_px) * scale_y)), 0, 56))

	safe_margin.add_theme_constant_override("margin_left", left)
	safe_margin.add_theme_constant_override("margin_top", top)
	safe_margin.add_theme_constant_override("margin_right", right)
	safe_margin.add_theme_constant_override("margin_bottom", bottom)
