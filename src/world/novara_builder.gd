class_name NovaraBuilder
extends RefCounted
## Builds a cohesive realistic Old Town Novara district using:
## - Poly Haven 1K PBR textures with PLANAR world-metre UVs (zero triplanar GPU cost on mobile!)
## - Multi-story Mediterranean/Old-Town buildings with recessed HDRI-reflective windows & awnings
## - Real Salim's Garage with corrugated metal bay shutter and concrete forecourt
## - gridfall (MIT) PBR streetlamps, fountain, benches, traffic lights, bus shelter, bollards
## - Google Poly (CC-BY) real Date Palms, Oak, and Elm trees
## - Objaverse (CC-BY) real parked Taxi, Police Sedan, and Classic Muscle Car.

const PBR_DIR: String = "res://src/assets/cc0/polyhaven_pbr/"
const PROPS_DIR: String = "res://src/assets/mit/gridfall_props/"
const TREES_DIR: String = "res://src/assets/cc_by/trees/"
const CARS_DIR: String = "res://src/assets/cc_by/parked_cars/"

var _root: Node3D
var _mats: Dictionary = {}
var _batches: Dictionary = {}


func build(root: Node3D) -> void:
	_root = root
	_batches.clear()
	_init_materials()
	_build_roads_and_markings()
	_build_sidewalks_and_parks()
	_build_salim_garage()
	_build_city_buildings()
	_build_east_stunt_courtyard()
	_flush_batches()
	_place_street_furniture()
	_place_trees()
	_place_parked_cars()


func get_material(key: String) -> StandardMaterial3D:
	return _mats.get(key) as StandardMaterial3D


func _init_materials() -> void:
	_mats["asphalt"] = _load_pbr("asphalt_02", Color(0.92, 0.92, 0.94), 0.94, 0.0)
	_mats["sidewalk"] = _load_pbr("concrete_floor_02", Color(0.98, 0.96, 0.92), 0.90, 0.0)
	_mats["plaza"] = _load_pbr("hexagonal_concrete_paving", Color(1.0, 0.98, 0.94), 0.86, 0.0)
	_mats["ramp"] = _load_pbr("concrete_floor_worn_001", Color(0.94, 0.92, 0.88), 0.88, 0.0, true)
	_mats["grass"] = _load_pbr("leafy_grass", Color(0.95, 0.98, 0.88), 0.96, 0.0)
	_mats["wall_beige"] = _load_pbr("beige_wall_001", Color(1.0, 0.95, 0.86), 0.88, 0.0)
	_mats["wall_plaster"] = _load_pbr("painted_plaster_wall", Color(0.97, 0.91, 0.82), 0.90, 0.0)
	_mats["wall_brick"] = _load_pbr("red_brick_03", Color(0.94, 0.84, 0.78), 0.90, 0.0)
	_mats["wall_concrete"] = _load_pbr("concrete_floor_worn_001", Color(0.84, 0.82, 0.78), 0.88, 0.0)
	_mats["roof"] = _load_pbr("grey_roof_tiles_02", Color(0.86, 0.84, 0.80), 0.92, 0.0)
	_mats["metal"] = _load_pbr("metal_plate", Color(0.76, 0.78, 0.82), 0.42, 0.72)

	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.14, 0.19, 1.0)
	glass.metallic = 0.88
	glass.roughness = 0.06
	_mats["window_glass"] = glass

	var shop_glow: StandardMaterial3D = StandardMaterial3D.new()
	shop_glow.albedo_color = Color(0.18, 0.16, 0.13, 1.0)
	shop_glow.metallic = 0.45
	shop_glow.roughness = 0.14
	shop_glow.emission_enabled = true
	shop_glow.emission = Color(1.0, 0.84, 0.56, 1.0)
	shop_glow.emission_energy_multiplier = 0.45
	_mats["window_lit"] = shop_glow

	var trim: StandardMaterial3D = StandardMaterial3D.new()
	trim.albedo_color = Color(0.82, 0.76, 0.68, 1.0)
	trim.roughness = 0.85
	_mats["trim"] = trim

	var dark_frame: StandardMaterial3D = StandardMaterial3D.new()
	dark_frame.albedo_color = Color(0.18, 0.17, 0.16, 1.0)
	dark_frame.metallic = 0.35
	dark_frame.roughness = 0.55
	_mats["frame"] = dark_frame

	var p_white: StandardMaterial3D = StandardMaterial3D.new()
	p_white.albedo_color = Color(0.92, 0.91, 0.88, 1.0)
	p_white.roughness = 0.88
	_mats["paint_white"] = p_white

	var p_yellow: StandardMaterial3D = StandardMaterial3D.new()
	p_yellow.albedo_color = Color(0.92, 0.74, 0.24, 1.0)
	p_yellow.roughness = 0.86
	_mats["paint_yellow"] = p_yellow

	var awn_green: StandardMaterial3D = StandardMaterial3D.new()
	awn_green.albedo_color = Color(0.16, 0.38, 0.28, 1.0)
	awn_green.roughness = 0.92
	_mats["awning_green"] = awn_green

	var awn_red: StandardMaterial3D = StandardMaterial3D.new()
	awn_red.albedo_color = Color(0.56, 0.22, 0.18, 1.0)
	awn_red.roughness = 0.92
	_mats["awning_red"] = awn_red


