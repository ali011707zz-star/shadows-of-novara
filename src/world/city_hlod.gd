class_name CityHLOD
extends Node3D
## Horizon-Level-of-Detail (HLOD) Skyline, Animated Coastal Water & Biome Backdrop (v0.14.0).
## - Stepped architectural skyline silhouettes (podium + upper shaft + crown for tall towers)
## - Zero-overlap chunk masking: set_chunk_loaded(cx, cz, true) hides HLOD blocks inside
##   currently loaded chunks so HLOD never z-fights or overlaps detailed close chunks!
## - Animated Coastal Water Shader (waves, normals, Fresnel, depth gradient, shore foam, caustics)
## - Poly Haven 1K PBR park lawns & biome grounds

const HLOD_PATH: String = "res://src/world/data/city_hlod.json"
const WATER_SHADER: Shader = preload("res://src/world/coastal_water.gdshader")
const PBR_DIR: String = "res://src/assets/cc0/polyhaven_pbr/"
const HIDDEN_XF: Transform3D = Transform3D(Basis(Vector3(0.0001, 0.0, 0.0), Vector3(0.0, 0.0001, 0.0), Vector3(0.0, 0.0, 0.0001)), Vector3(0.0, -500.0, 0.0))

const STYLE_COLORS: Dictionary = {
	"glass_tower":     Color(0.32, 0.48, 0.64),
	"modern_concrete": Color(0.68, 0.70, 0.74),
	"steel_office":    Color(0.46, 0.54, 0.64),
	"terracotta_shop": Color(0.76, 0.52, 0.42),
	"plaster_warm":    Color(0.84, 0.78, 0.68),
	"sand_apt":        Color(0.79, 0.72, 0.60),
	"industrial_bay":  Color(0.50, 0.53, 0.57),
	"concrete_dark":   Color(0.40, 0.43, 0.48),
}

var _hlod_mmi: MultiMeshInstance3D = null
var _hlod_mm: MultiMesh = null
var _hlod_count: int = 0
var _chunk_to_indices: Dictionary = {}        # Vector2i -> Array[int]
var _orig_transforms: Array[Transform3D] = []
var _masked_chunks: Dictionary = {}           # Vector2i -> bool
var _water_mat: ShaderMaterial = null
var _water_quality: float = 1.0
var _max_park_top_y: float = -1.0

func get_max_park_top_y() -> float:
	return _max_park_top_y

func build() -> void:
	if not FileAccess.file_exists(HLOD_PATH):
		return
	var raw: String = FileAccess.get_file_as_string(HLOD_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed as Dictionary
	_build_skyline_multimesh(data.get("buildings", []) as Array)
	_build_water_layer(data.get("water", []) as Array)
	_build_park_layer(data.get("parks", []) as Array)
	_build_biome_zones(data.get("biome_zones", []) as Array)

func _build_skyline_multimesh(bldgs: Array) -> void:
	if bldgs.is_empty():
		return
	# Pre-build stepped architectural silhouette transforms (podium + upper shaft + rooftop crown)
	# while mapping every generated instance back to its (cx, cz) chunk for zero-overlap masking!
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	_chunk_to_indices.clear()
	_orig_transforms.clear()

	for i: int in range(bldgs.size()):
		var b: Array = bldgs[i] as Array
		if b.size() < 7:
			continue
		var bx: float = float(b[0])
		var bz: float = float(b[1])
		var bw: float = float(b[2])
		var bd: float = float(b[3])
		var bh: float = float(b[4])
		var ang: float = float(b[5])
		var style: String = String(b[6])
		var cx: int = int(b[7]) if b.size() >= 9 else clampi(int(floor((bx + 2048.0) / 256.0)), 0, 15)
		var cz: int = int(b[8]) if b.size() >= 9 else clampi(int(floor((bz + 2048.0) / 256.0)), 0, 15)
		var ckey: Vector2i = Vector2i(cx, cz)
		if not _chunk_to_indices.has(ckey):
			_chunk_to_indices[ckey] = []
		var idx_arr: Array = _chunk_to_indices[ckey] as Array

		var base_col: Color = STYLE_COLORS.get(style, Color(0.72, 0.70, 0.66)) as Color
		var rot_b: Basis = Basis(Vector3.UP, -ang)

		if bh >= 26.0:
			# Stepped Tower Silhouette: wider podium + setback upper tower + slim roof crown
			var pod_h: float = bh * 0.42
			var shaft_h: float = bh * 0.58
			idx_arr.append(xfs.size())
			xfs.append(Transform3D(rot_b.scaled(Vector3(bw, pod_h, bd)), Vector3(bx, pod_h * 0.5, bz)))
			cols.append(base_col.darkened(0.08))

			idx_arr.append(xfs.size())
			xfs.append(Transform3D(rot_b.scaled(Vector3(bw * 0.78, shaft_h, bd * 0.78)), Vector3(bx, pod_h + shaft_h * 0.5, bz)))
			cols.append(base_col.lightened(0.05))

			idx_arr.append(xfs.size())
			xfs.append(Transform3D(rot_b.scaled(Vector3(bw * 0.44, 4.2, bd * 0.44)), Vector3(bx, bh + 2.1, bz)))
			cols.append(base_col.darkened(0.18))
		else:
			# Mid-rise Silhouette: main block + roof mechanical penthouse cap
			idx_arr.append(xfs.size())
			xfs.append(Transform3D(rot_b.scaled(Vector3(bw, bh, bd)), Vector3(bx, bh * 0.5, bz)))
			cols.append(base_col)

			if bh >= 14.0:
				idx_arr.append(xfs.size())
				xfs.append(Transform3D(rot_b.scaled(Vector3(bw * 0.48, 2.2, bd * 0.48)), Vector3(bx, bh + 1.1, bz)))
				cols.append(base_col.darkened(0.15))

	_hlod_count = bldgs.size()
	_orig_transforms = xfs

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	mm.mesh = box
	mm.instance_count = xfs.size()
	for i: int in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])
	_hlod_mm = mm

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.74
	mat.metallic = 0.12
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "SkylineHLOD"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Begin at 0m since loaded chunks explicitly mask their own HLOD instances (0% overlap!)
	mmi.visibility_range_begin = 0.0
	mmi.visibility_range_end = 2650.0
	add_child(mmi)
	_hlod_mmi = mmi

