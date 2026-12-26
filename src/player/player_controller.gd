class_name PlayerController
extends CharacterBody3D
## Third-person character controller driving a rigged CC0 Quaternius humanoid
## with camera-relative movement, coyote time, jump buffering, and vehicle transitions.

@export var walk_speed: float = 5.0
@export var sprint_speed: float = 8.6
@export var acceleration: float = 20.0
@export var air_acceleration: float = 8.0
@export var deceleration: float = 22.0
@export var turn_speed: float = 14.0
@export var jump_velocity: float = 7.2
@export var coyote_duration: float = 0.14
@export var jump_buffer_duration: float = 0.14

@onready var visual_root: Node3D = $VisualRoot
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var camera_pivot: ThirdPersonCamera = $CameraPivot
@onready var interaction_sensor: InteractionSensor = $InteractionSensor

var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _gravity: float = 9.8
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _sprint_override: bool = false
var _in_vehicle: bool = false


func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	GameManager.active_player = self
	_apply_character_palette()
	_setup_character_animations()
	EventBus.player_entered_vehicle.connect(_on_entered_vehicle)
	EventBus.player_exited_vehicle.connect(_on_exited_vehicle)


func _unhandled_input(event: InputEvent) -> void:
	if _in_vehicle:
		return
	if event.is_action_pressed("interact"):
		EventBus.interact_requested.emit()
	elif event.is_action_pressed("reset_scene"):
		EventBus.reset_requested.emit()


func _physics_process(delta: float) -> void:
	if _in_vehicle:
		return

	if is_on_floor():
		_coyote_timer = coyote_duration
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y -= _gravity * delta

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_duration
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		_play_animation("Jump", 0.1, 1.15)

	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis: Basis = camera_pivot.get_flat_yaw_basis()
	var move_dir: Vector3 = cam_basis.x * input_vec.x + cam_basis.z * input_vec.y
	move_dir.y = 0.0
	if move_dir.length_squared() > 1.0:
		move_dir = move_dir.normalized()

	var sprinting: bool = _sprint_override or Input.is_action_pressed("sprint")
	var target_speed: float = sprint_speed if sprinting else walk_speed
	var desired_hvel: Vector3 = move_dir * target_speed

	var current_hvel: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var rate: float = deceleration
	if move_dir.length_squared() > 0.001:
		rate = acceleration if is_on_floor() else air_acceleration
	var new_hvel: Vector3 = current_hvel.move_toward(desired_hvel, rate * delta)
	velocity.x = new_hvel.x
	velocity.z = new_hvel.z

	move_and_slide()
	_update_visuals_and_animation(new_hvel, delta)


## Sets the touch HUD sprint toggle state.
func set_sprint_override(enabled: bool) -> void:
	_sprint_override = enabled


## Teleports the player cleanly to a world spawn transform.
func reset_to_transform(spawn_transform: Transform3D) -> void:
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	camera_pivot.set_yaw(spawn_transform.basis.get_euler().y)
	_play_animation("Idle", 0.1, 1.0)


## Returns true when the player is currently seated in a vehicle.
func is_in_vehicle() -> bool:
	return _in_vehicle


## Returns the active animation clip name (useful for automated tests).
func get_current_animation() -> String:
	return _current_anim


func _apply_character_palette() -> void:
	var meshes: Array[Node] = visual_root.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return
	var mi: MeshInstance3D = meshes[0] as MeshInstance3D
	if mi.mesh == null:
		return
	var overrides: Dictionary = {
		"Skin": Color(0.84, 0.64, 0.48, 1.0),
		"Shirt": Color(0.14, 0.40, 0.49, 1.0),
		"Pants": Color(0.17, 0.20, 0.25, 1.0),
		"Belt": Color(0.28, 0.20, 0.14, 1.0),
		"Hair": Color(0.22, 0.15, 0.10, 1.0),
	}
	for s: int in range(mi.mesh.get_surface_count()):
		var mat: Material = mi.mesh.surface_get_material(s)
		if mat is StandardMaterial3D:
			var sm: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			if overrides.has(sm.resource_name):
				sm.albedo_color = overrides[sm.resource_name]
				sm.roughness = 0.78
			mi.set_surface_override_material(s, sm)


func _setup_character_animations() -> void:
	var found: Array[Node] = visual_root.find_children("*", "AnimationPlayer", true, false)
	if found.is_empty():
		return
	_anim_player = found[0] as AnimationPlayer
	for loop_clip: String in ["Idle", "Walk", "Run"]:
		if _anim_player.has_animation(loop_clip):
			_anim_player.get_animation(loop_clip).loop_mode = Animation.LOOP_LINEAR
	_play_animation("Idle", 0.0, 1.0)


func _update_visuals_and_animation(horizontal_velocity: Vector3, delta: float) -> void:
	var speed: float = horizontal_velocity.length()
	if speed > 0.25:
		var target_yaw: float = atan2(-horizontal_velocity.x, -horizontal_velocity.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, minf(turn_speed * delta, 1.0))

	if not is_on_floor():
		_play_animation("Jump", 0.12, 1.0)
	elif speed > 6.2:
		_play_animation("Run", 0.16, clampf(speed / 7.5, 0.9, 1.35))
	elif speed > 0.35:
		_play_animation("Walk", 0.16, clampf(speed / 4.2, 0.8, 1.35))
	else:
		_play_animation("Idle", 0.2, 1.0)


func _play_animation(anim_name: String, blend: float, speed_scale: float) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name:
		_anim_player.speed_scale = speed_scale
		return
	_current_anim = anim_name
	_anim_player.speed_scale = speed_scale
	_anim_player.play(anim_name, blend)


func _on_entered_vehicle(_vehicle: Node3D) -> void:
	_in_vehicle = true
	_sprint_override = false
	velocity = Vector3.ZERO
	visible = false
	collision_shape.set_deferred("disabled", true)
	interaction_sensor.set_sensor_enabled(false)
	camera_pivot.set_active(false)


func _on_exited_vehicle(vehicle: Node3D) -> void:
	var exit_pos: Vector3 = vehicle.global_position + vehicle.global_transform.basis.x * -2.3 + Vector3.UP * 0.2
	if vehicle.has_method("get_exit_world_position"):
		exit_pos = vehicle.call("get_exit_world_position")
	global_position = exit_pos
	velocity = Vector3.ZERO
	_in_vehicle = false
	visible = true
	collision_shape.set_deferred("disabled", false)
	interaction_sensor.set_sensor_enabled(true)
	camera_pivot.set_yaw(vehicle.global_transform.basis.get_euler().y)
	camera_pivot.set_active(true)
	_play_animation("Idle", 0.05, 1.0)
