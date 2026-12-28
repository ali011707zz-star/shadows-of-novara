class_name VehicleCatalog
extends RefCounted
## Complete 35-vehicle CC BY 4.0 catalog for Shadows of Novara covering all 14 urban categories:
## Economy/Hatchback, Luxury Sedan, Sports, Supercar, Convertibles/Open-Roof, SUV, Pickup,
## Muscle, Taxi, Police, Ambulance, Fire Engine, Commercial Trucks, Vans & Buses,
## plus 12 ultra-lightweight low-poly LOD proxy models (~99 KB each) for distant traffic!

const V_BASE: String = "res://src/assets/cc_by/vinish_vehicles/"
const LP_BASE: String = "res://src/assets/cc_by/vinish_lowpoly/"

const MODEL_PATHS: Dictionary = {
	# Starter & Sedans / Hatchbacks (CC BY 4.0)
	"hatch":                V_BASE + "electric-luxury-fastback.glb",
	"hot_hatchback":        V_BASE + "hot-hatchback.glb",
	"retro_city":           V_BASE + "retro-city-car.glb",
	"sedan":                "res://src/assets/cc_by/ovcs_sedan/sedan.glb",
	"luxury_saloon":        V_BASE + "flagship-luxury-saloon.glb",
	# Sports & Supercars & Muscle
	"supercar":             V_BASE + "mid-engine-supercar.glb",
	"grand_tourer":         V_BASE + "v12-grand-tourer.glb",
	"muscle":               V_BASE + "muscle-coupe.glb",
	"track_barchetta":      V_BASE + "track-barchetta.glb",
	# Convertibles & Open-Roof Roadsters (10 models)
	"luxury_convertible":   V_BASE + "modern-luxury-convertible.glb",
	"sports_roadster":      V_BASE + "modern-sports-roadster.glb",
	"electric_roadster":    V_BASE + "electric-grand-roadster.glb",
	"beach_speedster":      V_BASE + "beach-speedster.glb",
	"fifties_roadster":     V_BASE + "fifties-sports-roadster.glb",
	"sixties_gt":           V_BASE + "sixties-gt-convertible.glb",
	"seventies_conv":       V_BASE + "seventies-luxury-convertible.glb",
	"grand_fin_conv":       V_BASE + "grand-fin-convertible.glb",
	"riviera_speedster":    V_BASE + "riviera-boat-tail-speedster.glb",
	# SUVs & Off-Road & Pickups
	"luxury_suv":           V_BASE + "luxury-suv.glb",
	"boxy_offroader":       V_BASE + "boxy-off-roader.glb",
	"crew_pickup":          V_BASE + "luxury-crew-cab-pickup.glb",
	"desert_pickup":        V_BASE + "desert-performance-pickup.glb",
	# Civic & Emergency Services
	"police":               V_BASE + "police-pursuit-saloon.glb",
	"taxi":                 V_BASE + "city-taxi.glb",
	"ambulance":            V_BASE + "ambulance-van.glb",
	"fire_engine":          V_BASE + "fire-engine.glb",
	# Commercial Vans, Buses & Heavy Trucks
	"vip_van":              V_BASE + "vip-luxury-van.glb",
	"camper_van":           V_BASE + "camper-van.glb",
	"food_truck":           V_BASE + "food-truck.glb",
	"school_bus":           V_BASE + "school-bus.glb",
	"box_truck":            V_BASE + "box-delivery-truck.glb",
	"tow_truck":            V_BASE + "flatbed-tow-truck.glb",
	"dump_truck":           V_BASE + "tipper-dump-truck.glb",
	"show_semi":            V_BASE + "chrome-show-semi.glb",
	# Legacy civic classic (preserved CC BY 4.0)
	"classic_muscle":       "res://src/assets/cc_by/parked_cars/muscle.glb",
}

