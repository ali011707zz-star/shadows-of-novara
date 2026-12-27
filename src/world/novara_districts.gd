class_name NovaraDistricts
extends RefCounted
## Populates the outer districts of the expanded 720m x 720m City of Novara (7 districts total):
## 1. Old Town & Salim's Garage (Center, built by NovaraBuilder)
## 2. North Downtown Financial Skyline (22m-52m glass/concrete towers)
## 3. West Mediterranean Residential Quarter (apartments, awnings & courtyards)
## 4. East Grand Novara Central Park (lush lawns, hexagonal promenades & groves)
## 5. South Industrial Freight Yard (warehouses, containers & twin stunt ramps)
## 6. Far South Mediterranean Marina & Seafront Corniche (z in [+180..+345])
## 7. Outer Ring Suburbs, Grand Novara Stadium (NW) & Highway Boulevard Districts.

static func build_all(b: NovaraBuilder) -> void:
	_build_downtown_north(b)
	_build_residential_west(b)
	_build_central_park_east(b)
	_build_industrial_south(b)
	_build_seafront_marina_far_south(b)
	_build_outer_ring_districts(b)

static func _build_downtown_north(b: NovaraBuilder) -> void:
	var towers: Array = [
		[Vector3(-135.0, 14.0, -104.0), Vector3(22.0, 28.0, 20.0), "wall_concrete", false],
		[Vector3(-104.0, 19.0, -138.0), Vector3(24.0, 38.0, 22.0), "wall_concrete", true],
		[Vector3(-138.0, 11.0, -142.0), Vector3(18.0, 22.0, 18.0), "wall_beige", false],
		[Vector3(-42.0, 22.0, -106.0), Vector3(22.0, 44.0, 22.0), "wall_concrete", true],
		[Vector3(-18.0, 14.5, -140.0), Vector3(20.0, 29.0, 20.0), "wall_plaster", false],
		[Vector3(24.0, 25.0, -110.0), Vector3(24.0, 50.0, 24.0), "wall_concrete", true],
		[Vector3(46.0, 15.0, -142.0), Vector3(19.0, 30.0, 19.0), "wall_brick", false],
		[Vector3(105.0, 18.0, -106.0), Vector3(22.0, 36.0, 22.0), "wall_concrete", true],
		[Vector3(138.0, 13.0, -138.0), Vector3(20.0, 26.0, 20.0), "wall_beige", false],
		[Vector3(102.0, 11.0, -144.0), Vector3(18.0, 22.0, 18.0), "wall_plaster", false],
	]
	for t: Array in towers:
		b.add_skyscraper(t[0] as Vector3, t[1] as Vector3, String(t[2]), bool(t[3]))
	b.add_box_public(Vector3(-4.0, 0.13, -104.0), Vector3(18.0, 0.03, 18.0), "plaza", 4.0)

static func _build_residential_west(b: NovaraBuilder) -> void:
	var blocks: Array = [
		[Vector3(-102.0, 6.5, -46.0), Vector3(18.0, 13.0, 14.0), "wall_beige", "awning_green"],
		[Vector3(-138.0, 7.5, -44.0), Vector3(18.0, 15.0, 16.0), "wall_plaster", "awning_red"],
		[Vector3(-104.0, 5.5, -20.0), Vector3(16.0, 11.0, 14.0), "wall_brick", "awning_green"],
		[Vector3(-140.0, 6.5, -18.0), Vector3(17.0, 13.0, 14.0), "wall_beige", ""],
		[Vector3(-102.0, 6.0, 22.0), Vector3(17.0, 12.0, 14.0), "wall_plaster", "awning_red"],
		[Vector3(-138.0, 7.5, 22.0), Vector3(18.0, 15.0, 15.0), "wall_beige", "awning_green"],
		[Vector3(-104.0, 5.5, 48.0), Vector3(16.0, 11.0, 13.0), "wall_brick", ""],
		[Vector3(-140.0, 6.5, 48.0), Vector3(17.0, 13.0, 14.0), "wall_plaster", "awning_red"],
	]
	for sp: Array in blocks:
		b.add_building_public(sp[0] as Vector3, sp[1] as Vector3, String(sp[2]), String(sp[3]))
	b.add_box_public(Vector3(-120.0, 0.13, -32.0), Vector3(14.0, 0.03, 14.0), "grass", 6.0)
	b.add_box_public(Vector3(-120.0, 0.13, 34.0), Vector3(14.0, 0.03, 14.0), "grass", 6.0)

