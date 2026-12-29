extends Node
## Tracks the active gameplay mode and active vehicle without coupling UI or physics nodes.
## Autoloaded as `GameManager`. Do NOT add `class_name GameManager`.

enum Mode {
	ON_FOOT = 0,
	DRIVING = 1,
}

var current_mode: Mode = Mode.ON_FOOT
var active_player: CharacterBody3D = null
var active_vehicle: RigidBody3D = null


const ARABIC_FONT_PATH: String = "res://src/assets/fonts/IBMPlexSansArabic-SemiBold.ttf"

func _ready() -> void:
	if ResourceLoader.exists(ARABIC_FONT_PATH):
		var f: Font = load(ARABIC_FONT_PATH) as Font
		if f != null and ThemeDB.get_project_theme() != null:
			ThemeDB.get_project_theme().default_font = f
	EventBus.player_entered_vehicle.connect(_on_player_entered_vehicle)
	EventBus.player_exited_vehicle.connect(_on_player_exited_vehicle)


## Returns true while the player is controlling a vehicle.
func is_driving() -> bool:
	return current_mode == Mode.DRIVING and active_vehicle != null


func _on_player_entered_vehicle(vehicle: Node3D) -> void:
	if vehicle is RigidBody3D:
		active_vehicle = vehicle as RigidBody3D
		current_mode = Mode.DRIVING
		EventBus.game_mode_changed.emit(int(current_mode))


func _on_player_exited_vehicle(_vehicle: Node3D) -> void:
	active_vehicle = null
	current_mode = Mode.ON_FOOT
	EventBus.game_mode_changed.emit(int(current_mode))