const LOWPOLY_LOD_PATHS: Dictionary = {
	"hatch":                LP_BASE + "hatchback-01.glb",
	"hot_hatchback":        LP_BASE + "hatchback-01.glb",
	"retro_city":           LP_BASE + "hatchback-01.glb",
	"sedan":                LP_BASE + "sedan-01.glb",
	"luxury_saloon":        LP_BASE + "sedan-01.glb",
	"supercar":             LP_BASE + "race-car-01.glb",
	"grand_tourer":         LP_BASE + "sports-car-01.glb",
	"muscle":               LP_BASE + "rally-car-01.glb",
	"classic_muscle":       LP_BASE + "rally-car-01.glb",
	"track_barchetta":      LP_BASE + "race-car-01.glb",
	"luxury_convertible":   LP_BASE + "sports-car-01.glb",
	"sports_roadster":      LP_BASE + "sports-car-01.glb",
	"electric_roadster":    LP_BASE + "sports-car-01.glb",
	"beach_speedster":      LP_BASE + "sports-car-01.glb",
	"fifties_roadster":     LP_BASE + "sports-car-01.glb",
	"sixties_gt":           LP_BASE + "sports-car-01.glb",
	"seventies_conv":       LP_BASE + "sedan-01.glb",
	"grand_fin_conv":       LP_BASE + "sedan-01.glb",
	"riviera_speedster":    LP_BASE + "sports-car-01.glb",
	"luxury_suv":           LP_BASE + "suv-01.glb",
	"boxy_offroader":       LP_BASE + "suv-01.glb",
	"crew_pickup":          LP_BASE + "pickup-truck-01.glb",
	"desert_pickup":        LP_BASE + "pickup-truck-01.glb",
	"police":               LP_BASE + "police-car-01.glb",
	"taxi":                 LP_BASE + "taxi-01.glb",
	"ambulance":            LP_BASE + "delivery-van-01.glb",
	"fire_engine":          LP_BASE + "box-truck-01.glb",
	"vip_van":              LP_BASE + "delivery-van-01.glb",
	"camper_van":           LP_BASE + "delivery-van-01.glb",
	"food_truck":           LP_BASE + "delivery-van-01.glb",
	"school_bus":           LP_BASE + "city-bus-01.glb",
	"box_truck":            LP_BASE + "box-truck-01.glb",
	"tow_truck":            LP_BASE + "box-truck-01.glb",
	"dump_truck":           LP_BASE + "box-truck-01.glb",
	"show_semi":            LP_BASE + "box-truck-01.glb",
}

const PROMPT_LABELS: Dictionary = {
	"hatch":                "قيادة فاستباك سليم",
	"hot_hatchback":        "قيادة الهاتشباك الرياضية",
	"retro_city":           "قيادة السيارة الكلاسيكية",
	"sedan":                "قيادة السيدان",
	"luxury_saloon":        "قيادة الصالون الفاخرة",
	"supercar":             "قيادة السوبركار",
	"grand_tourer":         "قيادة الجراند تورر V12",
	"muscle":               "قيادة الماسل كوبيه",
	"classic_muscle":       "قيادة الكلاسيك V8",
	"track_barchetta":      "قيادة باركيتا السباق",
	"luxury_convertible":   "قيادة المكشوفة الفاخرة",
	"sports_roadster":      "قيادة الرودستر الرياضية",
	"electric_roadster":    "قيادة الرودستر الكهربائية",
	"beach_speedster":      "قيادة سبيدستر الشاطئ",
	"fifties_roadster":     "قيادة رودستر الخمسينات",
	"sixties_gt":           "قيادة GT الستينات",
	"seventies_conv":       "قيادة مكشوفة السبعينات",
	"grand_fin_conv":       "قيادة المكشوفة الكلاسيكية",
	"riviera_speedster":    "قيادة سبيدستر الكورنيش",
	"luxury_suv":           "قيادة الدفع الرباعي الفاخرة",
	"boxy_offroader":       "قيادة الجيب الصحراوي",
	"crew_pickup":          "قيادة البيك أب",
	"desert_pickup":        "قيادة بيك أب الأداء",
	"police":               "قيادة دورية الشرطة",
	"taxi":                 "قيادة تاكسي نوفارا",
	"ambulance":            "قيادة سيارة الإسعاف",
	"fire_engine":          "قيادة شاحنة الإطفاء",
	"vip_van":              "قيادة فان VIP",
	"camper_van":           "قيادة فان الرحلات",
	"food_truck":           "قيادة عربة الطعام",
	"school_bus":           "قيادة الحافلة",
	"box_truck":            "قيادة شاحنة التوصيل",
	"tow_truck":            "قيادة شاحنة السحب",
	"dump_truck":           "قيادة الشاحنة القلابة",
	"show_semi":            "قيادة الشاحنة الثقيلة",
}