func _load_pbr(folder: String, tint: Color, rough: float, metal: float, double_sided: bool = false) -> StandardMaterial3D:
	var base: String = PBR_DIR + folder + "/" + folder
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = load(base + "_color_1k.jpg") as Texture2D
	var n_tex: Texture2D = load(base + "_normal_gl_1k.jpg") as Texture2D
	if n_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = n_tex
	var r_tex: Texture2D = load(base + "_roughness_1k.jpg") as Texture2D
	if r_tex != null:
		mat.roughness = rough
		mat.roughness_texture = r_tex
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		mat.roughness = rough
	mat.metallic = metal
	# Strictly planar UV mapping (NO uv1_triplanar) for high mobile FPS!
	mat.uv1_triplanar = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _get_batch(mat: StandardMaterial3D) -> SurfaceTool:
	var id: int = mat.get_instance_id()
	if not _batches.has(id):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mat)
		_batches[id] = st
	return _batches[id] as SurfaceTool


func _flush_batches() -> void:
	for key: Variant in _batches.keys():
		var st: SurfaceTool = _batches[key] as SurfaceTool
		st.generate_normals()
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = st.commit()
		_root.add_child(mi)
	_batches.clear()


func _add_box(center: Vector3, size: Vector3, mat: StandardMaterial3D, uv_tile_m: float = 4.0, collide: bool = false, yaw_deg: float = 0.0) -> void:
	var st: SurfaceTool = _get_batch(mat)
	var xform: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), center)
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var t: float = maxf(uv_tile_m, 0.5)
	_quad_uv(st, xform * Vector3(-hx, hy, -hz), xform * Vector3(hx, hy, -hz), xform * Vector3(hx, hy, hz), xform * Vector3(-hx, hy, hz), size.x / t, size.z / t)
	_quad_uv(st, xform * Vector3(-hx, -hy, hz), xform * Vector3(-hx, hy, hz), xform * Vector3(hx, hy, hz), xform * Vector3(hx, -hy, hz), size.x / t, size.y / t)
	_quad_uv(st, xform * Vector3(hx, -hy, -hz), xform * Vector3(hx, hy, -hz), xform * Vector3(-hx, hy, -hz), xform * Vector3(-hx, -hy, -hz), size.x / t, size.y / t)
	_quad_uv(st, xform * Vector3(hx, -hy, hz), xform * Vector3(hx, hy, hz), xform * Vector3(hx, hy, -hz), xform * Vector3(hx, -hy, -hz), size.z / t, size.y / t)
	_quad_uv(st, xform * Vector3(-hx, -hy, -hz), xform * Vector3(-hx, hy, -hz), xform * Vector3(-hx, hy, hz), xform * Vector3(-hx, -hy, hz), size.z / t, size.y / t)
	if collide:
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = center
		body.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size
		cs.shape = box
		body.add_child(cs)
		_root.add_child(body)


func _quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: float, v: float) -> void:
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(u, 0.0)); st.add_vertex(b)
	st.set_uv(Vector2(u, v)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(a)
	st.set_uv(Vector2(u, v)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, v)); st.add_vertex(d)