static func _build_central_park_east(b: NovaraBuilder) -> void:
	b.add_box_public(Vector3(120.0, 0.13, -35.0), Vector3(72.0, 0.03, 46.0), "grass", 7.0)
	b.add_box_public(Vector3(120.0, 0.13, 35.0), Vector3(72.0, 0.03, 46.0), "grass", 7.0)
	b.add_box_public(Vector3(120.0, 0.145, -35.0), Vector3(70.0, 0.02, 5.4), "plaza", 4.0)
	b.add_box_public(Vector3(120.0, 0.145, -35.0), Vector3(5.4, 0.02, 44.0), "plaza", 4.0)
	b.add_box_public(Vector3(120.0, 0.15, -35.0), Vector3(18.0, 0.02, 18.0), "plaza", 4.0)
	b.add_box_public(Vector3(120.0, 0.145, 35.0), Vector3(70.0, 0.02, 5.4), "plaza", 4.0)
	b.add_box_public(Vector3(120.0, 0.145, 35.0), Vector3(5.4, 0.02, 44.0), "plaza", 4.0)
	b.add_building_public(Vector3(148.0, 3.6, -46.0), Vector3(12.0, 7.2, 10.0), "wall_beige", "awning_green")
	b.add_building_public(Vector3(148.0, 3.6, 46.0), Vector3(12.0, 7.2, 10.0), "wall_plaster", "awning_red")

static func _build_industrial_south(b: NovaraBuilder) -> void:
	var warehouses: Array = [
		[Vector3(-124.0, 5.2, 112.0), Vector3(32.0, 10.4, 22.0), "wall_concrete"],
		[Vector3(-126.0, 4.6, 144.0), Vector3(26.0, 9.2, 16.0), "metal"],
		[Vector3(-38.0, 5.5, 138.0), Vector3(28.0, 11.0, 20.0), "wall_brick"],
		[Vector3(38.0, 5.2, 138.0), Vector3(26.0, 10.4, 18.0), "wall_concrete"],
		[Vector3(124.0, 5.8, 114.0), Vector3(30.0, 11.6, 22.0), "metal"],
	]
	for w: Array in warehouses:
		var ctr: Vector3 = w[0] as Vector3
		var sz: Vector3 = w[1] as Vector3
		b.add_box_public(ctr, sz, String(w[2]), 5.0, true)
		b.add_box_public(Vector3(ctr.x, ctr.y + sz.y * 0.5 + 0.25, ctr.z), Vector3(sz.x + 0.6, 0.5, sz.z + 0.6), "roof", 5.0)
		b.add_box_public(Vector3(ctr.x, 2.2, ctr.z - sz.z * 0.5 - 0.08), Vector3(8.5, 4.2, 0.16), "frame", 2.5)
	var containers: Array = [
		[Vector3(-102.0, 1.4, 92.0), Vector3(7.2, 2.8, 2.6), "awning_red"],
		[Vector3(-102.0, 1.4, 96.0), Vector3(7.2, 2.8, 2.6), "awning_green"],
		[Vector3(106.0, 1.4, 142.0), Vector3(7.2, 2.8, 2.6), "awning_red"],
		[Vector3(116.0, 1.4, 142.0), Vector3(7.2, 2.8, 2.6), "metal"],
		[Vector3(111.0, 4.2, 142.0), Vector3(7.2, 2.8, 2.6), "awning_green"],
	]
	for c: Array in containers:
		b.add_box_public(c[0] as Vector3, c[1] as Vector3, String(c[2]), 3.0, true)
	b.spawn_ramp_public(Vector3(-34.0, 0.13, 104.0), 0.0, 7.6, 2.8, 13.0)
	b.spawn_ramp_public(Vector3(34.0, 0.13, 104.0), 180.0, 7.6, 2.8, 13.0)

static func _build_seafront_marina_far_south(b: NovaraBuilder) -> void:
	# Calm Mediterranean Sea Corniche & Waterfront Boardwalk along z in [+290..+354]
	b.add_box_public(Vector3(0.0, 0.04, 326.0), Vector3(680.0, 0.08, 66.0), "water", 14.0, false)
	b.add_box_public(Vector3(0.0, 0.14, 289.0), Vector3(680.0, 0.24, 9.0), "plaza", 4.5, true)
	# Waterfront beach cafes, yacht club & coastal villas along z in [+190..+262]
	var coastal: Array = [
		[Vector3(-225.0, 4.5, 224.0), Vector3(22.0, 9.0, 16.0), "wall_plaster", "awning_green"],
		[Vector3(-120.0, 5.5, 226.0), Vector3(24.0, 11.0, 16.0), "wall_beige", "awning_red"],
		[Vector3(-35.0, 4.2, 228.0), Vector3(20.0, 8.4, 14.0), "wall_plaster", "awning_green"],
		[Vector3(35.0, 4.2, 228.0), Vector3(20.0, 8.4, 14.0), "wall_beige", "awning_red"],
		[Vector3(122.0, 5.8, 226.0), Vector3(24.0, 11.6, 16.0), "wall_plaster", "awning_green"],
		[Vector3(225.0, 4.8, 224.0), Vector3(22.0, 9.6, 16.0), "wall_beige", "awning_red"],
	]
	for cb: Array in coastal:
		b.add_building_public(cb[0] as Vector3, cb[1] as Vector3, String(cb[2]), String(cb[3]))
	# Marina piers stretching into the Mediterranean sea
	for px: float in [-140.0, 0.0, 140.0]:
		b.add_box_public(Vector3(px, 0.24, 308.0), Vector3(8.0, 0.30, 32.0), "sidewalk", 4.5, true)

