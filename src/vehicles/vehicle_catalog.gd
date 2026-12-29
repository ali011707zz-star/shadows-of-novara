class_name VehicleCatalog
extends RefCounted
## Complete 35-vehicle CC BY 4.0 catalog for Shadows of Novara covering all 14 urban categories:
## Economy/Hatchback, Luxury Sedan, Sports, Supercar, Convertibles/Open-Roof, SUV, Pickup,
## Muscle, Taxi, Police, Ambulance, Fire Engine, Commercial Trucks, Vans & Buses,
## plus 12 ultra-lightweight low-poly LOD proxy models (~99 KB each) for distant traffic!

const V_BASE: String = "res://src/assets/cc_by/vinish_vehicles/"
const M_BASE: String = "res://src/assets/cc_by/mega_vehicles/"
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
	# v0.13.0 Mega-World Supercars & Street Racers (CC BY 4.0)
	"supercar_aqua":        M_BASE + "supercar_aqua.glb",
	"supercar_red":         M_BASE + "supercar_red.glb",
	"supercar_orange":      M_BASE + "supercar_orange.glb",
	"supercar_pearl":       M_BASE + "supercar_pearl.glb",
	"street_drag_black":    M_BASE + "street_drag_black.glb",
	"street_hotrod_purple": M_BASE + "street_hotrod_purple.glb",
	# v0.13.0 Motorcycles (including Police Patrol Bike!)
	"moto_sport":           M_BASE + "moto_sport.glb",
	"moto_police":          M_BASE + "moto_police.glb",
	"moto_dirt":            M_BASE + "moto_dirt.glb",
	"moto_chopper":         M_BASE + "moto_chopper.glb",
	"moto_scooter":         M_BASE + "moto_scooter.glb",
	# v0.13.0 SWAT & Tactical Police 4-5 Star Pursuit Fleet
	"swat_tactical_4x4":    M_BASE + "swat_tactical_4x4.glb",
	"swat_heavy_8x8":       M_BASE + "swat_heavy_8x8.glb",
	"swat_buggy":           M_BASE + "swat_buggy.glb",
	"swat_troop_6x6":       M_BASE + "swat_troop_6x6.glb",
	# v0.13.0 Drivable Boats & Jet Skis (Ocean & Marina!)
	"boat_yacht":           M_BASE + "boat_yacht.glb",
	"boat_rescue":          M_BASE + "boat_rescue.glb",
	"boat_jetski":          M_BASE + "boat_jetski.glb",
	"boat_racer":           M_BASE + "boat_racer.glb",
	# v0.13.0 Flyable Helicopters & Aircraft (Airport & Helipad!)
	"air_police_heli":      M_BASE + "air_police_heli.glb",
	"air_turbine_heli":     M_BASE + "air_turbine_heli.glb",
	"air_business_jet":     M_BASE + "air_business_jet.glb",
	"air_fighter_jet":      M_BASE + "air_fighter_jet.glb",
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
	"supercar_aqua":        "قيادة سوبركار أكوا",
	"supercar_red":         "قيادة السوبركار الحمراء",
	"supercar_orange":      "قيادة سوبركار الحلبات",
	"supercar_pearl":       "قيادة السوبركار الكهربائية",
	"street_drag_black":    "قيادة كوبيه الدراج السوداء",
	"street_hotrod_purple": "قيادة الهوت رود الرياضية",
	"moto_sport":           "قيادة دراجة السباق",
	"moto_police":          "قيادة دراجة الشرطة",
	"moto_dirt":            "قيادة الدراجة الصحراوية",
	"moto_chopper":         "قيادة دراجة التشوپر",
	"moto_scooter":         "قيادة سكوتر المدينة",
	"swat_tactical_4x4":    "قيادة مدرعة SWAT التكتيكية",
	"swat_heavy_8x8":       "قيادة شاحنة SWAT الثقيلة 8×8",
	"swat_buggy":           "قيادة باغي الصحراء العسكري",
	"swat_troop_6x6":       "قيادة ناقلة SWAT السداسية",
	"boat_yacht":           "قيادة اليخت الفاخر",
	"boat_rescue":          "قيادة قارب خفر السواحل",
	"boat_jetski":          "قيادة الجت سكي السريع",
	"boat_racer":           "قيادة قارب السباق البحري",
	"air_police_heli":      "قيادة مروحية الشرطة والإنقاذ",
	"air_turbine_heli":     "قيادة المروحية السريعة",
	"air_business_jet":     "قيادة الطائرة الخاصة",
	"air_fighter_jet":      "قيادة الطائرة المقاتلة النفاثة",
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
	"supercar_aqua": "supercar", "supercar_red": "supercar", "supercar_orange": "supercar", "supercar_pearl": "supercar",
	"street_drag_black": "muscle", "street_hotrod_purple": "muscle",
	"moto_sport": "motorcycle", "moto_police": "motorcycle", "moto_dirt": "motorcycle", "moto_chopper": "motorcycle", "moto_scooter": "motorcycle",
	"swat_tactical_4x4": "swat", "swat_heavy_8x8": "swat", "swat_buggy": "swat", "swat_troop_6x6": "swat",
	"boat_yacht": "boat", "boat_rescue": "boat", "boat_jetski": "boat", "boat_racer": "boat",
	"air_police_heli": "aircraft", "air_turbine_heli": "aircraft", "air_business_jet": "aircraft", "air_fighter_jet": "aircraft",
}