## Zeroes out HLOD silhouette instances belonging to loaded chunks so HLOD NEVER overlaps
## or z-fights detailed streamed buildings, and restores them smoothly on chunk unload.
func set_chunk_loaded(cx: int, cz: int, is_loaded: bool) -> void:
	if _hlod_mm == null:
		return
	var ckey: Vector2i = Vector2i(cx, cz)
	_masked_chunks[ckey] = is_loaded
	if not _chunk_to_indices.has(ckey):
		return
	var indices: Array = _chunk_to_indices[ckey] as Array
	for idx_var: Variant in indices:
		var idx: int = int(idx_var)
		if idx >= 0 and idx < _orig_transforms.size():
			_hlod_mm.set_instance_transform(idx, HIDDEN_XF if is_loaded else _orig_transforms[idx])

func is_chunk_hlod_masked(cx: int, cz: int) -> bool:
	return bool(_masked_chunks.get(Vector2i(cx, cz), false))

func _build_water_layer(waters: Array) -> void:
	if waters.is_empty():
		return
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER_SHADER
	_water_mat.set_shader_parameter("quality_level", _water_quality)
	_water_mat.set_shader_parameter("night_factor", 0.0)

	# Large oceans / coastal bays get subdivided PlaneMesh for smooth animated vertex swells & shore foam!
	# Smaller rivers/ponds are batched into a single MultiMesh sharing the exact same CoastalWater shader.
	var small_xfs: Array[Transform3D] = []
	var ocean_idx: int = 0
	for i: int in range(waters.size()):
		var w: Array = waters[i] as Array
		var x1: float = float(w[0])
		var z1: float = float(w[1])
		var x2: float = float(w[2])
		var z2: float = float(w[3])
		var w_val: float = float(w[4])
		if w_val >= 8.0 and absf(x2 - x1) + absf(z2 - z1) > 4.0 and absf(w_val - 36.0) < 1.0:
			var dx: float = x2 - x1
			var dz: float = z2 - z1
			var seg_l: float = maxf(Vector2(dx, dz).length(), 4.0) + 4.0
			var ang: float = atan2(dx, dz)
			var basis: Basis = Basis(Vector3.UP, ang).scaled(Vector3(w_val, 1.0, seg_l))
			small_xfs.append(Transform3D(basis, Vector3(0.5 * (x1 + x2), -0.01, 0.5 * (z1 + z2))))
		else:
			var ww: float = maxf(x2, 8.0)
			var wd: float = maxf(z2, 8.0)
			if ww >= 260.0 or wd >= 260.0:
				var plane: PlaneMesh = PlaneMesh.new()
				plane.size = Vector2(ww, wd)
				plane.subdivide_width = 36
				plane.subdivide_depth = 20
				var mi: MeshInstance3D = MeshInstance3D.new()
				mi.name = "CoastalOcean_%d" % ocean_idx
				ocean_idx += 1
				mi.mesh = plane
				mi.material_override = _water_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.position = Vector3(x1, -0.01, z1)
				mi.rotation = Vector3(0.0, -w_val, 0.0)
				add_child(mi)
			else:
				var basis: Basis = Basis(Vector3.UP, -w_val).scaled(Vector3(ww, 1.0, wd))
				small_xfs.append(Transform3D(basis, Vector3(x1, -0.01, z1)))

	if not small_xfs.is_empty():
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var pmesh: PlaneMesh = PlaneMesh.new()
		pmesh.size = Vector2.ONE
		pmesh.subdivide_width = 2
		pmesh.subdivide_depth = 2
		mm.mesh = pmesh
		mm.instance_count = small_xfs.size()
		for i: int in range(small_xfs.size()):
			mm.set_instance_transform(i, small_xfs[i])
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "NovaraWaterways"
		mmi.multimesh = mm
		mmi.material_override = _water_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

