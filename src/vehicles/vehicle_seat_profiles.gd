class_name VehicleSeatProfiles
extends RefCounted
## Per-Model & Per-Category Calibrated Driver Seat, Motorcycle Rider & Camera Profiles (v0.16.0).
## Ensures:
## 1. Every motorcycle shows the player seated cleanly on the saddle with hands on handlebars & lean synced.
## 2. Every car/SUV/pickup/truck/bus/police/ambulance has calibrated seat height, scale & roof clearance
##    so the driver's head NEVER clips through the roof or sinks below the dashboard (no hiding driver!).
## 3. Salim's starter "hatch" preserves exact smoke-test calibrated seat (-0.36, 0.17, 0.04) & steering rim!

const SEATED_SKULL_HEIGHT_M: float = 1.24 # Measured Rocketbox pelvis-to-skull-top in "driving" pose

static func get_profile(archetype: String) -> Dictionary:
	# 1. Exact Starter Fastback ("hatch") — preserves 100% calibrated smoke-test seat & steering-wheel alignment!
	if archetype == "hatch":
		return _make("cabin", true, Vector3(-0.36, 0.17, 0.04), Vector3.ZERO, 1.0, 1.63, Vector3(-0.36, 1.04, -0.35), 1.72, 6.1, 1.26, 0.04, "car_drive", 0.0)

	# 2. Dedicated Motorcycle Rider Profiles (ALL ALWAYS VISIBLE, pelvis on saddle, lean_sync = 1.0!)
	match archetype:
		"moto_sport":
			return _make("motorcycle", true, Vector3(0.0, 0.36, 0.14), Vector3(-20.0, 0.0, 0.0), 0.98, 0.0, Vector3(0.0, 0.94, -0.38), 1.44, 4.15, 0.86, 0.10, "moto_sport", 1.0)
		"moto_police":
			return _make("motorcycle", true, Vector3(0.0, 0.40, 0.12), Vector3(-10.0, 0.0, 0.0), 0.98, 0.0, Vector3(0.0, 1.02, -0.34), 1.50, 4.30, 0.88, 0.10, "moto_police", 1.0)
		"moto_dirt":
			return _make("motorcycle", true, Vector3(0.0, 0.44, 0.10), Vector3(-8.0, 0.0, 0.0), 0.98, 0.0, Vector3(0.0, 1.08, -0.36), 1.48, 4.25, 0.86, 0.10, "moto_dirt", 1.0)
		"moto_chopper":
			return _make("motorcycle", true, Vector3(0.0, 0.30, 0.22), Vector3(7.0, 0.0, 0.0), 0.98, 0.0, Vector3(0.0, 1.02, -0.28), 1.44, 4.35, 0.88, 0.16, "moto_chopper", 1.0)
		"moto_scooter":
			return _make("motorcycle", true, Vector3(0.0, 0.32, 0.14), Vector3(-3.0, 0.0, 0.0), 0.97, 0.0, Vector3(0.0, 0.94, -0.34), 1.42, 4.05, 0.82, 0.12, "moto_scooter", 1.0)

	# 3. Specific Per-Model Calibrations (low-roof supercars, open jet skis, tall buses/trucks/ambulances)
	match archetype:
		"sedan":
			return _make("cabin", true, Vector3(-0.36, 0.18, 0.05), Vector3.ZERO, 0.98, 1.58, Vector3(-0.36, 1.02, -0.34), 1.72, 6.1, 1.26, 0.05, "car_drive", 0.0)
		"supercar", "supercar_red", "supercar_pearl", "track_barchetta":
			return _make("cabin", true, Vector3(-0.36, 0.06, 0.10), Vector3(6.0, 0.0, 0.0), 0.88, 1.32, Vector3(-0.36, 0.86, -0.30), 1.52, 5.75, 1.30, 0.08, "car_drive", 0.0)
		"supercar_aqua", "supercar_orange":
			return _make("cabin", true, Vector3(-0.35, 0.04, 0.12), Vector3(7.0, 0.0, 0.0), 0.84, 1.26, Vector3(-0.35, 0.82, -0.28), 1.50, 5.70, 1.30, 0.10, "car_drive", 0.0)
		"police":
			return _make("cabin", true, Vector3(-0.38, 0.22, 0.02), Vector3.ZERO, 0.98, 1.78, Vector3(-0.38, 1.06, -0.36), 1.80, 6.25, 1.30, 0.02, "car_drive", 0.0)
		"taxi":
			return _make("cabin", true, Vector3(-0.37, 0.20, 0.04), Vector3.ZERO, 0.98, 1.66, Vector3(-0.37, 1.04, -0.35), 1.76, 6.15, 1.28, 0.04, "car_drive", 0.0)
		"ambulance":
			return _make("cabin", true, Vector3(-0.46, 0.56, -0.95), Vector3.ZERO, 0.98, 2.38, Vector3(-0.46, 1.38, -1.32), 2.35, 7.20, 1.44, -0.95, "car_drive", 0.0)
		"fire_engine":
			return _make("cabin", true, Vector3(-0.56, 0.78, -1.55), Vector3.ZERO, 0.98, 2.68, Vector3(-0.56, 1.62, -1.92), 2.75, 8.40, 1.62, -1.55, "car_drive", 0.0)
		"school_bus":
			return _make("cabin", true, Vector3(-0.62, 0.82, -2.10), Vector3.ZERO, 0.98, 2.86, Vector3(-0.62, 1.66, -2.48), 2.85, 9.20, 1.72, -2.10, "car_drive", 0.0)
		"box_truck", "tow_truck", "dump_truck", "show_semi":
			return _make("cabin", true, Vector3(-0.56, 0.76, -1.35), Vector3.ZERO, 0.98, 2.65, Vector3(-0.56, 1.60, -1.72), 2.72, 8.30, 1.60, -1.35, "car_drive", 0.0)
		"luxury_suv", "boxy_offroader":
			return _make("cabin", true, Vector3(-0.42, 0.40, 0.02), Vector3.ZERO, 0.98, 1.92, Vector3(-0.42, 1.24, -0.36), 2.02, 6.55, 1.40, 0.02, "car_drive", 0.0)
		"crew_pickup", "desert_pickup":
			return _make("cabin", true, Vector3(-0.42, 0.42, -0.18), Vector3.ZERO, 0.98, 1.94, Vector3(-0.42, 1.26, -0.56), 2.08, 6.75, 1.42, -0.18, "car_drive", 0.0)
		"boat_jetski":
			return _make("open_deck", true, Vector3(0.0, 0.44, 0.16), Vector3(-12.0, 0.0, 0.0), 0.98, 0.0, Vector3(0.0, 0.98, -0.32), 1.65, 5.20, 1.15, 0.16, "moto_sport", 0.65)
		"boat_yacht", "boat_rescue", "boat_racer":
			return _make("open_deck", true, Vector3(0.0, 0.62, 0.25), Vector3.ZERO, 0.98, 0.0, Vector3(0.0, 1.32, -0.25), 2.40, 8.40, 1.85, 0.25, "car_drive", 0.35)

	# 4. Category Fallbacks (covers all remaining 58 vehicles cleanly!)
	var cat: String = VehicleCatalog.get_category(archetype)
	match cat:
		"motorcycle":
			return _make("motorcycle", true, Vector3(0.0, 0.38, 0.14), Vector3(-14.0, 0.0, 0.0), 0.98, 0.0, Vector3(0.0, 0.98, -0.36), 1.46, 4.20, 0.86, 0.10, "moto_sport", 1.0)
		"convertible":
			return _make("open_deck", true, Vector3(-0.36, 0.15, 0.08), Vector3(3.0, 0.0, 0.0), 0.96, 0.0, Vector3(-0.36, 0.98, -0.32), 1.64, 5.95, 1.28, 0.08, "car_drive", 0.0)
		"sports":
			return _make("cabin", true, Vector3(-0.36, 0.12, 0.08), Vector3(4.0, 0.0, 0.0), 0.93, 1.46, Vector3(-0.36, 0.94, -0.32), 1.60, 5.90, 1.28, 0.08, "car_drive", 0.0)
		"muscle":
			return _make("cabin", true, Vector3(-0.37, 0.16, 0.08), Vector3(2.0, 0.0, 0.0), 0.95, 1.54, Vector3(-0.37, 0.98, -0.32), 1.68, 6.05, 1.30, 0.08, "car_drive", 0.0)
		"luxury":
			return _make("cabin", true, Vector3(-0.38, 0.20, 0.05), Vector3.ZERO, 0.98, 1.64, Vector3(-0.38, 1.04, -0.34), 1.74, 6.20, 1.30, 0.05, "car_drive", 0.0)
		"suv", "pickup":
			return _make("cabin", true, Vector3(-0.42, 0.40, 0.0), Vector3.ZERO, 0.98, 1.92, Vector3(-0.42, 1.24, -0.38), 2.04, 6.60, 1.40, 0.0, "car_drive", 0.0)
		"van":
			return _make("cabin", true, Vector3(-0.46, 0.54, -0.80), Vector3.ZERO, 0.98, 2.28, Vector3(-0.46, 1.36, -1.16), 2.28, 7.05, 1.44, -0.80, "car_drive", 0.0)
		"truck", "bus":
			return _make("cabin", true, Vector3(-0.56, 0.76, -1.40), Vector3.ZERO, 0.98, 2.68, Vector3(-0.56, 1.60, -1.78), 2.75, 8.40, 1.62, -1.40, "car_drive", 0.0)
		"swat":
			return _make("cabin", true, Vector3(-0.46, 0.56, -0.35), Vector3.ZERO, 0.96, 2.22, Vector3(-0.46, 1.36, -0.72), 2.35, 7.20, 1.50, -0.35, "car_drive", 0.0)
		"aircraft":
			return _make("cockpit", true, Vector3(0.0, 0.52, -0.75), Vector3.ZERO, 0.88, 2.15, Vector3(0.0, 1.18, -1.10), 3.10, 10.50, 2.20, -0.40, "car_drive", 0.25)
		_:
			return _make("cabin", true, Vector3(-0.36, 0.17, 0.04), Vector3.ZERO, 0.98, 1.60, Vector3(-0.36, 1.02, -0.35), 1.72, 6.10, 1.26, 0.04, "car_drive", 0.0)

