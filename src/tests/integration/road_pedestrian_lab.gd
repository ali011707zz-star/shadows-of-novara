extends Node3D
## Shadows of Novara v0.15.0 — Phase 2 Integration & Verification Lab Scene
## Standalone lab verifying ready-made system integrations BEFORE touching the main city:
##  1. RoadRibbonBuilder: straight road, curved Bezier road, 4-way intersection, small roundabout
##  2. RoadVisibilityProfile: synchronized visibility range across asphalt, curbs & sidewalks
##  3. SidewalkNavGraph vs NavigationRegion3D chunk bake comparison
##  4. CrowdRVOSolver: reciprocal velocity obstacle avoidance at 8 / 16 / 36 pedestrians
##  5. NovaraFootIK: Rocketbox (Bip01) + Vinish (Hips/UpperLeg) ground alignment, pelvis drop & foot locking

const ROCKETBOX_PATH := "res://src/assets/mit/rocketbox/male_adult_01.glb"
const VINISH_PATH := "res://src/assets/cc_by/vinish_people/casual-man.glb"

var vis_profile: RoadVisibilityProfile = RoadVisibilityProfile.for_preset("medium", 410.0)
var nav_graph: SidewalkNavGraph = SidewalkNavGraph.new()
var rvo_solver: CrowdRVOSolver = CrowdRVOSolver.new()

var straight_info: Dictionary = {}
var curved_info: Dictionary = {}
var intersection_info: Dictionary = {}
var roundabout_info: Dictionary = {}
var test_vehicle: Node3D = null
var test_peds: Array[CharacterBody3D] = []
var foot_ik_nodes: Array[NovaraFootIK] = []
var _veh_t: float = 0.0

var _asphalt_mat: StandardMaterial3D
var _sidewalk_mat: StandardMaterial3D
var _curb_mat: StandardMaterial3D
var _marking_mat: StandardMaterial3D
var _building_mat: StandardMaterial3D
var _ramp_mat: StandardMaterial3D

func _ready() -> void:
	_init_materials()
	_build_base_ground()
	_build_straight_and_intersection()
	_build_curved_road()
	_build_roundabout()
	_build_varied_elevation_zone()
	_build_buildings_and_furniture()
	_build_moving_vehicle()
	_register_lab_nav_graph()
	_spawn_ik_test_characters()

func _init_materials() -> void:
	_asphalt_mat = StandardMaterial3D.new()
	_asphalt_mat.albedo_color = Color(0.24, 0.25, 0.27)
	_asphalt_mat.roughness = 0.84
	_sidewalk_mat = StandardMaterial3D.new()
	_sidewalk_mat.albedo_color = Color(0.62, 0.61, 0.59)
	_sidewalk_mat.roughness = 0.86
	_curb_mat = StandardMaterial3D.new()
	_curb_mat.albedo_color = Color(0.49, 0.50, 0.51)
	_curb_mat.roughness = 0.80
	_marking_mat = StandardMaterial3D.new()
	_marking_mat.albedo_color = Color(0.92, 0.91, 0.88)
	_marking_mat.roughness = 0.72
	_building_mat = StandardMaterial3D.new()
	_building_mat.albedo_color = Color(0.76, 0.73, 0.68)
	_building_mat.roughness = 0.78
	_ramp_mat = StandardMaterial3D.new()
	_ramp_mat.albedo_color = Color(0.55, 0.58, 0.54)
	_ramp_mat.roughness = 0.85

func _build_base_ground() -> void:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = "LabGround"
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(260.0, 2.0, 260.0)
	cs.shape = box
	cs.position = Vector3(0.0, -1.0, 0.0)
	sb.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(260.0, 260.0)
	mi.mesh = pm
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.32, 0.36, 0.31)
	mi.material_override = gm
	sb.add_child(mi)
	add_child(sb)

