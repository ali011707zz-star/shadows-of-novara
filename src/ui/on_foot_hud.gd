class_name OnFootHUD
extends Control
## Mobile on-foot touch HUD using Godot 4.7's native VirtualJoystick node
## and a contextual interact button driven by EventBus.

@onready var interact_button: Button = $RightActions/InteractButton
@onready var sprint_button: Button = $RightActions/SprintButton
@onready var jump_button: Button = $RightActions/JumpButton
@onready var joystick: VirtualJoystick = $VirtualJoystick


func _ready() -> void:
	interact_button.visible = false
	interact_button.pressed.connect(_on_interact_pressed)
	jump_button.button_down.connect(_on_jump_down)
	jump_button.button_up.connect(_on_jump_up)
	sprint_button.toggled.connect(_on_sprint_toggled)

	EventBus.interaction_available.connect(_on_interaction_available)
	EventBus.interaction_cleared.connect(_on_interaction_cleared)


func _on_interaction_available(_target: Node, label: String) -> void:
	interact_button.text = label
	interact_button.visible = true


func _on_interaction_cleared() -> void:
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