func _build_roads_and_markings() -> void:
	var asphalt: StandardMaterial3D = _mats["asphalt"]
	# Flush road lanes over the full 128m district using crisp planar metre UVs.
	_add_box(Vector3(0.0, -0.04, 22.0), Vector3(11.0, 0.1, 80.0), asphalt, 5.0)
	_add_box(Vector3(0.0, -0.04, 0.0), Vector3(124.0, 0.1, 11.0), asphalt, 5.0)

	var pw: StandardMaterial3D = _mats["paint_white"]
	var py: StandardMaterial3D = _mats["paint_yellow"]
	# Yellow double centerlines.
	for sx: float in [-0.18, 0.18]:
		_add_box(Vector3(sx, 0.015, 34.0), Vector3(0.11, 0.01, 52.0), py, 2.0)
		_add_box(Vector3(sx, 0.015, -11.5), Vector3(0.11, 0.01, 11.0), py, 2.0)
	for sz: float in [-0.18, 0.18]:
		_add_box(Vector3(-34.0, 0.015, sz), Vector3(52.0, 0.01, 0.11), py, 2.0)
		_add_box(Vector3(34.0, 0.015, sz), Vector3(52.0, 0.01, 0.11), py, 2.0)
	# Dashed white lane edge stripes & zebra crosswalks.
	for i: int in range(-4, 5):
		var off: float = float(i) * 1.1
		_add_box(Vector3(off, 0.016, 6.8), Vector3(0.45, 0.01, 2.4), pw, 2.0)
		_add_box(Vector3(off, 0.016, -6.8), Vector3(0.45, 0.01, 2.4), pw, 2.0)
		_add_box(Vector3(6.8, 0.016, off), Vector3(2.4, 0.01, 0.45), pw, 2.0)
		_add_box(Vector3(-6.8, 0.016, off), Vector3(2.4, 0.01, 0.45), pw, 2.0)


func _build_sidewalks_and_parks() -> void:
	var sw: StandardMaterial3D = _mats["sidewalk"]
	var pl: StandardMaterial3D = _mats["plaza"]
	var gr: StandardMaterial3D = _mats["grass"]
	# Low realistic 0.12m sidewalks with real physics colliders!
	_add_box(Vector3(-33.5, 0.06, -33.5), Vector3(56.0, 0.12, 56.0), sw, 4.5, true)
	_add_box(Vector3(33.5, 0.06, -33.5), Vector3(56.0, 0.12, 56.0), sw, 4.5, true)
	_add_box(Vector3(-33.5, 0.06, 33.5), Vector3(56.0, 0.12, 56.0), sw, 4.5, true)
	_add_box(Vector3(33.5, 0.06, 33.5), Vector3(56.0, 0.12, 56.0), sw, 4.5, true)
	# Decorative fountain plaza (NW), lush grass parks (SW/SE), and garage forecourt.
	_add_box(Vector3(-18.0, 0.125, -18.0), Vector3(18.0, 0.02, 18.0), pl, 3.2)
	_add_box(Vector3(19.0, 0.125, 19.0), Vector3(16.0, 0.02, 16.0), gr, 4.0)
	_add_box(Vector3(-20.0, 0.125, 28.0), Vector3(16.0, 0.02, 16.0), gr, 4.0)
	_add_box(Vector3(0.0, 0.015, -16.8), Vector3(15.0, 0.03, 5.2), pl, 3.0)


func _build_salim_garage() -> void:
	# Centerpiece concrete & brick workshop directly north of main avenue.
	var brick: StandardMaterial3D = _mats["wall_brick"]
	var conc: StandardMaterial3D = _mats["wall_concrete"]
	var metal: StandardMaterial3D = _mats["metal"]
	var roof: StandardMaterial3D = _mats["roof"]
	var dark: StandardMaterial3D = _mats["frame"]
	_add_box(Vector3(0.0, 3.4, -24.5), Vector3(15.2, 6.8, 10.6), conc, 4.0, true)
	_add_box(Vector3(0.0, 6.95, -24.5), Vector3(15.6, 0.35, 11.0), roof, 4.0)
	# Recessed garage bay backing + corrugated steel shutter + overhanging canopy.
	_add_box(Vector3(0.0, 2.0, -19.1), Vector3(7.4, 4.0, 0.2), dark, 2.0)
	_add_box(Vector3(0.0, 2.75, -19.02), Vector3(7.0, 2.5, 0.12), metal, 2.5)
	_add_box(Vector3(-5.6, 3.4, -19.1), Vector3(3.8, 6.8, 0.35), brick, 3.5)
	_add_box(Vector3(5.6, 3.4, -19.1), Vector3(3.8, 6.8, 0.35), brick, 3.5)
	_add_box(Vector3(0.0, 4.45, -17.9), Vector3(15.8, 0.28, 2.8), metal, 3.0)
	# Warm glowing bay interior light bar.
	_add_box(Vector3(0.0, 4.0, -18.8), Vector3(5.8, 0.12, 0.18), _mats["window_lit"], 2.0)