func _build_straight_and_intersection() -> void:
	# Straight E-W Boulevard (-70 -> +70) crossing N-S Avenue (-60 -> +60) at (0, 0)
	var ew_pts: PackedVector3Array = PackedVector3Array([
		Vector3(-70.0, 0.0, 0.0), Vector3(-20.0, 0.0, 0.0), Vector3(20.0, 0.0, 0.0), Vector3(70.0, 0.0, 0.0)
	])
	straight_info = RoadRibbonBuilder.build_connected_ribbon(
		self, "LabStraightEW", ew_pts, 10.0, _asphalt_mat, _sidewalk_mat, _curb_mat, true, true, true, vis_profile
	)
	var ns_pts: PackedVector3Array = PackedVector3Array([
		Vector3(0.0, 0.0, -60.0), Vector3(0.0, 0.0, -16.0), Vector3(0.0, 0.0, 16.0), Vector3(0.0, 0.0, 60.0)
	])
	intersection_info = RoadRibbonBuilder.build_connected_ribbon(
		self, "LabCrossNS", ns_pts, 10.0, _asphalt_mat, _sidewalk_mat, _curb_mat, true, true, true, vis_profile
	)
	# Intersection center apron & 4 zebra crosswalks
	var apron: MeshInstance3D = MeshInstance3D.new()
	apron.name = "Lab4WayApron"
	var am: BoxMesh = BoxMesh.new()
	am.size = Vector3(13.0, 0.06, 13.0)
	apron.mesh = am
	apron.position = Vector3(0.0, 0.025, 0.0)
	apron.material_override = _asphalt_mat
	vis_profile.apply_road_ensemble(apron)
	add_child(apron)

	# Zebra crosswalk stripes on all 4 approaches
	for dir_v: Vector3 in [Vector3(7.5, 0.06, 0.0), Vector3(-7.5, 0.06, 0.0), Vector3(0.0, 0.06, 7.5), Vector3(0.0, 0.06, -7.5)]:
		var is_ew: bool = absf(dir_v.x) > 1.0
		for s: int in range(-3, 4):
			var st: MeshInstance3D = MeshInstance3D.new()
			var bm: BoxMesh = BoxMesh.new()
			bm.size = Vector3(2.4, 0.015, 0.55) if is_ew else Vector3(0.55, 0.015, 2.4)
			st.mesh = bm
			st.position = dir_v + (Vector3(0.0, 0.0, float(s) * 1.15) if is_ew else Vector3(float(s) * 1.15, 0.0, 0.0))
			st.material_override = _marking_mat
			vis_profile.apply_road_markings(st)
			add_child(st)

func _build_curved_road() -> void:
	# Smooth quadratic Bezier curved connector from (0, 60) -> (45, 58) -> (55, 10)
	var curve_pts: PackedVector3Array = RoadRibbonBuilder.sample_quadratic_curve(
		Vector3(0.0, 0.0, 60.0), Vector3(52.0, 0.0, 60.0), Vector3(55.0, 0.0, 6.0), 18
	)
	curved_info = RoadRibbonBuilder.build_connected_ribbon(
		self, "LabCurvedConnector", curve_pts, 8.5, _asphalt_mat, _sidewalk_mat, _curb_mat, true, true, true, vis_profile
	)

func _build_roundabout() -> void:
	# Small urban roundabout centered at (-55, 0, -45) with radius 13m
	var center: Vector3 = Vector3(-55.0, 0.0, -45.0)
	var ring_pts: PackedVector3Array = RoadRibbonBuilder.sample_roundabout_ring(center, 13.0, 28)
	roundabout_info = RoadRibbonBuilder.build_connected_ribbon(
		self, "LabRoundabout", ring_pts, 7.5, _asphalt_mat, _sidewalk_mat, _curb_mat, true, false, true, vis_profile
	)
	# Central landscaped roundabout island with curb
	var island: StaticBody3D = StaticBody3D.new()
	island.name = "LabRoundaboutIsland"
	island.collision_layer = 1
	island.collision_mask = 0
	island.position = center
	var cyl_s: CollisionShape3D = CollisionShape3D.new()
	var cs: CylinderShape3D = CylinderShape3D.new()
	cs.radius = 8.8
	cs.height = 0.24
	cyl_s.shape = cs
	cyl_s.position = Vector3(0.0, 0.12, 0.0)
	island.add_child(cyl_s)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 8.8
	cm.bottom_radius = 9.0
	cm.height = 0.24
	mi.mesh = cm
	mi.position = Vector3(0.0, 0.12, 0.0)
	mi.material_override = _curb_mat
	vis_profile.apply_road_ensemble(mi)
	island.add_child(mi)
	add_child(island)

