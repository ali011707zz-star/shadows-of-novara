class_name DubaiArchitecture
extends RefCounted
## Modular Gulf-futuristic architectural generator for Dubai-inspired Novara (v0.17.0).
## Adds stepped tower podiums, upper setbacks, architectural crowns/fins, curtain-wall
## mullions, and the iconic central Novara Spire monument using minimal shared materials.

static var _mat_glass: StandardMaterial3D = null
static var _mat_silver: StandardMaterial3D = null
static var _mat_stone: StandardMaterial3D = null
static var _mat_crown_light: StandardMaterial3D = null

static func _ensure_mats() -> void:
	if _mat_glass == null:
		_mat_glass = StandardMaterial3D.new()
		_mat_glass.albedo_color = Color(0.14, 0.28, 0.40)
		_mat_glass.metallic = 0.78
		_mat_glass.roughness = 0.14
	if _mat_silver == null:
		_mat_silver = StandardMaterial3D.new()
		_mat_silver.albedo_color = Color(0.80, 0.82, 0.85)
		_mat_silver.metallic = 0.72
		_mat_silver.roughness = 0.30
	if _mat_stone == null:
		_mat_stone = StandardMaterial3D.new()
		_mat_stone.albedo_color = Color(0.86, 0.80, 0.70)
		_mat_stone.metallic = 0.04
		_mat_stone.roughness = 0.84
	if _mat_crown_light == null:
		_mat_crown_light = StandardMaterial3D.new()
		_mat_crown_light.albedo_color = Color(0.95, 0.96, 1.0)
		_mat_crown_light.emission_enabled = true
		_mat_crown_light.emission = Color(0.92, 0.88, 0.78)
		_mat_crown_light.emission_energy_multiplier = 2.0

## Populates stepped podiums, setbacks, fins & crowns into caller MultiMesh arrays.
static func collect_tower_tiers(
	cx: float,
	cz: float,
	bw: float,
	bd: float,
	bh: float,
	rot_b: Basis,
	style: String,
	roof_type: int,
	detail_scale: float,
	podiums: Array[Transform3D],
	setbacks: Array[Transform3D],
	crowns: Array[Transform3D],
	fins: Array[Transform3D],
	spires: Array[Transform3D],
	parapets: Array[Transform3D]
) -> void:
	# Wide glazed/travertine retail podium anchors tall towers onto the street cleanly.
	if bh >= 32.0 and bw >= 10.0 and bd >= 10.0:
		var pod_h: float = clampf(bh * 0.14, 5.8, 12.5)
		podiums.append(Transform3D(rot_b.scaled(Vector3(bw + 2.4, pod_h, bd + 2.4)), Vector3(cx, pod_h * 0.5, cz)))

	# Stepped upper shaft breaks rectangular silhouettes across Downtown & Business Bay.
	var top_y: float = bh
	if bh >= 42.0 and (roof_type == 1 or roof_type == 3):
		var tier_h: float = clampf(bh * 0.20, 8.0, 28.0)
		var tw: float = bw * 0.70
		var td: float = bd * 0.70
		setbacks.append(Transform3D(rot_b.scaled(Vector3(tw, tier_h, td)), Vector3(cx, bh + tier_h * 0.5, cz)))
		parapets.append(Transform3D(rot_b.scaled(Vector3(tw + 0.6, 0.65, td + 0.6)), Vector3(cx, bh + tier_h + 0.3, cz)))
		top_y = bh + tier_h

	# Vertical curtain-wall architectural fins on glass/steel office towers (nearby detail).
	if detail_scale >= 0.72 and bh >= 24.0 and (style == "glass_tower" or style == "steel_office"):
		for s: float in [-0.32, 0.32]:
			var off_f: Vector3 = rot_b * Vector3(bw * s, 0.0, bd * 0.5 + 0.22)
			fins.append(Transform3D(rot_b.scaled(Vector3(0.45, bh * 0.96, 0.55)), Vector3(cx + off_f.x, bh * 0.48, cz + off_f.z)))

	# Distinct Gulf skyline roof crowns (slanted crown frame, twin fins, or stepped spire).
	if roof_type == 3 and top_y >= 34.0:
		var crown_h: float = clampf(bh * 0.08, 3.8, 9.5)
		var cw: float = maxf(bw * 0.58, 5.0)
		var cd: float = maxf(bd * 0.20, 1.4)
		for side: float in [-1.0, 1.0]:
			var off_c: Vector3 = rot_b * Vector3(0.0, 0.0, side * bd * 0.26)
			crowns.append(Transform3D(rot_b.scaled(Vector3(cw, crown_h, cd)), Vector3(cx + off_c.x, top_y + crown_h * 0.5, cz + off_c.z)))
	elif roof_type == 2 and top_y >= 38.0:
		spires.append(Transform3D(rot_b.scaled(Vector3(bw * 0.28, 7.5, bd * 0.28)), Vector3(cx, top_y + 3.75, cz)))
		spires.append(Transform3D(rot_b.scaled(Vector3(0.75, 16.5, 0.75)), Vector3(cx, top_y + 15.0, cz)))

