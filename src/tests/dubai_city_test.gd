extends SceneTree
## Dedicated validation suite for Dubai-inspired Novara v0.17.1:
## Roads, miter ribbons, aprons, garage clearance, concave building polygons & colliders,
## park heights, Early-Z shader, corridor traversability, 3-time lighting, StreetLightPool,
## NavGraph, streaming cycle, and NovaraSpire.

var _passed: int = 0
var _failed: int = 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", msg)
	else:
		_failed += 1
		print("  [FAIL] ", msg)

func _init() -> void:
	call_deferred("_run_all")

func _dist_pt_seg(px: float, pz: float, x0: float, z0: float, x1: float, z1: float) -> float:
	var vx: float = x1 - x0; var vz: float = z1 - z0
	var l2: float = vx * vx + vz * vz
	if l2 < 1e-6: return Vector2(px - x0, pz - z0).length()
	var t: float = clampf(((px - x0) * vx + (pz - z0) * vz) / l2, 0.0, 1.0)
	return Vector2(px - (x0 + t * vx), pz - (z0 + t * vz)).length()

func _run_all() -> void:
	print("=== Dubai-Inspired Novara v0.17.1 Overhaul Validation ===")
	var m_raw: String = FileAccess.get_file_as_string("res://src/world/data/city_manifest.json")
	var mani: Dictionary = JSON.parse_string(m_raw) as Dictionary
	_check(String(mani.get("version", "")) == "0.17.1", "Manifest version is 0.17.1")
	_check(int(mani.get("total_chunks", 0)) == 256, "Manifest registers 256 chunks (16x16)")
	_check(String(mani.get("source_attribution", "")).contains("OpenCities") and String(mani.get("source_attribution", "")).contains("ODbL"), "Manifest carries OpenCities & ODbL 1.0 attribution")
	_check(FileAccess.file_exists("res://ATTRIBUTION.md"), "Root ATTRIBUTION.md exists")

	var fade_src: String = FileAccess.get_file_as_string("res://src/world/fade_building.gdshader")
	_check(not fade_src.contains("discard;"), "fade_building.gdshader contains zero discard (Mali Early-Z active)")

	var oob_bldg: int = 0
	var bad_roads: int = 0
	var border_edges: int = 0
	var total_bldg: int = 0
	var total_roads: int = 0
	var total_lm: int = 0
	var total_polys: int = 0
	var poly_chunks: int = 0
	var garage_road_hits: int = 0
	var downtown_tall: int = 0
	var sample_poly_coord: Vector2i = Vector2i(-1, -1)

	for cx: int in range(16):
		for cz: int in range(16):
			var p: String = "res://src/world/data/chunks/chunk_%d_%d.json" % [cx, cz]
			if not FileAccess.file_exists(p):
				_check(false, "Missing chunk file %s" % p)
				continue
			var cd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(p)) as Dictionary
			var cmin_x: float = float(cd["min_x"]) - 0.5
			var cmax_x: float = float(cd["max_x"]) + 0.5
			var cmin_z: float = float(cd["min_z"]) - 0.5
			var cmax_z: float = float(cd["max_z"]) + 0.5
			for b_v: Variant in cd.get("buildings", []) as Array:
				var b: Array = b_v as Array
				total_bldg += 1
				if absf(float(b[0])) > 2048.0 or absf(float(b[1])) > 2048.0 or float(b[4]) <= 0.0:
					oob_bldg += 1
				if String(cd.get("district", "")) == "downtown" and float(b[4]) >= 60.0:
					downtown_tall += 1
			var bp: Dictionary = cd.get("building_polys", {}) as Dictionary
			if not bp.is_empty():
				poly_chunks += 1
				total_polys += bp.size()
				if sample_poly_coord.x < 0 and cx >= 6 and cx <= 10 and cz >= 6 and cz <= 10:
					sample_poly_coord = Vector2i(cx, cz)
			total_lm += (cd.get("landmarks_3d", []) as Array).size()
			if String(cd.get("district", "")) == "downtown":
				for lm_v: Variant in cd.get("landmarks_3d", []) as Array:
					var lm: Array = lm_v as Array
					if lm.size() >= 10 and float(lm[8]) >= 60.0:
						downtown_tall += 1
			for r_v: Variant in cd.get("roads", []) as Array:
				var r: Array = r_v as Array
				total_roads += 1
				var x0: float = float(r[0]); var z0: float = float(r[1])
				var x1: float = float(r[2]); var z1: float = float(r[3])
				if Vector2(x1 - x0, z1 - z0).length() < 0.8 or x0 < cmin_x or x0 > cmax_x or x1 < cmin_x or x1 > cmax_x or z0 < cmin_z or z0 > cmax_z or z1 < cmin_z or z1 > cmax_z:
					bad_roads += 1
				if absf(x0 - float(cd["min_x"])) < 0.2 or absf(x0 - float(cd["max_x"])) < 0.2 or absf(z0 - float(cd["min_z"])) < 0.2 or absf(z0 - float(cd["max_z"])) < 0.2:
					border_edges += 1
				if _dist_pt_seg(0.0, -24.5, x0, z0, x1, z1) < 15.0:
					garage_road_hits += 1

	_check(oob_bldg == 0, "Zero out-of-bounds or invalid-height buildings (%d)" % oob_bldg)
	_check(bad_roads == 0, "All clipped road segments strictly inside chunk borders (%d bad of %d)" % [bad_roads, total_roads])
	_check(garage_road_hits == 0, "Zero roads slice through Salim's Garage footprint (%d hits)" % garage_road_hits)
	_check(border_edges >= 400, "Strong cross-chunk road border stitching (%d border vertices)" % border_edges)
	_check(total_bldg >= 1400 and total_lm >= 500, "Balanced city population (buildings=%d, landmarks_3d=%d)" % [total_bldg, total_lm])
	_check(total_polys >= 200 and poly_chunks >= 50, "Real concave OpenCities building footprints preserved (%d polys / %d chunks)" % [total_polys, poly_chunks])
	_check(downtown_tall >= 4, "Downtown Dubai core contains real tall towers >= 60m (%d)" % downtown_tall)

	var ps: PackedScene = load("res://src/world/test_arena.tscn") as PackedScene
	var arena: Node3D = ps.instantiate() as Node3D
	root.add_child(arena)
	for _i: int in range(25):
		await physics_frame

	var spire: Node3D = arena.get_node_or_null("CityBlocks/NovaraSpire") as Node3D
	_check(spire != null and spire.get_child_count() >= 26, "NovaraSpire with night light bands mounted (%d parts)" % (spire.get_child_count() if spire != null else 0))

	var ws: Node = arena.get_node_or_null("CityBlocks/WorldStreamer")
	_check(ws != null, "WorldStreamer active")
	if ws != null:
		var graph: Object = ws.call("get_sidewalk_graph") as Object
		var gs: Dictionary = graph.call("get_stats") as Dictionary if graph != null else {}
		_check(int(gs.get("nodes", 0)) >= 200 and int(gs.get("edges", 0)) >= 200, "SidewalkNavGraph populated (nodes=%d, edges=%d)" % [int(gs.get("nodes", 0)), int(gs.get("edges", 0))])

		var c88: Node = ws.get_node_or_null("StreamedChunks/Chunk_8_8")
		var aprons_ok: bool = false
		if c88 != null:
			var ap: MeshInstance3D = c88.get_node_or_null("IntersectionAprons") as MeshInstance3D
			if ap != null and ap.material_override is ShaderMaterial:
				var sm: ShaderMaterial = ap.material_override as ShaderMaterial
				aprons_ok = float(sm.get_shader_parameter("gutter_strength")) <= 0.01 and float(sm.get_shader_parameter("markings_enabled")) <= 0.01
		_check(c88 != null and c88.get_node_or_null("Roads") != null and c88.get_node_or_null("SidewalkColliders") != null and aprons_ok, "RoadRibbonBuilder & zero-gutter plain aprons built on Chunk_8_8")

		# Verify HLOD park lawn sits strictly BELOW road surface (0.044m)
		var hlod: Node = ws.call("get_hlod")
		var max_park_top: float = float(hlod.call("get_max_park_top_y")) if hlod != null else -1.0
		_check(max_park_top > -1.0 and max_park_top < 0.035, "NovaraParkLawns strictly below roads (top=%.3fm < 0.044m)" % max_park_top)

		# Verify real concave polygon building meshes built when streaming a polygon chunk
		var poly_world: Vector3 = Vector3(-2048.0 + (float(sample_poly_coord.x) + 0.5) * 256.0, 0.1, -2048.0 + (float(sample_poly_coord.y) + 0.5) * 256.0)
		ws.call("ensure_area_loaded", poly_world)
		await process_frame
		var c_poly: Node = ws.get_node_or_null("StreamedChunks/Chunk_%d_%d" % [sample_poly_coord.x, sample_poly_coord.y])
		var has_poly_mesh: bool = false
		if c_poly != null:
			for ch: Node in c_poly.get_children():
				if ch.name.begins_with("PolyBldgs_"):
					has_poly_mesh = true
					break
		_check(has_poly_mesh, "Extruded concave PolyBldgs mesh active on Chunk_%d_%d" % [sample_poly_coord.x, sample_poly_coord.y])

		# Verify ground/road continuity & clear garage corridor via physics raycasts
		ws.call("ensure_area_loaded", Vector3(0.0, 0.1, 0.0))
		await physics_frame
		var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
		var ground_gaps: int = 0
		for rz: float in [-220.0, -140.0, -60.0, 0.0, 60.0, 140.0, 220.0]:
			var qg: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(0.0, 12.0, rz), Vector3(0.0, -3.0, rz), 1)
			var hg: Dictionary = space.intersect_ray(qg)
			if hg.is_empty() or (hg["position"] as Vector3).y < -0.2 or (hg["position"] as Vector3).y > 0.35:
				ground_gaps += 1
		_check(ground_gaps == 0, "Zero ground drops or blockers along central corridor (-220..+220m, bad=%d)" % ground_gaps)
		var q_cor: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.1, -14.0), Vector3(0.0, 1.1, 18.0), 1)
		_check(space.intersect_ray(q_cor).is_empty(), "Garage forecourt corridor unobstructed by invisible colliders")

		# Verify 3-time lighting (12:00 / 18:30 / 22:30) + bounded StreetLightPool
		var dnc: Node = arena.call("get_day_night_cycle")
		var lp: Node = arena.get_node_or_null("StreetLightPool")
		var env: Environment = (arena.get_node_or_null("WorldEnvironment") as WorldEnvironment).environment
		if dnc != null and lp != null:
			dnc.call("set_time_hour", 12.0)
			lp.call("force_refresh_at", Vector3(0.0, 1.0, 10.0))
			var day_lights: int = int(lp.call("get_active_light_count"))
			dnc.call("set_time_hour", 18.5)
			var sunset_amb: float = env.ambient_light_energy
			dnc.call("set_time_hour", 22.5)
			lp.call("force_refresh_at", Vector3(0.0, 1.0, 10.0))
			var night_lights: int = int(lp.call("get_active_light_count"))
			var night_amb: float = env.ambient_light_energy
			_check(day_lights == 0 and night_lights > 0 and night_lights <= 6 and night_amb >= 0.60 and sunset_amb >= 0.50,
				"3-phase lighting & StreetLightPool healthy (day=%d, night=%d<=6, night_amb=%.2f)" % [day_lights, night_lights, night_amb])

		var gfx: Node = arena.call("get_graphics_settings")
		if gfx != null and lp != null:
			gfx.call("apply_preset", "low")
			lp.call("force_refresh_at", Vector3(0.0, 1.0, 10.0))
			var low_l: int = int(lp.call("get_active_light_count"))
			var low_r: int = int(ws.get("load_radius_chunks"))
			_check(low_l <= 2 and low_r == 1, "Performance preset bounds lights (%d<=2) & radius (%d==1)" % [low_l, low_r])
			gfx.call("apply_preset", "medium")

		var st_before: Dictionary = ws.call("get_streaming_stats") as Dictionary
		ws.call("ensure_area_loaded", Vector3(1415.0, 0.1, -220.0))
		ws.call("ensure_area_loaded", Vector3(0.0, 0.1, 14.0))
		for _j: int in range(12):
			await process_frame
		var st_after: Dictionary = ws.call("get_streaming_stats") as Dictionary
		_check(int(st_after.get("loaded_chunks", 0)) > 0 and int(st_before.get("duplicate_load_attempts", 0)) == 0, "Streaming load/unload cycle clean (loaded=%d, dup=%d)" % [int(st_after.get("loaded_chunks", 0)), int(st_before.get("duplicate_load_attempts", 0))])

	var static_mb: float = Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	print("  [INFO] Static RAM after load/cycle: %.1f MB" % static_mb)
	arena.queue_free()
	await process_frame
	print("=== Dubai City Test Summary: %d PASSED / %d FAILED ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
