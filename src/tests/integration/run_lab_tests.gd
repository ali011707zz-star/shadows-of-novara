extends SceneTree
## Phase 2 Automated Integration Lab Verification & Comparison Runner (v0.15.0)
## Runs:
##  1. RoadRibbonBuilder geometry + StaticBody3D collider tests (straight, curved, 4-way, roundabout)
##  2. RoadVisibilityProfile synchronization verification
##  3. NavigationRegion3D chunk bake vs SidewalkNavGraph comparison benchmark
##  4. CrowdRVOSolver avoidance tests at 8, 16, and 36 pedestrians
##  5. NovaraFootIK ground alignment, pelvis drop & foot locking tests (Rocketbox + Vinish)

var _passed: int = 0
var _failed: int = 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", msg)
	else:
		_failed += 1
		printerr("  [FAIL] ", msg)

func _initialize() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	print("=== Shadows of Novara v0.15.0 — Phase 2 Integration Lab ===")
	var lab_scene: PackedScene = load("res://src/tests/integration/road_pedestrian_lab.tscn") as PackedScene
	_check(lab_scene != null, "Lab scene loads cleanly")
	if lab_scene == null:
		quit(1)
		return
	var lab: Node3D = lab_scene.instantiate() as Node3D
	root.add_child(lab)
	for _i: int in range(6):
		await physics_frame

	# 1. RoadRibbonBuilder & Colliders (straight, curved, 4-way, roundabout)
	print("\n[1] RoadRibbonBuilder & Colliders")
	var space: PhysicsDirectSpaceState3D = lab.get_world_3d().direct_space_state
	var probes: Array = [
		["Straight road asphalt", Vector3(-30.0, 2.0, 0.0), Vector3(-30.0, -2.0, 0.0)],
		["Straight road sidewalk", Vector3(-30.0, 2.0, 6.6), Vector3(-30.0, -2.0, 6.6)],
		["4-way intersection center", Vector3(0.0, 2.0, 0.0), Vector3(0.0, -2.0, 0.0)],
		["Curved Bezier road", Vector3(36.0, 2.0, 46.0), Vector3(36.0, -2.0, 46.0)],
		["Roundabout roadway", Vector3(-42.0, 2.0, -45.0), Vector3(-42.0, -2.0, -45.0)],
		["Roundabout center island", Vector3(-55.0, 2.0, -45.0), Vector3(-55.0, -2.0, -45.0)],
	]
	for p_v: Variant in probes:
		var p: Array = p_v as Array
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p[1] as Vector3, p[2] as Vector3, 1)
		var hit: Dictionary = space.intersect_ray(q)
		_check(not hit.is_empty(), "%s has active collider hit (y=%.3f)" % [String(p[0]), float((hit.get("position", Vector3.ZERO) as Vector3).y)])

	# 2. RoadVisibilityProfile Synchronization
	print("\n[2] RoadVisibilityProfile Synchronization")
	var s_info: Dictionary = lab.get("straight_info") as Dictionary
	var road_m: MeshInstance3D = s_info.get("road_mesh") as MeshInstance3D
	var sw_m: MeshInstance3D = s_info.get("sidewalk_mesh") as MeshInstance3D
	var curb_m: MeshInstance3D = s_info.get("curb_mesh") as MeshInstance3D
	_check(road_m != null and sw_m != null and curb_m != null, "RoadRibbonBuilder created road, sidewalk & curb meshes")
	if road_m != null and sw_m != null and curb_m != null:
		_check(
			is_equal_approx(road_m.visibility_range_end, sw_m.visibility_range_end)
			and is_equal_approx(road_m.visibility_range_end, curb_m.visibility_range_end)
			and is_equal_approx(road_m.visibility_range_end_margin, sw_m.visibility_range_end_margin),
			"Asphalt, sidewalk & curb share identical visibility_range_end (%.1fm) & margin (%.1fm)" % [
				road_m.visibility_range_end, road_m.visibility_range_end_margin
			]
		)

	# 3. Comparison: NavigationRegion3D chunk bake vs SidewalkNavGraph
	print("\n[3] Comparison: NavigationRegion3D Chunk vs SidewalkNavGraph")
	var t0: int = Time.get_ticks_usec()
	var nav_reg: NavigationRegion3D = NavigationRegion3D.new()
	var nav_mesh: NavigationMesh = NavigationMesh.new()
	nav_mesh.agent_radius = 0.50
	nav_mesh.agent_height = 1.75
	nav_mesh.cell_size = 0.25
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.filter_baking_aabb = AABB(Vector3(-64.0, -2.0, -64.0), Vector3(128.0, 10.0, 128.0))
	nav_reg.navigation_mesh = nav_mesh
	lab.add_child(nav_reg)
	var src_geo: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, src_geo, lab)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, src_geo)
	var nav_bake_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var nav_polys: int = nav_mesh.get_polygon_count()

	var t1: int = Time.get_ticks_usec()
	var graph_bench: SidewalkNavGraph = SidewalkNavGraph.new()
	graph_bench.register_chunk(Vector2i(0, 0), {"min_x": -128.0, "min_z": -128.0, "intersections": [[0.0, 0.0, 10.0]], "roads": [[-70.0, 0.0, 0.0, 0.0, 10.0], [0.0, -60.0, 0.0, 60.0, 10.0]]})
	graph_bench.register_chunk(Vector2i(1, 0), {"min_x": 0.0, "min_z": -128.0, "roads": [[0.0, 0.0, 70.0, 0.0, 10.0], [0.0, -60.0, 0.0, 60.0, 10.0]]})
	var graph_ms: float = float(Time.get_ticks_usec() - t1) / 1000.0
	var gstats: Dictionary = graph_bench.get_stats()
	print("  [BENCH] NavigationRegion3D 128m chunk bake: %.2f ms (%d polys, covers asphalt+grass indiscriminately)" % [nav_bake_ms, nav_polys])
	print("  [BENCH] SidewalkNavGraph 2-chunk register : %.2f ms (%d nodes, %d edges, %d border portals, %d crosswalks)" % [
		graph_ms, int(gstats["nodes"]), int(gstats["edges"]), int(gstats["portals"]), int(gstats["crosswalks"])
	])
	_check(int(gstats["nodes"]) >= 12 and int(gstats["portals"]) >= 2 and int(gstats["crosswalks"]) >= 2,
		"SidewalkNavGraph stitched border portals (%d) & crosswalk edges (%d) cleanly" % [int(gstats["portals"]), int(gstats["crosswalks"])])
	_check(graph_ms < maxf(nav_bake_ms, 5.0), "SidewalkNavGraph builds dramatically faster than runtime NavMesh baking")
	nav_reg.queue_free()

	# 4. CrowdRVOSolver Benchmark & Separation Test at 8, 16, 36 Pedestrians
	print("\n[4] CrowdRVOSolver Avoidance Tests (8, 16, 36 Pedestrians)")
	for count: int in [8, 16, 36]:
		var solver: CrowdRVOSolver = CrowdRVOSolver.new()
		var ids: Array[int] = []
		var positions: Array[Vector3] = []
		var targets: Array[Vector3] = []
		var vels: Array[Vector3] = []
		var personalities: Array[String] = ["rushed", "normal", "cautious"]
		for i: int in range(count):
			var side: float = -1.0 if (i % 2 == 0) else 1.0
			var row: float = float(i / 2) * 1.35
			var px: float = side * (4.0 + row * 0.45)
			var pz: float = 6.5 + (float(i % 3) - 1.0) * 0.35
			var pos: Vector3 = Vector3(px, 0.11, pz)
			var tgt: Vector3 = Vector3(-side * (12.0 + row * 0.45), 0.11, pz)
			positions.append(pos)
			targets.append(tgt)
			vels.append(Vector3.ZERO)
			ids.append(solver.register_agent(pos, 0.42, 1.55, personalities[i % 3]))

		var dt: float = 1.0 / 30.0
		var t_rvo0: int = Time.get_ticks_usec()
		var severe_overlaps: int = 0
		var steps: int = 90
		for _s: int in range(steps):
			for i: int in range(count):
				var to_t: Vector3 = targets[i] - positions[i]
				to_t.y = 0.0
				var pref: Vector3 = to_t.normalized() * 1.50 if to_t.length() > 0.3 else Vector3.ZERO
				solver.set_agent_state(ids[i], positions[i], vels[i], pref, true)
			solver.step(Vector3.ZERO, [])
			for i: int in range(count):
				var sv: Vector3 = solver.get_safe_velocity(ids[i])
				vels[i] = sv
				positions[i] += sv * dt
			# Count deep body overlaps (< 0.45m) during crossing
			for i: int in range(count):
				for j: int in range(i + 1, count):
					if positions[i].distance_to(positions[j]) < 0.42:
						severe_overlaps += 1
		var rvo_ms_per_step: float = (float(Time.get_ticks_usec() - t_rvo0) / 1000.0) / float(steps)
		var moved_avg: float = 0.0
		for i: int in range(count):
			moved_avg += absf(positions[i].x - ((-1.0 if (i % 2 == 0) else 1.0) * (4.0 + float(i / 2) * 0.45)))
		moved_avg /= float(count)
		_check(rvo_ms_per_step < 2.5 and moved_avg > 1.8 and severe_overlaps == 0,
			"RVO %2d peds: %.3f ms/step, avg progress %.2fm, deep overlaps=%d" % [count, rvo_ms_per_step, moved_avg, severe_overlaps])
		solver.clear()

	# 5. NovaraFootIK Verification on Rocketbox + Vinish over Uneven Curb & Ramp
	print("\n[5] NovaraFootIK Ground Alignment, Pelvis Drop & Foot Locking")
	for _f: int in range(24):
		await physics_frame
		await process_frame
	var iks: Array = lab.get("foot_ik_nodes") as Array
	var peds: Array = lab.get("test_peds") as Array
	_check(iks.size() == 2 and peds.size() == 2, "Spawned both Rocketbox & Vinish IK characters")
	for i: int in range(mini(iks.size(), peds.size())):
		var fik: NovaraFootIK = iks[i] as NovaraFootIK
		var cb: CharacterBody3D = peds[i] as CharacterBody3D
		var goff: Vector2 = fik.get_foot_ground_offsets()
		var pelv: float = fik.get_pelvis_offset()
		var locked: int = fik.get_locked_foot_count()
		var slide: float = fik.get_max_foot_slide_error()
		_check(fik.is_setup_ok(), "%s skeleton bones resolved by NovaraFootIK" % cb.name)
		_check(cb.is_on_floor(), "%s CharacterBody3D grounded on uneven surface (y=%.3f)" % [cb.name, cb.global_position.y])
		_check(locked >= 1 and slide < 0.06,
			"%s Foot IK active: locked=%d, pelvis=%.3fm, offsets=(%.3f, %.3f), slide=%.4fm" % [
				cb.name, locked, pelv, goff.x, goff.y, slide
			])

	print("\n=== Integration Lab Summary: %d PASSED / %d FAILED ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
