class_name OnFootHUD
extends Control
## Mobile on-foot touch HUD using Godot 4.7's native VirtualJoystick node
## and ergonomic dark frosted-glass vector action buttons.

@onready var interact_button: HudIconButton = $RightActions/InteractButton
@onready var sprint_button: HudIconButton = $RightActions/SprintButton
@onready var jump_button: HudIconButton = $RightActions/JumpButton
@onready var joystick: VirtualJoystick = $VirtualJoystick

var _interact_tween: Tween = null


func _ready() -> void:
	interact_button.visible = false
	interact_button.pressed.connect(_on_interact_pressed)
	jump_button.button_down.connect(_on_jump_down)
	jump_button.button_up.connect(_on_jump_up)
	sprint_button.toggled.connect(_on_sprint_toggled)
	EventBus.interaction_available.connect(_on_interaction_available)
	EventBus.interaction_cleared.connect(_on_interaction_cleared)
	visibility_changed.connect(_on_visibility_changed)


func _on_interaction_available(_target: Node, label: String) -> void:
	interact_button.text = label + "      "
	if not interact_button.visible:
		interact_button.visible = true
		interact_button.modulate.a = 0.0
		if _interact_tween != null and _interact_tween.is_valid():
			_interact_tween.kill()
		_interact_tween = create_tween()
		_interact_tween.tween_property(interact_button, "modulate:a", 1.0, 0.16)


func _on_interaction_cleared() -> void:
	if _interact_tween != null and _interact_tween.is_valid():
		_interact_tween.kill()
	interact_button.visible = false


func _on_interact_pressed() -> void:
	EventBus.interact_requested.emit()


func _on_jump_down() -> void:
	Input.action_press("jump")


func _on_jump_up() -> void:
	Input.action_release("jump")


func _on_sprint_toggled(toggled_on: bool) -> void:
	if GameManager.active_player != null and GameManager.active_player.has_method("set_sprint_override"):
		GameManager.active_player.call("set_sprint_override", toggled_on)


func _on_visibility_changed() -> void:
	if not visible:
		Input.action_release("jump")
		sprint_button.button_pressed = false
