class_name HUDRoot
extends CanvasLayer
## Hosts OnFootHUD, DrivingHUD, OpenWorldHUD (GPS Minimap, Cash, Wanted Stars, Mission & Dialogue),
## locked-LTR safe-area margins, minimal corner FPS readout, and compact circular reset button.

@onready var safe_margin: MarginContainer = $SafeMargin
@onready var on_foot_hud: Control = $SafeMargin/OnFootHUD
@onready var driving_hud: Control = $SafeMargin/DrivingHUD
@onready var fps_label: Label = $SafeMargin/TopBar/FpsBadge/FpsLabel
@onready var reset_button: HudIconButton = $SafeMargin/TopBar/ResetButton

var open_world_hud: OpenWorldHUD = null
var _stats_timer: float = 0.0
var _fade_tween: Tween = null

func _ready() -> void:
	# Lock touch HUD layout to LTR so thumbs stay on physical Left/Right on Arabic phones.
	safe_margin.layout_direction = Control.LAYOUT_DIRECTION_LTR
	open_world_hud = OpenWorldHUD.new()
	open_world_hud.name = "OpenWorldHUD"
	safe_margin.add_child(open_world_hud)
	reset_button.pressed.connect(func() -> void: EventBus.reset_requested.emit())
	EventBus.game_mode_changed.connect(_on_game_mode_changed)
	_apply_safe_area_margins()
	_apply_mode_immediate(int(GameManager.current_mode))

func get_open_world_hud() -> OpenWorldHUD:
	return open_world_hud

func _process(delta: float) -> void:
	_stats_timer += delta
	if _stats_timer >= 0.35:
		_stats_timer = 0.0
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()

func _apply_mode_immediate(mode: int) -> void:
	var driving: bool = mode == GameManager.Mode.DRIVING
	on_foot_hud.visible = not driving
	on_foot_hud.modulate.a = 0.0 if driving else 1.0
	driving_hud.visible = driving
	driving_hud.modulate.a = 1.0 if driving else 0.0

func _on_game_mode_changed(new_mode: int) -> void:
	var driving: bool = new_mode == GameManager.Mode.DRIVING
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	on_foot_hud.visible = not driving
	driving_hud.visible = driving
	var target_hud: Control = driving_hud if driving else on_foot_hud
	target_hud.modulate.a = 0.0
	_fade_tween = create_tween()
	_fade_tween.tween_property(target_hud, "modulate:a", 1.0, 0.18)

func _apply_safe_area_margins() -> void:
	var screen_size: Vector2i = DisplayServer.window_get_size()
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	var left: int = 20
	var top: int = 12
	var right: int = 20
	var bottom: int = 14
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