static func should_show_driver(archetype: String) -> bool:
	return bool(get_profile(archetype).get("show_driver", true))

static func get_head_clearance(archetype: String) -> float:
	var p: Dictionary = get_profile(archetype)
	var roof_y: float = float(p["roof_y"])
	if roof_y <= 0.01:
		return 9.9 # Open-air motorcycle / convertible / boat
	var seat_y: float = (p["seat_pos"] as Vector3).y
	var rscale: float = float(p["rider_scale"])
	var seated_head_y: float = seat_y + SEATED_SKULL_HEIGHT_M * rscale
	return roof_y - seated_head_y

static func _make(
	driver_mode: String,
	show_driver: bool,
	seat_pos: Vector3,
	seat_rot_deg: Vector3,
	rider_scale: float,
	roof_y: float,
	hand_offset: Vector3,
	cam_h: float,
	cam_d: float,
	door_side_x: float,
	door_z: float,
	pose_type: String,
	lean_sync: float) -> Dictionary:
	return {
		"driver_mode": driver_mode,
		"show_driver": show_driver,
		"seat_pos": seat_pos,
		"seat_rot_deg": seat_rot_deg,
		"rider_scale": rider_scale,
		"roof_y": roof_y,
		"hand_offset": hand_offset,
		"camera_height": cam_h,
		"camera_dist": cam_d,
		"door_side_x": door_side_x,
		"door_z": door_z,
		"pose_type": pose_type,
		"lean_sync": lean_sync,
	}
