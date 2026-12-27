class_name NovaraDistricts
extends RefCounted
## Populates the 4 outer districts of the 440m x 440m City of Novara:
## - North Downtown Financial Skyline (tall glass/concrete towers 20m-46m)
## - West Mediterranean Residential Quarter (apartments, awnings & palm courtyards)
## - East Grand Novara Central Park (lush lawns, hexagonal promenade, fountains & groves)
## - South Industrial Freight Yard (warehouses, shipping containers & twin stunt ramps).


static func build_all(b: NovaraBuilder) -> void:
	_build_downtown_north(b)
	_build_residential_west(b)
	_build_central_park_east(b)
	_build_industrial_south(b)


static func _build_downtown_north(b: NovaraBuilder) -> void:
	# 4 Downtown high-rise blocks across z in [-156..-82] (North of Downtown Blvd z=-70).
	var towers: Array = [
		# [center_pos, size(w,h,d), wall_key, has_spire]
		[Vector3(-135.0, 14.0, -104.0), Vector3(22.0, 28.0, 20.0), "wall_concrete", false],
		[Vector3(-104.0, 19.0, -138.0), Vector3(24.0, 38.0, 22.0), "wall_concrete", true],
		[Vector3(-138.0, 11.0, -142.0), Vector3(18.0, 22.0, 18.0), "wall_beige", false],
		[Vector3(-42.0, 22.0, -106.0), Vector3(22.0, 44.0, 22.0), "wall_concrete", true],
		[Vector3(-18.0, 14.5, -140.0), Vector3(20.0, 29.0, 20.0), "wall_plaster", false],
		[Vector3(24.0, 24.0, -110.0), Vector3(24.0, 48.0, 24.0), "wall_concrete", true],
		[Vector3(46.0, 15.0, -142.0), Vector3(19.0, 30.0, 19.0), "wall_brick", false],
		[Vector3(105.0, 18.0, -106.0), Vector3(22.0, 36.0, 22.0), "wall_concrete", true],
		[Vector3(138.0, 13.0, -138.0), Vector3(20.0, 26.0, 20.0), "wall_beige", false],
		[Vector3(102.0, 11.0, -144.0), Vector3(18.0, 22.0, 18.0), "wall_plaster", false],
	]
	for t: Array in towers:
		var ctr: Vector3 = t[0] as Vector3
		var sz: Vector3 = t[1] as Vector3
		var wk: String = String(t[2])
		b.add_skyscraper(ctr, sz, wk, bool(t[3]))
	# Downtown Civic Plaza (between twin towers at x=0, z=-120).
	b.add_box_public(Vector3(-4.0, 0.13, -104.0), Vector3(18.0, 0.03, 18.0), "plaza", 3.2)


static func _build_residential_west(b: NovaraBuilder) -> void:
	# Warm Mediterranean apartment blocks across x in [-156..-82], z in [-56..+56].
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
	# Residential green courtyard gardens.
	b.add_box_public(Vector3(-120.0, 0.13, -32.0), Vector3(14.0, 0.03, 14.0), "grass", 4.0)
	b.add_box_public(Vector3(-120.0, 0.13, 34.0), Vector3(14.0, 0.03, 14.0), "grass", 4.0)


static func _build_central_park_east(b: NovaraBuilder) -> void:
	# Grand Novara Central Park across x in [+82..+156], z in [-56..+56].
	b.add_box_public(Vector3(120.0, 0.13, -35.0), Vector3(72.0, 0.03, 46.0), "grass", 5.0)
	b.add_box_public(Vector3(120.0, 0.13, 35.0), Vector3(72.0, 0.03, 46.0), "grass", 5.0)
	# Hexagonal paved park promenades & central fountain plaza.
	b.add_box_public(Vector3(120.0, 0.145, -35.0), Vector3(70.0, 0.02, 5.4), "plaza", 3.0)
	b.add_box_public(Vector3(120.0, 0.145, -35.0), Vector3(5.4, 0.02, 44.0), "plaza", 3.0)
	b.add_box_public(Vector3(120.0, 0.15, -35.0), Vector3(18.0, 0.02, 18.0), "plaza", 3.0)
	b.add_box_public(Vector3(120.0, 0.145, 35.0), Vector3(70.0, 0.02, 5.4), "plaza", 3.0)
	b.add_box_public(Vector3(120.0, 0.145, 35.0), Vector3(5.4, 0.02, 44.0), "plaza", 3.0)
	# Park pavilion cafes at outer park edges.
	b.add_building_public(Vector3(148.0, 3.6, -46.0), Vector3(12.0, 7.2, 10.0), "wall_beige", "awning_green")
	b.add_building_public(Vector3(148.0, 3.6, 46.0), Vector3(12.0, 7.2, 10.0), "wall_plaster", "awning_red")


static func _build_industrial_south(b: NovaraBuilder) -> void:
	# Warehouses, loading docks, shipping containers & stunt courtyard across z in [+82..+156].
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
		var mk: String = String(w[2])
		b.add_box_public(ctr, sz, mk, 4.5, true)
		b.add_box_public(Vector3(ctr.x, ctr.y + sz.y * 0.5 + 0.25, ctr.z), Vector3(sz.x + 0.6, 0.5, sz.z + 0.6), "roof", 4.5)
		# Warehouse roll-up bay door strips.
		b.add_box_public(Vector3(ctr.x, 2.2, ctr.z - sz.z * 0.5 - 0.06), Vector3(6.2, 4.2, 0.14), "frame", 2.0)

	# Shipping container rows (solid collider stacks for industrial feel & drift slalom).
	var containers: Array = [
		[Vector3(-42.0, 1.4, 96.0), "awning_red", 0.0],
		[Vector3(-34.0, 1.4, 96.0), "awning_green", 0.0],
		[Vector3(-38.0, 4.0, 96.0), "metal", 0.0],
		[Vector3(114.0, 1.4, 144.0), "awning_red", 90.0],
		[Vector3(122.0, 1.4, 144.0), "awning_green", 90.0],
		[Vector3(130.0, 1.4, 144.0), "metal", 90.0],
	]
	for c: Array in containers:
		b.add_box_public(c[0] as Vector3, Vector3(2.6, 2.6, 6.2), String(c[1]), 2.5, true, float(c[2]))

	# Wide South Harbor Stunt & Drift Courtyard with twin launch ramps!
	b.add_box_public(Vector3(36.0, 0.13, 102.0), Vector3(34.0, 0.03, 28.0), "plaza", 3.5)
	b.spawn_ramp_public(Vector3(28.0, 0.14, 102.0), 0.0, 7.2, 2.8, 13.0)
	b.spawn_ramp_public(Vector3(44.0, 0.14, 102.0), 180.0, 7.2, 2.8, 13.0)