static func _build_outer_ring_districts(b: NovaraBuilder) -> void:
	# 1. Novara Grand Sports Stadium (North-West sector x=-225, z=-225)
	b.add_box_public(Vector3(-225.0, 0.14, -225.0), Vector3(62.0, 0.04, 44.0), "grass", 8.0)
	b.add_box_public(Vector3(-225.0, 7.0, -252.0), Vector3(68.0, 14.0, 10.0), "wall_concrete", 5.0, true)
	b.add_box_public(Vector3(-225.0, 7.0, -198.0), Vector3(68.0, 14.0, 10.0), "wall_concrete", 5.0, true)
	b.add_box_public(Vector3(-262.0, 6.0, -225.0), Vector3(10.0, 12.0, 50.0), "wall_concrete", 5.0, true)
	b.add_box_public(Vector3(-188.0, 6.0, -225.0), Vector3(10.0, 12.0, 50.0), "wall_concrete", 5.0, true)
	b.add_box_public(Vector3(-225.0, 14.5, -252.0), Vector3(70.0, 1.0, 14.0), "metal", 4.0)
	b.add_box_public(Vector3(-225.0, 14.5, -198.0), Vector3(70.0, 1.0, 14.0), "metal", 4.0)

	# 2. North Uptown Skyline Expansion (z in [-265..-190])
	var uptown: Array = [
		[Vector3(-120.0, 16.0, -226.0), Vector3(24.0, 32.0, 22.0), "wall_concrete", true],
		[Vector3(-35.0, 20.0, -228.0), Vector3(24.0, 40.0, 24.0), "wall_concrete", true],
		[Vector3(35.0, 17.0, -228.0), Vector3(22.0, 34.0, 22.0), "wall_beige", false],
		[Vector3(122.0, 14.0, -226.0), Vector3(22.0, 28.0, 20.0), "wall_plaster", false],
		[Vector3(225.0, 15.0, -224.0), Vector3(24.0, 30.0, 22.0), "wall_concrete", true],
	]
	for u: Array in uptown:
		b.add_skyscraper(u[0] as Vector3, u[1] as Vector3, String(u[2]), bool(u[3]))

	# 3. Far West Suburban Villas & Orchards (x in [-265..-190], z in [-150..+150])
	var west_villas: Array = [
		[Vector3(-225.0, 4.5, -120.0), Vector3(20.0, 9.0, 16.0), "wall_beige", "awning_green"],
		[Vector3(-225.0, 5.0, -35.0), Vector3(20.0, 10.0, 16.0), "wall_plaster", "awning_red"],
		[Vector3(-225.0, 4.5, 35.0), Vector3(20.0, 9.0, 16.0), "wall_brick", "awning_green"],
		[Vector3(-225.0, 5.2, 120.0), Vector3(22.0, 10.4, 18.0), "wall_beige", ""],
	]
	for wv: Array in west_villas:
		b.add_building_public(wv[0] as Vector3, wv[1] as Vector3, String(wv[2]), String(wv[3]))

	# 4. Far East Parkland Estates & Tech Campus (x in [+190..+265], z in [-150..+150])
	var east_campus: Array = [
		[Vector3(225.0, 11.0, -120.0), Vector3(24.0, 22.0, 20.0), "wall_concrete", false],
		[Vector3(225.0, 8.0, -35.0), Vector3(22.0, 16.0, 18.0), "wall_plaster", false],
		[Vector3(225.0, 8.0, 35.0), Vector3(22.0, 16.0, 18.0), "wall_beige", false],
		[Vector3(225.0, 9.5, 120.0), Vector3(26.0, 19.0, 20.0), "wall_concrete", true],
	]
	for ec: Array in east_campus:
		b.add_skyscraper(ec[0] as Vector3, ec[1] as Vector3, String(ec[2]), bool(ec[3]))
	# Lush outer parkland lawns around East Campus & West Villas
	b.add_box_public(Vector3(225.0, 0.13, 0.0), Vector3(64.0, 0.03, 96.0), "grass", 8.0)
	b.add_box_public(Vector3(-225.0, 0.13, 0.0), Vector3(64.0, 0.03, 96.0), "grass", 8.0)
