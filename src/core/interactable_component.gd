class_name InteractableComponent
extends Area3D
## Reusable interaction trigger for doors, vehicles, props, and NPCs.
## Emits `interacted` when the player activates the contextual interact button or key.

signal interacted(actor: Node3D)

@export var prompt_label: String = "تفاعل"
@export var interact_enabled: bool = true
@export var interaction_priority: int = 0


func _ready() -> void:
	monitoring = false
	monitorable = true
	collision_layer = 1 << 3 # Layer 4: Interactables
	collision_mask = 0


## Invokes the interaction callback if currently enabled.
func trigger(actor: Node3D) -> void:
	if not interact_enabled:
		return
	interacted.emit(actor)


## Returns the owning interactable node (parent by convention).
func get_owner_target() -> Node:
	if get_parent() != null:
		return get_parent()
	return self