## Builds Novara's original central monumental landmark: stepped 3-wing glass & silver Spire
## rising 320m over the Downtown lakefront plaza (visible across the entire 4x4km city!).
static func spawn_novara_spire(parent: Node3D, world_pos: Vector3 = Vector3(298.0, 0.0, -341.0)) -> Node3D:
	_ensure_mats()
	var root: Node3D = Node3D.new()
	root.name = "NovaraSpire"
	root.position = world_pos

	# Grand travertine podium plaza + reflecting base collar
	_add_prism(root, "SpirePlaza", Vector3(0.0, 0.55, 0.0), Vector3(72.0, 1.1, 72.0), 0.0, _mat_stone, true)
	_add_cyl(root, "PodiumRing", Vector3(0.0, 4.5, 0.0), 26.0, 29.0, 9.0, 12, _mat_silver, true)

	# 3-wing spiraling stepped Gulf skyscraper silhouette (original Novara design)
	var tiers: Array = [
		[18.5, 16.0, 42.0, 30.0, 0.0],
		[14.8, 12.6, 56.0, 79.0, 22.0],
		[11.4, 9.6, 54.0, 134.0, 48.0],
		[8.4, 6.8, 48.0, 185.0, 76.0],
		[5.6, 4.2, 42.0, 230.0, 104.0],
		[3.2, 1.9, 36.0, 269.0, 132.0],
	]
	for ti: int in range(tiers.size()):
		var t: Array = tiers[ti] as Array
		var r_top: float = float(t[1])
		var r_bot: float = float(t[0])
		var h: float = float(t[2])
		var yc: float = float(t[3])
		var ang: float = deg_to_rad(float(t[4]))
		# Central glass core
		_add_cyl(root, "Core_%d" % ti, Vector3(0.0, yc, 0.0), r_top, r_bot, h, 9, _mat_glass, ti == 0)
		# Three radiating silver-clad buttress wings per setback tier
		for wi: int in range(3):
			var wa: float = ang + float(wi) * (TAU / 3.0)
			var dist: float = r_bot * 0.72
			var wpos: Vector3 = Vector3(cos(wa) * dist, yc - 2.0, sin(wa) * dist)
			_add_prism(root, "Wing_%d_%d" % [ti, wi], wpos, Vector3(r_bot * 1.15, h * 0.96, r_bot * 0.42), -wa, _mat_silver, false)

	# Upper needle mast + crisp warm aviation beacon crown (no neon spam!)
	_add_cyl(root, "SpireNeedle", Vector3(0.0, 306.0, 0.0), 0.25, 1.6, 42.0, 8, _mat_silver, false)
	var beacon: MeshInstance3D = MeshInstance3D.new()
	beacon.name = "SpireCrownLight"
	var bm: SphereMesh = SphereMesh.new()
	bm.radius = 1.45
	bm.height = 2.9
	beacon.mesh = bm
	beacon.material_override = _mat_crown_light
	beacon.position = Vector3(0.0, 327.0, 0.0)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beacon)

	parent.add_child(root)
	return root

static func _add_prism(parent: Node3D, nm: String, pos: Vector3, sz: Vector3, yaw_rad: float, mat: Material, collide: bool) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	var b: BoxMesh = BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation = Vector3(0.0, yaw_rad, 0.0)
	mi.visibility_range_end = 2600.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pos.y < 140.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.position = pos
		sb.rotation = Vector3(0.0, yaw_rad, 0.0)
		sb.add_child(cs)
		parent.add_child(sb)

static func _add_cyl(parent: Node3D, nm: String, pos: Vector3, r_top: float, r_bot: float, h: float, segs: int, mat: Material, collide: bool) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = 2600.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if h > 10.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if collide:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		var sh: CylinderShape3D = CylinderShape3D.new()
		sh.radius = r_bot
		sh.height = h
		cs.shape = sh
		sb.position = pos
		sb.add_child(cs)
		parent.add_child(sb)
