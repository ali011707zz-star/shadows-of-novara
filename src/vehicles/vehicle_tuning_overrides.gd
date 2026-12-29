class_name VehicleTuningOverrides
extends RefCounted
## Per-Model Driving Dynamics Overrides across Shadows of Novara's 58-Vehicle Fleet (v0.16.0).
## Ensures that vehicles within the same broad category still have genuinely distinct acceleration,
## top speed, braking bite, steering sharpness, drift slip, suspension travel, and mass feel.
## Never alters Salim's starter "hatch" so its smoke-test baseline remains 100% locked!

static func apply(archetype: String, cfg: VehicleConfig) -> void:
	match archetype:
		# Economy & Compact Hatchback differentiation
		"economy_compact", "retro_city":
			cfg.mass_kg = 1120.0
			cfg.engine_force = 3850.0
			cfg.max_speed_kmh = 118.0
			cfg.brake_force = 15200.0
			cfg.max_steer_deg = 38.0
			cfg.steer_response = 5.8
			cfg.front_grip = 8.1
			cfg.rear_grip = 7.9
			cfg.aero_drag = 0.40
		"hot_hatchback":
			cfg.mass_kg = 1260.0
			cfg.engine_force = 6150.0
			cfg.max_speed_kmh = 176.0
			cfg.brake_force = 20500.0
			cfg.steer_response = 6.3
			cfg.front_grip = 9.5
			cfg.rear_grip = 8.8
			cfg.rear_handbrake_grip = 1.55
		# Supercars: Aqua = track grip weapon, Orange = launch/accel beast, Red = balanced V12, Pearl = high-speed GT
		"supercar_aqua":
			cfg.mass_kg = 1280.0
			cfg.engine_force = 9100.0
			cfg.max_speed_kmh = 238.0
			cfg.brake_force = 28500.0
			cfg.steer_response = 7.1
			cfg.front_grip = 11.4
			cfg.rear_grip = 11.0
			cfg.aero_drag = 0.25
		"supercar_orange":
			cfg.mass_kg = 1310.0
			cfg.engine_force = 9650.0
			cfg.max_speed_kmh = 232.0
			cfg.brake_force = 27800.0
			cfg.steer_response = 6.9
			cfg.front_grip = 10.9
			cfg.rear_grip = 10.2
			cfg.aero_drag = 0.27
		"supercar_red":
			cfg.mass_kg = 1340.0
			cfg.engine_force = 8900.0
			cfg.max_speed_kmh = 228.0
			cfg.brake_force = 26800.0
			cfg.steer_response = 6.7
			cfg.front_grip = 10.8
			cfg.rear_grip = 10.4
		"supercar_pearl", "track_barchetta":
			cfg.mass_kg = 1240.0
			cfg.engine_force = 9250.0
			cfg.max_speed_kmh = 242.0
			cfg.brake_force = 28000.0
			cfg.steer_response = 7.0
			cfg.aero_drag = 0.24
		# Muscle & Street Drag differentiation (rear-wheel torque & controlled drift!)
		"street_drag_black":
			cfg.mass_kg = 1480.0
			cfg.engine_force = 8900.0
			cfg.max_speed_kmh = 204.0
			cfg.front_grip = 8.6
			cfg.rear_grip = 6.7
			cfg.rear_handbrake_grip = 1.30
		"street_hotrod_purple":
			cfg.mass_kg = 1390.0
			cfg.engine_force = 7800.0
			cfg.max_speed_kmh = 188.0
			cfg.front_grip = 8.8
			cfg.rear_grip = 6.9
			cfg.rear_handbrake_grip = 1.32
		"classic_muscle":
			cfg.mass_kg = 1620.0
			cfg.engine_force = 7200.0
			cfg.max_speed_kmh = 172.0
			cfg.front_grip = 8.4
			cfg.rear_grip = 6.6
			cfg.spring_strength = 39000.0
		# SUVs & Pickups differentiation
		"boxy_offroader":
			cfg.mass_kg = 2180.0
			cfg.suspension_rest_dist = 0.56
			cfg.spring_strength = 52000.0
			cfg.engine_force = 7600.0
			cfg.max_speed_kmh = 138.0
			cfg.center_of_mass = Vector3(0.0, 0.32, 0.04)
		"desert_pickup":
			cfg.mass_kg = 2040.0
			cfg.suspension_rest_dist = 0.56
			cfg.spring_strength = 54000.0
			cfg.engine_force = 8350.0
			cfg.max_speed_kmh = 162.0
			cfg.rear_grip = 7.6
		# Police & Ambulance distinct pursuit vs medical van dynamics
		"police":
			cfg.mass_kg = 1520.0
			cfg.engine_force = 7650.0
			cfg.brake_force = 24200.0
			cfg.max_speed_kmh = 194.0
			cfg.steer_response = 6.3
			cfg.front_grip = 9.8
			cfg.rear_grip = 9.5
			cfg.aero_drag = 0.31
		"ambulance":
			cfg.mass_kg = 2480.0
			cfg.center_of_mass = Vector3(0.0, 0.34, 0.02)
			cfg.engine_force = 7400.0
			cfg.brake_force = 25000.0
			cfg.max_speed_kmh = 136.0
			cfg.steer_response = 4.6
			cfg.aero_drag = 0.48
		# Heavy Commercial differentiation (School Bus vs Show Semi vs Box/Dump Truck)
		"school_bus":
			cfg.mass_kg = 3900.0
			cfg.center_of_mass = Vector3(0.0, 0.36, 0.0)
			cfg.engine_force = 9600.0
			cfg.brake_force = 34000.0
			cfg.max_speed_kmh = 94.0
			cfg.max_steer_deg = 29.0
			cfg.steer_response = 3.6
			cfg.aero_drag = 0.58
		"show_semi":
			cfg.mass_kg = 4400.0
			cfg.center_of_mass = Vector3(0.0, 0.36, -0.10)
			cfg.engine_force = 12400.0
			cfg.brake_force = 38000.0
			cfg.max_speed_kmh = 110.0
			cfg.max_steer_deg = 30.0
			cfg.steer_response = 3.8
			cfg.aero_drag = 0.56
		"dump_truck":
			cfg.mass_kg = 4100.0
			cfg.engine_force = 11000.0
			cfg.max_speed_kmh = 96.0
			cfg.steer_response = 3.9
		# Motorcycles: 5 unmistakably distinct bikes!
		"moto_sport":
			cfg.mass_kg = 440.0
			cfg.engine_force = 4250.0
			cfg.brake_force = 13200.0
			cfg.max_speed_kmh = 212.0
			cfg.steer_response = 7.4
			cfg.front_grip = 10.4
			cfg.rear_grip = 10.0
			cfg.aero_drag = 0.22
		"moto_police":
			cfg.mass_kg = 510.0
			cfg.engine_force = 4150.0
			cfg.brake_force = 13000.0
			cfg.max_speed_kmh = 196.0
			cfg.steer_response = 7.0
			cfg.front_grip = 10.0
			cfg.rear_grip = 9.7
			cfg.aero_drag = 0.25
		"moto_dirt":
			cfg.mass_kg = 390.0
			cfg.suspension_rest_dist = 0.54
			cfg.engine_force = 3350.0
			cfg.brake_force = 11200.0
			cfg.max_speed_kmh = 152.0
			cfg.steer_response = 7.6
			cfg.front_grip = 9.2
			cfg.rear_grip = 8.4
			cfg.aero_drag = 0.30
		"moto_chopper":
			cfg.mass_kg = 610.0
			cfg.engine_force = 3550.0
			cfg.brake_force = 11400.0
			cfg.max_speed_kmh = 164.0
			cfg.steer_response = 5.8
			cfg.front_grip = 8.8
			cfg.rear_grip = 8.6
			cfg.aero_drag = 0.32
		"moto_scooter":
			cfg.mass_kg = 310.0
			cfg.engine_force = 1950.0
			cfg.brake_force = 9200.0
			cfg.max_speed_kmh = 88.0
			cfg.steer_response = 7.5
			cfg.front_grip = 8.6
			cfg.rear_grip = 8.6
			cfg.aero_drag = 0.34