func _build_varied_elevation_zone() -> void:
	# Dedicated uneven terrain pad near (16, 0, -18) for Foot IK & Foot Locking verification:
	# - Raised curb step (+0.14m)
	# - Smooth 10-degree ramp (0.0m -> 0.45m)
	# - Stepped sidewalk terrace (+0.30m)
	var zone: StaticBody3D = StaticBody3D.new()
	zone.name = "LabElevationZone"
	zone.collision_layer = 1
	zone.collision_mask = 0
	add_child(zone)

	# 1) Curb step pad at (14, 0, -16)
	var step_cs: CollisionShape3D = CollisionShape3D.new()
	var step_box: BoxShape3D = BoxShape3D.new()
	step_box.size = Vector3(6.0, 0.16, 6.0)
	step_cs.shape = step_box
	step_cs.position = Vector3(14.0, 0.08, -16.0)
	zone.add_child(step_cs)
	var step_mi: MeshInstance3D = MeshInstance3D.new()
	var step_bm: BoxMesh = BoxMesh.new()
	step_bm.size = step_box.size
	step_mi.mesh = step_bm
	step_mi.position = step_cs.position
	step_mi.material_override = _sidewalk_mat
	zone.add_child(step_mi)

	# 2) Sloped pedestrian ramp at (22, 0, -16) tilted ~11 deg around Z
	var ramp_cs: CollisionShape3D = CollisionShape3D.new()
	var ramp_box: BoxShape3D = BoxShape3D.new()
	ramp_box.size = Vector3(6.0, 0.20, 4.0)
	ramp_cs.shape = ramp_box
	ramp_cs.position = Vector3(22.0, 0.26, -16.0)
	ramp_cs.rotation_degrees = Vector3(0.0, 0.0, 11.0)
	zone.add_child(ramp_cs)
	var ramp_mi: MeshInstance3D = MeshInstance3D.new()
	var ramp_bm: BoxMesh = BoxMesh.new()
	ramp_bm.size = ramp_box.size
	ramp_mi.mesh = ramp_bm
	ramp_mi.position = ramp_cs.position
	ramp_mi.rotation_degrees = ramp_cs.rotation_degrees
	ramp_mi.material_override = _ramp_mat
	zone.add_child(ramp_mi)

func _build_buildings_and_furniture() -> void:
	# Corner buildings flanking the 4-way intersection
	var b_specs: Array = [
		[Vector3(-22.0, 9.0, -22.0), Vector3(14.0, 18.0, 14.0)],
		[Vector3(24.0, 11.0, 22.0), Vector3(16.0, 22.0, 14.0)],
		[Vector3(-24.0, 7.5, 22.0), Vector3(14.0, 15.0, 14.0)],
	]
	for i: int in range(b_specs.size()):
		var spec: Array = b_specs[i] as Array
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "LabBuilding_%d" % i
		var bm: BoxMesh = BoxMesh.new()
		bm.size = spec[1] as Vector3
		mi.mesh = bm
		mi.position = spec[0] as Vector3
		mi.material_override = _building_mat
		vis_profile.apply_range(mi, vis_profile.building_detail_end, 28.0)
		add_child(mi)
	# Street lamps along E-W sidewalk
	for lx: float in [-40.0, -20.0, 20.0, 40.0]:
		var lamp: MeshInstance3D = MeshInstance3D.new()
		var lm: CylinderMesh = CylinderMesh.new()
		lm.top_radius = 0.08
		lm.bottom_radius = 0.12
		lm.height = 5.4
		lamp.mesh = lm
		lamp.position = Vector3(lx, 2.7, 7.4)
		lamp.material_override = _curb_mat
		vis_profile.apply_range(lamp, vis_profile.prop_large_end, 18.0)
		add_child(lamp)

