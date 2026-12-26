class_name InteractionSensor
extends Area3D
## Detects nearby InteractableComponent areas and announces the best target via EventBus.

var _nearby: Array[InteractableComponent] = []
var _current_target: InteractableComponent = null
var sensor_enabled: bool = true


func _ready() -> void:
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = 1 << 3 # Layer 4: Interactables
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	EventBus.interact_requested.connect(_on_interact_requested)


func _physics_process(_delta: float) -> void:
	if not sensor_enabled:
		if _current_target != null:
			_current_target = null
			EventBus.interaction_cleared.emit()
		return
	_refresh_best_target()


## Enables or disables detection (e.g. while driving inside a vehicle).
func set_sensor_enabled(enabled: bool) -> void:
	sensor_enabled = enabled
	monitoring = enabled
	if not enabled:
		_nearby.clear()
		if _current_target != null:
			_current_target = null
			EventBus.interaction_cleared.emit()


## Returns the currently highlighted interactable, or null if none is in range.
func get_current_target() -> InteractableComponent:
	return _current_target


## Triggers the currently focused interactable immediately (useful for tests or keyboard).
func trigger_current(actor: Node3D) -> bool:
	_refresh_best_target()
	if _current_target == null:
		return false
	_current_target.trigger(actor)
	return true


func _on_area_entered(area: Area3D) -> void:
	if area is InteractableComponent:
		var comp: InteractableComponent = area as InteractableComponent
		if not _nearby.has(comp):
			_nearby.append(comp)
		_refresh_best_target()


func _on_area_exited(area: Area3D) -> void:
	if area is InteractableComponent:
		_nearby.erase(area as InteractableComponent)
		_refresh_best_target()


func _on_interact_requested() -> void:
	if not sensor_enabled:
		return
	var actor: Node3D = get_parent() as Node3D
	if actor != null:
		trigger_current(actor)


func _refresh_best_target() -> void:
	var best: InteractableComponent = null
	var best_priority: int = -999999
	var best_dist_sq: float = INF
	var origin: Vector3 = global_position

	for i: int in range(_nearby.size() - 1, -1, -1):
		var item: InteractableComponent = _nearby[i]
		if not is_instance_valid(item):
			_nearby.remove_at(i)
			continue
		if not item.interact_enabled:
			continue
		var dist_sq: float = origin.distance_squared_to(item.global_position)
		if item.interaction_priority > best_priority or (item.interaction_priority == best_priority and dist_sq < best_dist_sq):
			best = item
			best_priority = item.interaction_priority
			best_dist_sq = dist_sq

	if best != _current_target:
		_current_target = best
		if _current_target != null:
			EventBus.interaction_available.emit(_current_target.get_owner_target(), _current_target.prompt_label)
		else:
			EventBus.interaction_cleared.emit()
