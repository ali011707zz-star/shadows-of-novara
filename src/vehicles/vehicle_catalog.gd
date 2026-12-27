class_name VehicleCatalog
extends RefCounted
## Factory & specification catalog for all 5 drivable vehicle archetypes in Shadows of Novara.

const MODEL_PATHS: Dictionary = {
	"hatch": "res://src/assets/private_proto/novara_hatch/novara_hatch.glb",
	"sedan": "res://src/assets/cc_by/ovcs_sedan/sedan.glb",
	"police": "res://src/assets/cc_by/parked_cars/police.glb",
	"muscle": "res://src/assets/cc_by/parked_cars/muscle.glb",
	"taxi": "res://src/assets/cc_by/parked_cars/taxi.glb",
}

const PROMPT_LABELS: Dictionary = {
	"hatch": "قيادة الهاتشباك",
	"sedan": "قيادة السيدان",
	"police": "قيادة الشرطة",
	"muscle": "قيادة الكلاسيك",
	"taxi": "قيادة التاكسي",
}

const HATCH_COLORS: Array[Color] = [
	Color(0.11, 0.17, 0.25), # Deep Metallic Navy (Salim's starter)
	Color(0.58, 0.10, 0.12), # Crimson Red
	Color(0.72, 0.75, 0.79), # Pearl Silver
	Color(0.09, 0.34, 0.31), # Emerald Teal
	Color(0.68, 0.54, 0.30), # Desert Sand Gold
]

const SEDAN_COLORS: Array[Color] = [
	Color(0.84, 0.85, 0.87), # Executive Pearl White
	Color(0.14, 0.17, 0.22), # Obsidian Graphite
	Color(0.22, 0.28, 0.38), # Steel Slate Blue
	Color(0.42, 0.11, 0.15), # Deep Burgundy
]


static func get_prompt_label(archetype: String) -> String:
	return String(PROMPT_LABELS.get(archetype, "دخول السيارة"))


static func has_visible_interior(archetype: String) -> bool:
	return archetype == "hatch" or archetype == "sedan"


static func create_config(archetype: String) -> VehicleConfig:
	var cfg: VehicleConfig = VehicleConfig.new()
	match archetype:
		"sedan":
			cfg.display_name = "سيدان نوفارا"
			cfg.mass_kg = 1420.0
			cfg.center_of_mass = Vector3(0.0, 0.24, 0.05)
			cfg.wheel_radius = 0.34
			cfg.suspension_rest_dist = 0.445
			cfg.spring_strength = 41000.0
			cfg.spring_damper = 5100.0
			cfg.anti_roll_strength = 14500.0
			cfg.engine_force = 5450.0
			cfg.brake_force = 19000.0
			cfg.reverse_force = 3500.0
			cfg.max_speed_kmh = 148.0
			cfg.max_reverse_kmh = 30.0
			cfg.max_steer_deg = 35.0
			cfg.high_speed_steer_factor = 0.24
			cfg.steer_response = 5.4
			cfg.front_grip = 8.6
			cfg.rear_grip = 8.3
			cfg.rear_handbrake_grip = 1.85
			cfg.max_lateral_force = 11200.0
			cfg.rolling_drag = 0.82
			cfg.aero_drag = 0.36
		"police":
			cfg.display_name = "دورية شرطة نوفارا"
			cfg.mass_kg = 1460.0
			cfg.center_of_mass = Vector3(0.0, 0.23, 0.04)
			cfg.wheel_radius = 0.34
			cfg.suspension_rest_dist = 0.445
			cfg.spring_strength = 44000.0
			cfg.spring_damper = 5400.0
			cfg.anti_roll_strength = 16000.0
			cfg.engine_force = 6550.0
			cfg.brake_force = 21500.0
			cfg.reverse_force = 4000.0
			cfg.max_speed_kmh = 166.0
			cfg.max_reverse_kmh = 34.0
			cfg.max_steer_deg = 36.0
			cfg.high_speed_steer_factor = 0.25
			cfg.steer_response = 5.8
			cfg.front_grip = 9.1
			cfg.rear_grip = 8.9
			cfg.rear_handbrake_grip = 1.90
			cfg.max_lateral_force = 12200.0
			cfg.rolling_drag = 0.78
			cfg.aero_drag = 0.34
		"muscle":
			cfg.display_name = "كلاسيك V8 نوفارا"
			cfg.mass_kg = 1500.0
			cfg.center_of_mass = Vector3(0.0, 0.22, 0.06)
			cfg.wheel_radius = 0.34
			cfg.suspension_rest_dist = 0.445
			cfg.spring_strength = 43000.0
			cfg.spring_damper = 5200.0
			cfg.anti_roll_strength = 15000.0
			cfg.engine_force = 7100.0
			cfg.brake_force = 20500.0
			cfg.reverse_force = 4100.0
			cfg.max_speed_kmh = 172.0
			cfg.max_reverse_kmh = 34.0
			cfg.max_steer_deg = 35.0
			cfg.high_speed_steer_factor = 0.24
			cfg.steer_response = 5.6
			cfg.front_grip = 8.7
			cfg.rear_grip = 7.5
			cfg.rear_handbrake_grip = 1.55
			cfg.max_lateral_force = 11800.0
			cfg.rolling_drag = 0.76
			cfg.aero_drag = 0.34
		"taxi":
			cfg.display_name = "تاكسي نوفارا"
			cfg.mass_kg = 1380.0
			cfg.center_of_mass = Vector3(0.0, 0.24, 0.05)
			cfg.wheel_radius = 0.34
			cfg.suspension_rest_dist = 0.445
			cfg.spring_strength = 39500.0
			cfg.spring_damper = 4900.0
			cfg.anti_roll_strength = 14000.0
			cfg.engine_force = 4950.0
			cfg.brake_force = 18200.0
			cfg.reverse_force = 3300.0
			cfg.max_speed_kmh = 138.0
			cfg.max_reverse_kmh = 28.0
			cfg.max_steer_deg = 36.0
			cfg.high_speed_steer_factor = 0.24
			cfg.steer_response = 5.5
			cfg.front_grip = 8.5
			cfg.rear_grip = 8.2
			cfg.rear_handbrake_grip = 1.85
			cfg.max_lateral_force = 10800.0
			cfg.rolling_drag = 0.84
			cfg.aero_drag = 0.37
		_:
			# Default: Salim's Hatchback ("hatch")
			cfg.display_name = "هاتشباك سليم"
			cfg.mass_kg = 1320.0
			cfg.center_of_mass = Vector3(0.0, 0.24, 0.05)
			cfg.wheel_radius = 0.34
			cfg.suspension_rest_dist = 0.445
			cfg.spring_strength = 38000.0
			cfg.spring_damper = 4800.0
			cfg.anti_roll_strength = 13500.0
			cfg.engine_force = 4750.0
			cfg.brake_force = 17500.0
			cfg.reverse_force = 3200.0
			cfg.max_speed_kmh = 134.0
			cfg.max_reverse_kmh = 28.0
			cfg.max_steer_deg = 35.0
			cfg.high_speed_steer_factor = 0.24
			cfg.steer_response = 5.4
			cfg.front_grip = 8.4
			cfg.rear_grip = 8.1
			cfg.rear_handbrake_grip = 1.85
			cfg.max_lateral_force = 10400.0
			cfg.rolling_drag = 0.85
			cfg.aero_drag = 0.38
	return cfg