const DISTRICT_POOLS: Dictionary = {
	"downtown":    ["luxury_saloon", "supercar", "grand_tourer", "luxury_suv", "taxi", "police", "vip_van", "electric_roadster", "hatch"],
	"commercial":  ["taxi", "sedan", "hot_hatchback", "food_truck", "box_truck", "luxury_convertible", "vip_van", "ambulance", "hatch"],
	"residential": ["hatch", "sedan", "retro_city", "hot_hatchback", "luxury_suv", "school_bus", "camper_van", "taxi", "crew_pickup"],
	"industrial":  ["box_truck", "dump_truck", "tow_truck", "show_semi", "crew_pickup", "desert_pickup", "fire_engine", "boxy_offroader"],
	"marina":      ["luxury_convertible", "beach_speedster", "riviera_speedster", "sports_roadster", "sixties_gt", "seventies_conv", "grand_fin_conv", "fifties_roadster"],
	"parkland":    ["camper_van", "luxury_suv", "electric_roadster", "retro_city", "food_truck", "taxi", "sedan"],
	"suburbs":     ["luxury_suv", "crew_pickup", "sedan", "retro_city", "boxy_offroader", "school_bus", "hatch"],
	"highway":     ["supercar", "grand_tourer", "muscle", "track_barchetta", "police", "show_semi", "desert_pickup", "luxury_saloon", "supercar_aqua", "supercar_red"],
	"beach_riviera": ["luxury_convertible", "beach_speedster", "riviera_speedster", "supercar_aqua", "moto_scooter", "moto_sport", "sports_roadster", "camper_van"],
	"airport":       ["luxury_saloon", "vip_van", "taxi", "supercar_pearl", "police", "box_truck"],
	"drift_harbor":  ["street_drag_black", "street_hotrod_purple", "muscle", "supercar_orange", "moto_sport", "tow_truck"],
	"race_circuit":  ["supercar_orange", "supercar_red", "supercar_aqua", "supercar_pearl", "track_barchetta", "supercar"],
	"stunt_park":    ["moto_dirt", "moto_sport", "swat_buggy", "desert_pickup", "street_hotrod_purple", "muscle"],
	"desert_city":   ["desert_pickup", "boxy_offroader", "swat_buggy", "moto_dirt", "luxury_suv", "camper_van"],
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
	return VehicleSeatProfiles.should_show_driver(archetype)

static func is_emergency(archetype: String) -> bool:
	return archetype == "police" or archetype == "ambulance" or archetype == "fire_engine" or archetype == "moto_police" or archetype == "air_police_heli" or get_category(archetype) == "swat"

static func get_vehicle_class(archetype: String) -> String:
	var cat: String = get_category(archetype)
	if cat in ["motorcycle", "boat", "aircraft", "swat"]:
		return cat
	return "car"

static func is_jet_aircraft(archetype: String) -> bool:
	return archetype == "air_business_jet" or archetype == "air_fighter_jet"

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
		VehicleTuningOverrides.apply(archetype, cfg)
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
			cfg.engine_force = 9100.0
			cfg.brake_force = 27500.0
			cfg.reverse_force = 4500.0
			cfg.max_speed_kmh = 228.0
			cfg.max_reverse_kmh = 36.0
			cfg.max_steer_deg = 34.0
			cfg.high_speed_steer_factor = 0.22
			cfg.steer_response = 6.9
			cfg.front_grip = 11.2
			cfg.rear_grip = 10.6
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
			cfg.engine_force = 7600.0
			cfg.brake_force = 20500.0
			cfg.reverse_force = 4200.0
			cfg.max_speed_kmh = 180.0
			cfg.max_reverse_kmh = 34.0
			cfg.max_steer_deg = 35.0
			cfg.high_speed_steer_factor = 0.24
			cfg.steer_response = 5.6
			cfg.front_grip = 8.9
			cfg.rear_grip = 6.9
			cfg.rear_handbrake_grip = 1.35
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
		"motorcycle":
			cfg.mass_kg = 540.0
			cfg.center_of_mass = Vector3(0.0, 0.22, 0.02)
			cfg.wheel_radius = 0.34
			cfg.suspension_rest_dist = 0.44
			cfg.spring_strength = 18500.0
			cfg.spring_damper = 2400.0
			cfg.anti_roll_strength = 9500.0
			cfg.engine_force = 3450.0 if archetype != "moto_scooter" else 2200.0
			cfg.brake_force = 11500.0
			cfg.reverse_force = 1400.0
			cfg.max_speed_kmh = 192.0 if archetype in ["moto_sport", "moto_police"] else (156.0 if archetype == "moto_dirt" else 128.0)
			cfg.max_reverse_kmh = 18.0
			cfg.max_steer_deg = 38.0
			cfg.high_speed_steer_factor = 0.26
			cfg.steer_response = 6.8
			cfg.front_grip = 9.4
			cfg.rear_grip = 9.0
			cfg.rear_handbrake_grip = 2.0
			cfg.max_lateral_force = 6800.0
			cfg.rolling_drag = 0.72
			cfg.aero_drag = 0.28
		"swat":
			var heavy_swat: bool = archetype in ["swat_heavy_8x8", "swat_troop_6x6"]
			cfg.mass_kg = 3100.0 if heavy_swat else 1950.0
			cfg.center_of_mass = Vector3(0.0, 0.24, 0.04)
			cfg.wheel_radius = 0.44 if heavy_swat else 0.38
			cfg.suspension_rest_dist = 0.54 if heavy_swat else 0.48
			cfg.spring_strength = 86000.0 if heavy_swat else 58000.0
			cfg.spring_damper = 10400.0 if heavy_swat else 7200.0
			cfg.anti_roll_strength = 34000.0 if heavy_swat else 22000.0
			cfg.engine_force = 12800.0 if heavy_swat else 8600.0
			cfg.brake_force = 36000.0 if heavy_swat else 25500.0
			cfg.reverse_force = 6000.0
			cfg.max_speed_kmh = 136.0 if heavy_swat else 166.0
			cfg.max_reverse_kmh = 30.0
			cfg.max_steer_deg = 33.0
			cfg.high_speed_steer_factor = 0.24
			cfg.steer_response = 5.2
			cfg.front_grip = 9.0
			cfg.rear_grip = 8.8
			cfg.rear_handbrake_grip = 2.0
			cfg.max_lateral_force = 19500.0
			cfg.rolling_drag = 0.86
			cfg.aero_drag = 0.42
		"boat":
			cfg.mass_kg = 2400.0 if archetype == "boat_yacht" else (620.0 if archetype == "boat_jetski" else 1350.0)
			cfg.max_speed_kmh = 138.0 if archetype in ["boat_racer", "boat_jetski"] else 92.0
		"aircraft":
			cfg.mass_kg = 2600.0 if is_jet_aircraft(archetype) else 1850.0
			cfg.max_speed_kmh = 265.0 if archetype == "air_fighter_jet" else (210.0 if archetype == "air_business_jet" else 165.0)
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
		"economy":
			cfg.mass_kg = 1160.0
			cfg.center_of_mass = Vector3(0.0, 0.25, 0.05)
			cfg.wheel_radius = 0.33
			cfg.suspension_rest_dist = 0.44
			cfg.spring_strength = 35000.0
			cfg.spring_damper = 4400.0
			cfg.anti_roll_strength = 12200.0
			cfg.engine_force = 3950.0
			cfg.brake_force = 15800.0
			cfg.reverse_force = 2900.0
			cfg.max_speed_kmh = 122.0
			cfg.max_reverse_kmh = 26.0
			cfg.max_steer_deg = 37.0
			cfg.high_speed_steer_factor = 0.25
			cfg.steer_response = 5.7
			cfg.front_grip = 8.2
			cfg.rear_grip = 8.0
			cfg.rear_handbrake_grip = 1.90
			cfg.max_lateral_force = 9600.0
			cfg.rolling_drag = 0.86
			cfg.aero_drag = 0.40
		_:
			# Sedan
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
	VehicleTuningOverrides.apply(archetype, cfg)
	return cfg
