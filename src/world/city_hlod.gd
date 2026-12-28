class_name CityHLOD
extends Node3D
## Renders ultra-lightweight distant HLOD skyline silhouettes, Spree-inspired waterfront channel,
## and major park lawns across the full 2x2 km Novara city so horizons never look empty.

const HLOD_PATH: String = "res://src/world/data/city_hlod.json"
const STYLE_COLORS: Dictionary = {
	"glass_tower": Color(0.30, 0.44, 0.58),
	"modern_concrete": Color(0.68, 0.70, 0.73),
	"steel_office": Color(0.42, 0.48, 0.56),
	"terracotta_shop": Color(0.76, 0.52, 0.42),
	"plaster_warm": Color(0.84, 0.79, 0.70),
	"sand_apt": Color(0.80, 0.74, 0.62),
	"industrial_bay": Color(0.48, 0.50, 0.53),
	"concrete_dark": Color(0.38, 0.40, 0.44),
}

var _hlod_mmi: MultiMeshInstance3D = null
var _hlod_count: int = 0

func build() -> void:
	if not FileAccess.file_exists(HLOD_PATH):
		push_warning("CityHLOD: missing %s" % HLOD_PATH)
		return
	var txt: String = FileAccess.get_file_as_string(HLOD_PATH)
	var data: Variant = JSON.parse_string(txt)
	if not (data is Dictionary):
		return
	var d: Dictionary = data as Dictionary
	_build_skyline_multimesh(d.get("buildings", []) as Array)
	_build_water_layer(d.get("water", []) as Array)
	_build_park_layer(d.get("parks", []) as Array)
	_build_biome_zones(d.get("biome_zones", []) as Array)

func _build_skyline_multimesh(bldgs: Array) -> void:
	if bldgs.is_empty():
		return
	_hlod_count = bldgs.size()
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	mm.mesh = box
	mm.instance_count = bldgs.size()

	for i: int in range(bldgs.size()):
		var b: Array = bldgs[i] as Array
		var cx: float = float(b[0])
		var cz: float = float(b[1])
		var bw: float = float(b[2])
		var bd: float = float(b[3])
		var bh: float = float(b[4])
		var ang: float = float(b[5])
		var style: String = String(b[6])
		var basis: Basis = Basis(Vector3.UP, -ang).scaled(Vector3(bw, bh, bd))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(cx, bh * 0.5, cz)))
		var col: Color = STYLE_COLORS.get(style, Color(0.68, 0.68, 0.70)) as Color
		mm.set_instance_color(i, col)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.78
	mat.metallic = 0.12
	_hlod_mmi = MultiMeshInstance3D.new()
	_hlod_mmi.name = "DistantSkylineHLOD"
	_hlod_mmi.multimesh = mm
	_hlod_mmi.material_override = mat
	_hlod_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Visible ONLY in the mid-to-far horizon so close detailed streamed chunks replace HLOD cleanly!
	_hlod_mmi.visibility_range_begin = 240.0
	_hlod_mmi.visibility_range_begin_margin = 35.0
	_hlod_mmi.visibility_range_end = 2650.0
	_hlod_mmi.visibility_range_end_margin = 80.0
	_hlod_mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(_hlod_mmi)

func _build_water_layer(waters: Array) -> void:
	if waters.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	mm.mesh = box
	mm.instance_count = waters.size()

	for i: int in range(waters.size()):
		var w: Array = waters[i] as Array
		var x1: float = float(w[0])
		var z1: float = float(w[1])
		var x2: float = float(w[2])
		var z2: float = float(w[3])
		var w_val: float = float(w[4])
		# River segment [x1,z1,x2,z2,width] vs pond box [cx,cz,w,d,ang]
		if w_val >= 8.0 and absf(x2 - x1) + absf(z2 - z1) > 4.0 and absf(w_val - 36.0) < 1.0:
			var dx: float = x2 - x1
			var dz: float = z2 - z1
			var seg_l: float = maxf(Vector2(dx, dz).length(), 4.0) + 4.0
			var ang: float = atan2(dx, dz)
			var basis: Basis = Basis(Vector3.UP, ang).scaled(Vector3(w_val, 0.08, seg_l))
			mm.set_instance_transform(i, Transform3D(basis, Vector3(0.5 * (x1 + x2), -0.02, 0.5 * (z1 + z2))))
		else:
			var basis: Basis = Basis(Vector3.UP, -w_val).scaled(Vector3(maxf(x2, 8.0), 0.08, maxf(z2, 8.0)))
			mm.set_instance_transform(i, Transform3D(basis, Vector3(x1, -0.02, z1)))

	var water_mat: StandardMaterial3D = StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.08, 0.44, 0.62, 0.94)
	water_mat.roughness = 0.12
	water_mat.metallic = 0.22
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "NovaraWaterways"
	mmi.multimesh = mm
	mmi.material_override = water_mat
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
		var basis: Basis = Basis(Vector3.UP, -float(p[4])).scaled(Vector3(float(p[2]), 0.06, float(p[3])))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(float(p[0]), 0.02, float(p[1]))))
	var grass_mat: StandardMaterial3D = StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.24, 0.44, 0.22)
	grass_mat.roughness = 0.92
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "NovaraParkLawns"
	mmi.multimesh = mm
	mmi.material_override = grass_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func set_visibility_distance(dist_begin: float, dist_end: float) -> void:
	if _hlod_mmi != null:
		_hlod_mmi.visibility_range_begin = dist_begin
		_hlod_mmi.visibility_range_end = dist_end

func get_hlod_building_count() -> int:
	return _hlod_count

func _build_biome_zones(zones: Array) -> void:
	if zones.is_empty():
		return
	var colors: Dictionary = {
		"beach_sand":    Color(0.86, 0.78, 0.56),
		"desert_sand":   Color(0.84, 0.70, 0.46),
		"airport_apron": Color(0.32, 0.34, 0.38),
		"circuit_lawn":  Color(0.20, 0.46, 0.22),
		"stunt_plaza":   Color(0.46, 0.46, 0.48),
	}
	for i: int in range(zones.size()):
		var z: Array = zones[i] as Array
		if z.size() < 5:
			continue
		var kind: String = String(z[4])
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Biome_%s_%d" % [kind, i]
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(float(z[2]), 0.04, float(z[3]))
		mi.mesh = box
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = colors.get(kind, Color(0.5, 0.5, 0.5)) as Color
		mat.roughness = 0.90 if kind != "airport_apron" else 0.78
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(float(z[0]), -0.015, float(z[1]))
		add_child(mi)