const VEHICLE_CATEGORIES: Dictionary = {
	"hatch": "economy", "hot_hatchback": "economy", "retro_city": "economy", "sedan": "economy",
	"luxury_saloon": "luxury", "vip_van": "van",
	"supercar": "supercar", "track_barchetta": "supercar",
	"grand_tourer": "sports", "sports_roadster": "sports", "electric_roadster": "sports",
	"muscle": "muscle", "classic_muscle": "muscle",
	"luxury_convertible": "convertible", "beach_speedster": "convertible", "fifties_roadster": "convertible",
	"sixties_gt": "convertible", "seventies_conv": "convertible", "grand_fin_conv": "convertible", "riviera_speedster": "convertible",
	"luxury_suv": "suv", "boxy_offroader": "suv",
	"crew_pickup": "pickup", "desert_pickup": "pickup",
	"police": "emergency", "ambulance": "emergency", "fire_engine": "emergency",
	"taxi": "taxi",
	"camper_van": "van", "food_truck": "van", "school_bus": "bus",
	"box_truck": "truck", "tow_truck": "truck", "dump_truck": "truck", "show_semi": "truck",
}

const DISTRICT_POOLS: Dictionary = {
	"downtown":    ["luxury_saloon", "supercar", "grand_tourer", "luxury_suv", "taxi", "police", "vip_van", "electric_roadster", "hatch"],
	"commercial":  ["taxi", "sedan", "hot_hatchback", "food_truck", "box_truck", "luxury_convertible", "vip_van", "ambulance", "hatch"],
	"residential": ["hatch", "sedan", "retro_city", "hot_hatchback", "luxury_suv", "school_bus", "camper_van", "taxi", "crew_pickup"],
	"industrial":  ["box_truck", "dump_truck", "tow_truck", "show_semi", "crew_pickup", "desert_pickup", "fire_engine", "boxy_offroader"],
	"marina":      ["luxury_convertible", "beach_speedster", "riviera_speedster", "sports_roadster", "sixties_gt", "seventies_conv", "grand_fin_conv", "fifties_roadster"],
	"parkland":    ["camper_van", "luxury_suv", "electric_roadster", "retro_city", "food_truck", "taxi", "sedan"],
	"suburbs":     ["luxury_suv", "crew_pickup", "sedan", "retro_city", "boxy_offroader", "school_bus", "hatch"],
	"highway":     ["supercar", "grand_tourer", "muscle", "track_barchetta", "police", "show_semi", "desert_pickup", "luxury_saloon"],
}

const HATCH_COLORS: Array[Color] = [
	Color(0.11, 0.17, 0.25), # Deep Metallic Navy (Salim's starter)
	Color(0.58, 0.10, 0.12), # Crimson Red
	Color(0.72, 0.75, 0.79), # Pearl Silver
	Color(0.09, 0.34, 0.31), # Emerald Teal
	Color(0.68, 0.54, 0.30), # Desert Sand Gold
	Color(0.85, 0.87, 0.90), # Glacier White
	Color(0.16, 0.18, 0.22), # Graphite Metallic
]

const SEDAN_COLORS: Array[Color] = [
	Color(0.84, 0.85, 0.87),
	Color(0.14, 0.17, 0.22),
	Color(0.22, 0.28, 0.38),
	Color(0.42, 0.11, 0.15),
]

static func get_all_archetypes() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for k: Variant in MODEL_PATHS.keys():
		out.append(String(k))
	return out

static func get_archetype_count() -> int:
	return MODEL_PATHS.size()

static func get_category(archetype: String) -> String:
	return String(VEHICLE_CATEGORIES.get(archetype, "economy"))

static func pick_for_district(district_id: String, seed_idx: int) -> String:
	var pool: Array = DISTRICT_POOLS.get(district_id, DISTRICT_POOLS["downtown"]) as Array
	return String(pool[absi(seed_idx) % pool.size()])