func _build_city_buildings() -> void:
	# [center_pos, size(w,h,d), wall_mat_key, awning_mat_key]
	var specs: Array = [
		[Vector3(-19.0, 6.0, -35.0), Vector3(15.0, 12.0, 11.0), "wall_beige", "awning_green"],
		[Vector3(19.0, 5.5, -24.0), Vector3(14.0, 11.0, 12.0), "wall_plaster", "awning_red"],
		[Vector3(36.0, 7.0, -38.0), Vector3(18.0, 14.0, 12.0), "wall_beige", ""],
		[Vector3(-36.0, 6.5, -18.0), Vector3(13.0, 13.0, 15.0), "wall_brick", "awning_green"],
		[Vector3(-19.0, 5.0, 14.0), Vector3(14.0, 10.0, 10.0), "wall_plaster", "awning_red"],
		[Vector3(-38.0, 7.5, 16.0), Vector3(15.0, 15.0, 13.0), "wall_beige", ""],
		[Vector3(-18.0, 6.0, 44.0), Vector3(16.0, 12.0, 12.0), "wall_brick", "awning_green"],
		[Vector3(18.0, 5.5, 42.0), Vector3(14.0, 11.0, 11.0), "wall_plaster", "awning_red"],
		[Vector3(44.0, 7.5, -14.0), Vector3(13.0, 15.0, 13.0), "wall_beige", ""],
		[Vector3(-44.0, 6.5, 38.0), Vector3(14.0, 13.0, 14.0), "wall_concrete", ""],
	]
	for sp: Array in specs:
		_build_detailed_building(sp[0] as Vector3, sp[1] as Vector3, String(sp[2]), String(sp[3]))


func _build_detailed_building(center: Vector3, size: Vector3, wall_key: String, awning_key: String) -> void:
	_add_box(center, size, _mats[wall_key], 4.2, true)
	# Cornice & parapet cap.
	var roof_y: float = center.y + size.y * 0.5
	_add_box(Vector3(center.x, roof_y + 0.25, center.z), Vector3(size.x + 0.45, 0.5, size.z + 0.45), _mats["trim"], 4.0)
	_add_box(Vector3(center.x, roof_y + 0.52, center.z), Vector3(size.x - 0.6, 0.14, size.z - 0.6), _mats["roof"], 4.0)
	# Rooftop AC / mechanical box.
	_add_box(Vector3(center.x + size.x * 0.18, roof_y + 1.0, center.z - size.z * 0.12), Vector3(2.4, 1.0, 1.8), _mats["metal"], 2.0)

	var floors: int = maxi(int(floor(size.y / 3.4)), 2)
	var glass: StandardMaterial3D = _mats["window_glass"]
	var lit: StandardMaterial3D = _mats["window_lit"]
	var trim: StandardMaterial3D = _mats["trim"]
	# Street-facing windows on +Z/-Z and +X/-X faces (offset slightly to prevent Z-fighting).
	var cols_x: int = maxi(int(floor(size.x / 3.6)), 2)
	for f: int in range(floors):
		var wy: float = 1.9 + float(f) * 3.2
		if wy + 1.0 > size.y:
			continue
		var w_mat: StandardMaterial3D = lit if f == 0 else glass
		var wh: float = 2.0 if f == 0 else 1.65
		for c: int in range(cols_x):
			var wx: float = center.x - size.x * 0.36 + (size.x * 0.72) * (float(c) / maxf(float(cols_x - 1), 1.0))
			for side_z: float in [1.0, -1.0]:
				var wz: float = center.z + side_z * (size.z * 0.5 + 0.06)
				_add_box(Vector3(wx, wy, wz), Vector3(1.55, wh, 0.08), w_mat, 1.6)
				_add_box(Vector3(wx, wy - wh * 0.5 - 0.08, wz + side_z * 0.06), Vector3(1.75, 0.14, 0.22), trim, 1.6)
	var cols_z: int = maxi(int(floor(size.z / 3.8)), 2)
	for f: int in range(floors):
		var wy: float = 1.9 + float(f) * 3.2
		if wy + 1.0 > size.y:
			continue
		var w_mat: StandardMaterial3D = lit if f == 0 else glass
		for c: int in range(cols_z):
			var wz: float = center.z - size.z * 0.34 + (size.z * 0.68) * (float(c) / maxf(float(cols_z - 1), 1.0))
			for side_x: float in [1.0, -1.0]:
				var wx: float = center.x + side_x * (size.x * 0.5 + 0.06)
				_add_box(Vector3(wx, wy, wz), Vector3(0.08, 1.65, 1.55), w_mat, 1.6)
	if not awning_key.is_empty():
		var face_dir: float = 1.0 if center.z < 0.0 else -1.0
		_add_box(Vector3(center.x, 3.25, center.z + face_dir * (size.z * 0.5 + 0.8)), Vector3(size.x * 0.72, 0.16, 1.6), _mats[awning_key], 2.5)


