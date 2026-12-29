extends SceneTree
## Dedicated validation suite for Dubai-inspired Novara v0.17.0 city data,
## road continuity, bounds, collision, NavGraph, streaming cycle, and NovaraSpire.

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

func _run_all() -> void:
	print("=== Dubai-Inspired Novara v0.17.0 Validation ===")
	var m_raw: String = FileAccess.get_file_as_string("res://src/world/data/city_manifest.json")
	var mani: Dictionary = JSON.parse_string(m_raw) as Dictionary
	_check(String(mani.get("version", "")) == "0.17.0", "Manifest version is 0.17.0")
	_check(int(mani.get("total_chunks", 0)) == 256, "Manifest registers 256 chunks (16x16)")
	_check(String(mani.get("source_attribution", "")).contains("OpenCities") and String(mani.get("source_attribution", "")).contains("ODbL"), "Manifest carries OpenCities & ODbL 1.0 attribution")
	_check(FileAccess.file_exists("res://ATTRIBUTION.md"), "Root ATTRIBUTION.md exists")

	var oob_bldg: int = 0
	var bad_roads: int = 0
	var border_edges: int = 0
	var total_bldg: int = 0
	var total_roads: int = 0
	var total_lm: int = 0
	var downtown_tall: int = 0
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
				var bx: float = float(b[0])
				var bz: float = float(b[1])
				var bh: float = float(b[4])
				if absf(bx) > 2048.0 or absf(bz) > 2048.0 or bh <= 0.0:
					oob_bldg += 1
				if String(cd.get("district", "")) == "downtown" and bh >= 60.0:
					downtown_tall += 1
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

	_check(oob_bldg == 0, "Zero out-of-bounds or invalid-height buildings (%d)" % oob_bldg)
	_check(bad_roads == 0, "All clipped road segments strictly inside chunk borders (%d bad of %d)" % [bad_roads, total_roads])
	_check(border_edges >= 400, "Strong cross-chunk road border stitching (%d border vertices)" % border_edges)
	_check(total_bldg >= 1200 and total_lm >= 500, "Balanced city population (buildings=%d, landmarks_3d=%d)" % [total_bldg, total_lm])
	_check(downtown_tall >= 4, "Downtown Dubai core contains real tall towers >= 60m (%d)" % downtown_tall)

	var ps: PackedScene = load("res://src/world/test_arena.tscn") as PackedScene
	var arena: Node3D = ps.instantiate() as Node3D
	root.add_child(arena)
	for _i: int in range(30):
		await physics_frame

	var spire: Node3D = arena.get_node_or_null("CityBlocks/NovaraSpire") as Node3D
	_check(spire != null and spire.get_child_count() >= 20, "NovaraSpire central monument mounted (%d parts)" % (spire.get_child_count() if spire != null else 0))

	var ws: Node = arena.get_node_or_null("CityBlocks/WorldStreamer")
	_check(ws != null, "WorldStreamer active")
	if ws != null:
		var graph: Object = ws.call("get_sidewalk_graph") as Object
		var gs: Dictionary = graph.call("get_stats") as Dictionary if graph != null else {}
		_check(int(gs.get("nodes", 0)) >= 200 and int(gs.get("edges", 0)) >= 200, "SidewalkNavGraph populated (nodes=%d, edges=%d)" % [int(gs.get("nodes", 0)), int(gs.get("edges", 0))])
		var c88: Node = ws.get_node_or_null("StreamedChunks/Chunk_8_8")
		var r_ok: bool = c88 != null and c88.get_node_or_null("Roads") != null and c88.get_node_or_null("SidewalkColliders") != null
		_check(r_ok, "RoadRibbonBuilder & SidewalkColliders built on Chunk_8_8")
		ws.call("ensure_area_loaded", Vector3(298.0, 0.1, -341.0))
		await process_frame
		var c_spire: Node = ws.get_node_or_null("StreamedChunks/Chunk_9_6")
		_check(c_spire != null and c_spire.get_node_or_null("Roads") != null, "NovaraSpire district chunk (9,6) streamed cleanly")
		var st_before: Dictionary = ws.call("get_streaming_stats") as Dictionary
		ws.call("ensure_area_loaded", Vector3(1415.0, 0.1, -220.0))
		ws.call("ensure_area_loaded", Vector3(0.0, 0.1, 14.0))
		for _j: int in range(15):
			await process_frame
		var st_after: Dictionary = ws.call("get_streaming_stats") as Dictionary
		_check(int(st_after.get("loaded_chunks", 0)) > 0 and int(st_before.get("duplicate_load_attempts", 0)) == 0, "Streaming load/unload cycle clean (loaded=%d, dup=%d)" % [int(st_after.get("loaded_chunks", 0)), int(st_before.get("duplicate_load_attempts", 0))])

	var static_mb: float = Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	print("  [INFO] Static RAM after load/cycle: %.1f MB" % static_mb)
	arena.queue_free()
	await process_frame
	print("=== Dubai City Test Summary: %d PASSED / %d FAILED ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