static func get_lowpoly_lod_path(archetype: String) -> String:
	return String(LOWPOLY_LOD_PATHS.get(archetype, LP_BASE + "sedan-01.glb"))

static func get_prompt_label(archetype: String) -> String:
	return String(PROMPT_LABELS.get(archetype, "دخول السيارة"))

static func has_visible_interior(archetype: String) -> bool:
	return archetype == "hatch" or archetype == "sedan" or get_category(archetype) == "convertible"

static func is_emergency(archetype: String) -> bool:
	return archetype == "police" or archetype == "ambulance" or archetype == "fire_engine"

static func create_config(archetype: String) -> VehicleConfig:
	var cfg: VehicleConfig = VehicleConfig.new()
	cfg.display_name = get_prompt_label(archetype).replace("قيادة ", "")
	var cat: String = get_category(archetype)
	# Default balanced baseline (Salim's starter "hatch" preserves exact smoke-test calibrated curve!)
	if archetype == "hatch":
		cfg.display_name = "فاستباك سليم"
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

	match cat:
		"supercar":
			cfg.mass_kg = 1340.0
			cfg.center_of_mass = Vector3(0.0, 0.19, 0.06)
			cfg.wheel_radius = 0.34
			cfg.suspension_rest_dist = 0.435
			cfg.spring_strength = 47000.0
			cfg.spring_damper = 5800.0
			cfg.anti_roll_strength = 18500.0
			cfg.engine_force = 8200.0
			cfg.brake_force = 24000.0
			cfg.reverse_force = 4200.0
			cfg.max_speed_kmh = 205.0
			cfg.max_reverse_kmh = 36.0
			cfg.max_steer_deg = 34.0
			cfg.high_speed_steer_factor = 0.22
			cfg.steer_response = 6.2
			cfg.front_grip = 10.2
			cfg.rear_grip = 9.8
			cfg.rear_handbrake_grip = 1.65
			cfg.max_lateral_force = 13800.0
			cfg.rolling_drag = 0.70
			cfg.aero_drag = 0.30
		"sports", "convertible":
			cfg.mass_kg = 1390.0
			cfg.center_of_mass = Vector3(0.0, 0.21, 0.05)
			cfg.wheel_radius = 0.35
			cfg.suspension_rest_dist = 0.445
			cfg.spring_strength = 43500.0
			cfg.spring_damper = 5400.0
			cfg.anti_roll_strength = 16500.0
			cfg.engine_force = 6850.0
			cfg.brake_force = 21500.0
			cfg.reverse_force = 3900.0
			cfg.max_speed_kmh = 182.0
			cfg.max_reverse_kmh = 34.0
			cfg.max_steer_deg = 35.0
			cfg.high_speed_steer_factor = 0.24
			cfg.steer_response = 5.9
			cfg.front_grip = 9.4
			cfg.rear_grip = 8.9
			cfg.rear_handbrake_grip = 1.65
			cfg.max_lateral_force = 12400.0
			cfg.rolling_drag = 0.74
			cfg.aero_drag = 0.32
		"muscle":
			cfg.mass_kg = 1520.0
			cfg.center_of_mass = Vector3(0.0, 0.22, 0.06)
			cfg.wheel_radius = 0.35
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
		"luxury":
			cfg.mass_kg = 1620.0
			cfg.center_of_mass = Vector3(0.0, 0.24, 0.04)
			cfg.wheel_radius = 0.38
			cfg.suspension_rest_dist = 0.475
			cfg.spring_strength = 45000.0
			cfg.spring_damper = 5600.0
			cfg.anti_roll_strength = 16000.0
			cfg.engine_force = 6400.0
			cfg.brake_force = 21000.0
			cfg.reverse_force = 3800.0
			cfg.max_speed_kmh = 168.0
			cfg.max_reverse_kmh = 32.0
			cfg.max_steer_deg = 35.0
			cfg.high_speed_steer_factor = 0.24
			cfg.steer_response = 5.4
			cfg.front_grip = 9.0
			cfg.rear_grip = 8.8
			cfg.rear_handbrake_grip = 1.85
			cfg.max_lateral_force = 12200.0
			cfg.rolling_drag = 0.78
			cfg.aero_drag = 0.34
		"suv", "pickup":
			cfg.mass_kg = 1950.0
			cfg.center_of_mass = Vector3(0.0, 0.28, 0.04)
			cfg.wheel_radius = 0.40
			cfg.suspension_rest_dist = 0.50
			cfg.spring_strength = 54000.0
			cfg.spring_damper = 6800.0
			cfg.anti_roll_strength = 20500.0
			cfg.engine_force = 7400.0
			cfg.brake_force = 23500.0
			cfg.reverse_force = 4500.0
			cfg.max_speed_kmh = 146.0
			cfg.max_reverse_kmh = 30.0
			cfg.max_steer_deg = 34.0
			cfg.high_speed_steer_factor = 0.22
			cfg.steer_response = 5.0
			cfg.front_grip = 8.6
			cfg.rear_grip = 8.4
			cfg.rear_handbrake_grip = 1.95
			cfg.max_lateral_force = 13500.0
			cfg.rolling_drag = 0.88
			cfg.aero_drag = 0.42
		"emergency":
			var is_fire: bool = archetype == "fire_engine"
			cfg.mass_kg = 3200.0 if is_fire else (2100.0 if archetype == "ambulance" else 1460.0)
			cfg.center_of_mass = Vector3(0.0, 0.26 if is_fire else 0.23, 0.04)
			cfg.wheel_radius = 0.42 if is_fire else 0.35
			cfg.suspension_rest_dist = 0.52 if is_fire else 0.45
			cfg.spring_strength = 84000.0 if is_fire else 46000.0
			cfg.spring_damper = 10200.0 if is_fire else 5600.0
			cfg.anti_roll_strength = 32000.0 if is_fire else 16500.0
			cfg.engine_force = 11200.0 if is_fire else 6650.0
			cfg.brake_force = 34000.0 if is_fire else 21800.0
			cfg.reverse_force = 5500.0 if is_fire else 4000.0
			cfg.max_speed_kmh = 112.0 if is_fire else (138.0 if archetype == "ambulance" else 168.0)
			cfg.max_reverse_kmh = 26.0 if is_fire else 34.0
			cfg.max_steer_deg = 32.0 if is_fire else 36.0
			cfg.high_speed_steer_factor = 0.24
			cfg.steer_response = 4.6 if is_fire else 5.8
			cfg.front_grip = 8.8
			cfg.rear_grip = 8.6
			cfg.rear_handbrake_grip = 1.90
			cfg.max_lateral_force = 18000.0 if is_fire else 12400.0
			cfg.rolling_drag = 0.90 if is_fire else 0.78
			cfg.aero_drag = 0.46 if is_fire else 0.34
		"van", "bus", "truck":
			var heavy: bool = (cat == "truck" or cat == "bus")
			cfg.mass_kg = 2950.0 if heavy else 2050.0
			cfg.center_of_mass = Vector3(0.0, 0.28, 0.02)
			cfg.wheel_radius = 0.42 if heavy else 0.37
			cfg.suspension_rest_dist = 0.52 if heavy else 0.47
			cfg.spring_strength = 78000.0 if heavy else 56000.0
			cfg.spring_damper = 9600.0 if heavy else 6900.0
			cfg.anti_roll_strength = 30000.0 if heavy else 21000.0
			cfg.engine_force = 9800.0 if heavy else 6800.0
			cfg.brake_force = 32000.0 if heavy else 23000.0
			cfg.reverse_force = 5200.0 if heavy else 4000.0
			cfg.max_speed_kmh = 104.0 if heavy else 126.0
			cfg.max_reverse_kmh = 24.0
			cfg.max_steer_deg = 32.0 if heavy else 34.0
			cfg.high_speed_steer_factor = 0.22
			cfg.steer_response = 4.5 if heavy else 5.0
			cfg.front_grip = 8.4
			cfg.rear_grip = 8.3
			cfg.rear_handbrake_grip = 2.0
			cfg.max_lateral_force = 17500.0 if heavy else 13500.0
			cfg.rolling_drag = 0.94 if heavy else 0.88
			cfg.aero_drag = 0.50 if heavy else 0.44
		"taxi":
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
			# Economy / Sedan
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
	return cfg