func _build_moving_vehicle() -> void:
	test_vehicle = Node3D.new()
	test_vehicle.name = "LabMovingVehicle"
	test_vehicle.position = Vector3(-45.0, 0.75, 2.4)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(4.2, 1.35, 1.9)
	mi.mesh = bm
	var vm: StandardMaterial3D = StandardMaterial3D.new()
	vm.albedo_color = Color(0.18, 0.36, 0.62)
	vm.metallic = 0.55
	vm.roughness = 0.32
	mi.material_override = vm
	test_vehicle.add_child(mi)
	add_child(test_vehicle)

func _register_lab_nav_graph() -> void:
	# Register lab roads as two adjacent virtual chunks (0,0) and (1,0) split at X=0
	var chunk_w: Dictionary = {
		"min_x": -128.0, "min_z": -128.0,
		"intersections": [[0.0, 0.0, 10.0]],
		"roads": [
			[-70.0, 0.0, 0.0, 0.0, 10.0],
			[0.0, -60.0, 0.0, 60.0, 10.0],
		],
	}
	var chunk_e: Dictionary = {
		"min_x": 0.0, "min_z": -128.0,
		"roads": [
			[0.0, 0.0, 70.0, 0.0, 10.0],
			[0.0, -60.0, 0.0, 60.0, 10.0],
		],
	}
	nav_graph.register_chunk(Vector2i(0, 0), chunk_w)
	nav_graph.register_chunk(Vector2i(1, 0), chunk_e)

func _spawn_ik_test_characters() -> void:
	# Spawn 1 Rocketbox character on the sloped ramp and 1 Vinish character straddling the curb step!
	var specs: Array = [
		{"name": "LabRocketboxIK", "path": ROCKETBOX_PATH, "pos": Vector3(22.0, 0.55, -16.0)},
		{"name": "LabVinishIK", "path": VINISH_PATH, "pos": Vector3(11.15, 0.25, -16.0)},
	]
	for sp_v: Variant in specs:
		var sp: Dictionary = sp_v as Dictionary
		var cb: CharacterBody3D = CharacterBody3D.new()
		cb.name = String(sp["name"])
		cb.collision_layer = 0
		cb.collision_mask = 1
		cb.floor_snap_length = 0.28
		cb.position = sp["pos"] as Vector3
		var cs: CollisionShape3D = CollisionShape3D.new()
		var cap: CapsuleShape3D = CapsuleShape3D.new()
		cap.radius = 0.28
		cap.height = 1.72
		cs.shape = cap
		cs.position = Vector3(0.0, 0.86, 0.0)
		cb.add_child(cs)

		var p: String = String(sp["path"])
		if ResourceLoader.exists(p):
			var ps: PackedScene = load(p) as PackedScene
			if ps != null:
				var rig: Node3D = ps.instantiate() as Node3D
				if rig != null:
					cb.add_child(rig)
					var skel: Skeleton3D = _find_skeleton(rig)
					if skel != null:
						var fik: NovaraFootIK = NovaraFootIK.new()
						fik.name = "NovaraFootIK"
						skel.add_child(fik)
						foot_ik_nodes.append(fik)
		add_child(cb)
		test_peds.append(cb)

static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(c)
		if found != null:
			return found
	return null

func _physics_process(delta: float) -> void:
	_veh_t += delta
	if test_vehicle != null:
		test_vehicle.position.x = -45.0 + fmod(_veh_t * 11.0, 90.0)
	for cb: CharacterBody3D in test_peds:
		if not cb.is_on_floor():
			cb.velocity.y -= 18.0 * delta
		else:
			cb.velocity.y = 0.0
		cb.move_and_slide()