func _place_street_furniture() -> void:
	# Slim metallic streetlamps along the sidewalks (NEVER blocking the asphalt lanes!).
	for z: float in [-14.0, 12.0, 26.0, 42.0]:
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(-6.35, 0.12, z), 16.0, 90.0)
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(6.35, 0.12, z), 16.0, -90.0)
	for x: float in [-24.0, -12.0, 12.0, 26.0, 42.0]:
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(x, 0.12, -6.35), 16.0, 0.0)
		_spawn_glb(PROPS_DIR + "lamp_street.glb", Vector3(x, 0.12, 6.35), 16.0, 180.0)
	# Plaza centerpiece fountain, classic lamps, benches, traffic lights, bus shelter, bollards.
	_spawn_glb(PROPS_DIR + "fountain.glb", Vector3(-18.0, 0.13, -18.0), 19.0, 0.0)
	for p: Vector3 in [Vector3(-12.5, 0.13, -12.5), Vector3(-23.5, 0.13, -12.5), Vector3(-8.0, 0.13, -17.5), Vector3(8.0, 0.13, -17.5)]:
		_spawn_glb(PROPS_DIR + "lamp_classic.glb", p, 15.0, 0.0)
	_spawn_glb(PROPS_DIR + "traffic_light.glb", Vector3(-6.2, 0.12, 6.2), 16.0, 0.0)
	_spawn_glb(PROPS_DIR + "traffic_light.glb", Vector3(6.2, 0.12, -6.2), 16.0, 180.0)
	_spawn_glb(PROPS_DIR + "bus_shelter.glb", Vector3(11.5, 0.12, 7.6), 16.0, 180.0)
	_spawn_glb(PROPS_DIR + "bench_park.glb", Vector3(-13.8, 0.13, -18.0), 16.0, 90.0)
	_spawn_glb(PROPS_DIR + "bench_modern.glb", Vector3(14.0, 0.12, 16.0), 16.0, 0.0)
	_spawn_glb(PROPS_DIR + "trash_bin.glb", Vector3(-7.0, 0.12, 12.5), 15.0, 0.0)
	_spawn_glb(PROPS_DIR + "hydrant.glb", Vector3(6.6, 0.12, 14.5), 15.0, 0.0)
	_spawn_glb(PROPS_DIR + "planter_round.glb", Vector3(-7.0, 0.12, -14.8), 16.0, 0.0)
	_spawn_glb(PROPS_DIR + "planter_round.glb", Vector3(7.0, 0.12, -14.8), 16.0, 0.0)
	for bx: float in [-5.8, -3.6, 3.6, 5.8]:
		_spawn_glb(PROPS_DIR + "bollard.glb", Vector3(bx, 0.02, -14.3), 16.0, 0.0)