func _build_park_layer(parks: Array) -> void:
	if parks.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	mm.mesh = box
	mm.instance_count = parks.size()
	for i: int in range(parks.size()):
		var p: Array = parks[i] as Array
		var basis: Basis = Basis(Vector3.UP, -float(p[4])).scaled(Vector3(float(p[2]), 0.03, float(p[3])))
		# Strictly below ROAD_SURFACE_Y (0.044m) so parks never z-fight or slice across roads!
		mm.set_instance_transform(i, Transform3D(basis, Vector3(float(p[0]), 0.005, float(p[1]))))
	_max_park_top_y = 0.020
	var grass_mat: StandardMaterial3D = _load_flat_pbr("leafy_grass", Color(0.50, 0.66, 0.39), 0.94, 18.0, 0.16)
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "NovaraParkLawns"
	mmi.multimesh = mm
	mmi.material_override = grass_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _build_biome_zones(zones: Array) -> void:
	if zones.is_empty():
		return
	var mat_map: Dictionary = {
		"beach_sand":    _load_flat_pbr("beige_wall_001", Color(0.84, 0.76, 0.56), 0.94, 48.0, 0.14),
		"desert_sand":   _load_flat_pbr("beige_wall_001", Color(0.80, 0.65, 0.44), 0.95, 56.0, 0.14),
		"airport_apron": _load_flat_pbr("concrete_floor_worn_001", Color(0.36, 0.38, 0.42), 0.84, 34.0, 0.18),
		"circuit_lawn":  _load_flat_pbr("leafy_grass", Color(0.42, 0.62, 0.36), 0.94, 36.0, 0.14),
		"stunt_plaza":   _load_flat_pbr("concrete_floor_02", Color(0.50, 0.50, 0.52), 0.86, 30.0, 0.16),
	}
	for i: int in range(zones.size()):
		var z: Array = zones[i] as Array
		if z.size() < 5:
			continue
		var kind: String = String(z[4])
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Biome_%s_%d" % [kind, i]
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(float(z[2]), 0.03, float(z[3]))
		mi.mesh = box
		mi.material_override = mat_map.get(kind, mat_map["stunt_plaza"]) as Material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(float(z[0]), -0.015, float(z[1]))
		add_child(mi)

func _load_flat_pbr(folder: String, tint: Color, rough: float, uv_tile: float, norm_scale: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_triplanar = false
	m.uv1_scale = Vector3(uv_tile, uv_tile, 1.0)
	var alb_p: String = "%s%s/%s_color_1k.jpg" % [PBR_DIR, folder, folder]
	var nrm_p: String = "%s%s/%s_normal_gl_1k.jpg" % [PBR_DIR, folder, folder]
	if ResourceLoader.exists(alb_p):
		m.albedo_texture = load(alb_p) as Texture2D
	if ResourceLoader.exists(nrm_p):
		m.normal_enabled = true
		m.normal_texture = load(nrm_p) as Texture2D
		m.normal_scale = norm_scale
	return m

func set_visibility_distance(_dist_begin: float, dist_end: float) -> void:
	if _hlod_mmi != null:
		# Keep begin=0 because loaded chunks mask their own HLOD instances directly!
		_hlod_mmi.visibility_range_begin = 0.0
		_hlod_mmi.visibility_range_end = dist_end

func set_water_quality(level: float) -> void:
	_water_quality = clampf(level, 0.0, 2.0)
	if _water_mat != null:
		_water_mat.set_shader_parameter("quality_level", _water_quality)

func set_night_factor(night: float) -> void:
	var n: float = clampf(night, 0.0, 1.0)
	if _water_mat != null:
		_water_mat.set_shader_parameter("night_factor", n)
	if _hlod_mmi != null and _hlod_mmi.material_override is StandardMaterial3D:
		var sm: StandardMaterial3D = _hlod_mmi.material_override as StandardMaterial3D
		sm.emission_enabled = n > 0.08
		sm.emission = Color(0.28, 0.34, 0.48)
		sm.emission_energy_multiplier = lerpf(0.0, 0.32, n)

func get_water_shader_material() -> ShaderMaterial:
	return _water_mat

func get_hlod_building_count() -> int:
	return _hlod_count