func _place_trees() -> void:
	# Authentic Mediterranean/Arabian date palms lining the boulevard & garage!
	var palms: Array = [
		[Vector3(-8.5, 0.12, -22.0), 1.0, 20.0], [Vector3(8.5, 0.12, -22.0), 1.08, 140.0],
		[Vector3(-8.8, 0.12, 19.0), 0.96, 65.0], [Vector3(8.8, 0.12, 19.0), 1.04, 210.0],
		[Vector3(-8.8, 0.12, 34.0), 1.05, 110.0], [Vector3(8.8, 0.12, 34.0), 0.92, 300.0],
		[Vector3(24.0, 0.12, 8.8), 1.0, 45.0], [Vector3(-24.0, 0.12, -8.8), 0.95, 170.0],
	]
	for p: Array in palms:
		_spawn_glb(TREES_DIR + "date_palm.glb", p[0] as Vector3, float(p[1]), float(p[2]))
	# Lush oak & elm trees in the park beds.
	_spawn_glb(TREES_DIR + "oak_tree.glb", Vector3(19.0, 0.12, 20.0), 0.85, 35.0)
	_spawn_glb(TREES_DIR + "elm_tree.glb", Vector3(-18.5, 0.12, 27.0), 0.82, 120.0)
	_spawn_glb(TREES_DIR + "oak_tree.glb", Vector3(-23.0, 0.12, 31.5), 0.72, 240.0)


func _place_parked_cars() -> void:
	_spawn_parked_car("muscle.glb", Vector3(10.6, 0.12, -14.8), 180.0)
	_spawn_parked_car("taxi.glb", Vector3(-18.0, 0.0, 3.6), 90.0)
	_spawn_parked_car("police.glb", Vector3(20.0, 0.0, -3.6), -90.0)


func _spawn_parked_car(fname: String, pos: Vector3, yaw_deg: float) -> void:
	var wrapper: StaticBody3D = StaticBody3D.new()
	wrapper.collision_layer = 1
	wrapper.collision_mask = 0
	wrapper.position = pos
	wrapper.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	var ps: PackedScene = load(CARS_DIR + fname) as PackedScene
	if ps != null:
		wrapper.add_child(ps.instantiate())
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(2.05, 1.55, 4.7)
	cs.shape = box
	cs.position = Vector3(0.0, 0.78, 0.0)
	wrapper.add_child(cs)
	_root.add_child(wrapper)


func _build_east_stunt_courtyard() -> void:
	_add_box(Vector3(36.0, 0.125, 22.0), Vector3(20.0, 0.02, 24.0), _mats["plaza"], 3.2)
	_spawn_wedge_ramp(Vector3(36.0, 0.13, 24.0), 0.0, 6.8, 2.2, 11.5)


func _spawn_wedge_ramp(pos: Vector3, yaw_deg: float, width: float, height: float, length: float) -> void:
	var hw: float = width * 0.5
	var hl: float = length * 0.5
	var pts: PackedVector3Array = PackedVector3Array([
		Vector3(-hw, 0.0, hl), Vector3(hw, 0.0, hl),
		Vector3(-hw, 0.0, -hl), Vector3(hw, 0.0, -hl),
		Vector3(-hw, height, -hl), Vector3(hw, height, -hl),
	])
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = pts
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_mats["ramp"])
	_quad_uv(st, pts[0], pts[4], pts[5], pts[1], width / 3.5, length / 3.5)
	_quad_uv(st, pts[2], pts[3], pts[5], pts[4], width / 3.5, height / 3.5)
	st.set_uv(Vector2(0, 0)); st.add_vertex(pts[0]); st.set_uv(Vector2(2, 0)); st.add_vertex(pts[2]); st.set_uv(Vector2(2, 1)); st.add_vertex(pts[4])
	st.set_uv(Vector2(0, 0)); st.add_vertex(pts[1]); st.set_uv(Vector2(2, 1)); st.add_vertex(pts[5]); st.set_uv(Vector2(2, 0)); st.add_vertex(pts[3])
	st.generate_normals()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = st.commit()
	body.add_child(mi)
	_root.add_child(body)


func _spawn_glb(path: String, pos: Vector3, s: float, yaw_deg: float) -> void:
	var ps: PackedScene = load(path) as PackedScene
	if ps == null:
		return
	var node: Node3D = ps.instantiate() as Node3D
	node.position = pos
	node.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	node.scale = Vector3(s, s, s)
	_root.add_child(node)
