class_name HatchVisuals
extends RefCounted
## Universal Vehicle Mesh Adapter for all 35 CC BY 4.0 Novara vehicles:
## - Swaps vehicle GLB cleanly on non-default archetypes (all Vinish.dev + OVCS + Civic CC BY 4.0 models)
## - Automatically discovers & binds separate spinning/steering wheels (4, 6, and 8-wheel vehicles!)
## - Binds real hinged doors (Door_FL/Door_L, Door_FR/Door_R) & Steering_Wheel when present
## - Applies subtle clearcoat paint tinting, headlights/taillights, and flashing emergency roof beacons
## - Supports ultra-lightweight distant low-poly LOD proxy swap (~99 KB GLBs) for mobile traffic FPS!

static var _scene_cache: Dictionary = {}

static func _load_cached_scene(path: String) -> PackedScene:
	if path.is_empty():
		return null
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	if ps != null:
		_scene_cache[path] = ps
	return ps

static func setup(
	car_model: Node3D,
	wheel_visuals_root: Node3D,
	rays: Array[RayCast3D],
	wheel_radius: float,
	archetype: String = "hatch",
	paint_color: Color = Color(0.11, 0.17, 0.25)
) -> Dictionary:
	var result: Dictionary = {
		"car_model": car_model,
		"door_fl": null,
		"door_fr": null,
		"steer_wheel": null,
		"model_wheels": [] as Array[Node3D],
		"extra_wheels": [] as Array[Node3D],
		"taillight_mats": [] as Array[StandardMaterial3D],
		"headlight_mats": [] as Array[StandardMaterial3D],
		"police_red_mat": null,
		"police_blue_mat": null,
		"wheel_spin_axis": "x",
		"door_swing_sign": -1.0,
	}
	if car_model == null:
		return result

	if archetype != "hatch":
		var parent: Node = car_model.get_parent()
		var model_path: String = String(VehicleCatalog.MODEL_PATHS.get(archetype, VehicleCatalog.MODEL_PATHS["hatch"]))
		var ps: PackedScene = _load_cached_scene(model_path)
		if ps != null and parent != null:
			var swapped: Node3D = ps.instantiate() as Node3D
			swapped.name = "CarModel"
			# All Vinish.dev & OVCS CC-BY models face +Z in raw GLB -> rotate 180 deg to -Z Godot forward!
			swapped.rotation = Vector3(0.0, PI, 0.0)
			if archetype == "boat_yacht":
				swapped.scale = Vector3.ONE * 0.58
			elif archetype in ["air_business_jet", "air_fighter_jet"]:
				swapped.scale = Vector3.ONE * 0.78
			elif archetype == "air_police_heli":
				swapped.scale = Vector3.ONE * 0.85
			car_model.name = "OldCarModel"
			car_model.queue_free()
			parent.add_child(swapped)
			car_model = swapped
			result["car_model"] = car_model

	for c: Node in wheel_visuals_root.get_children():
		c.queue_free()

	if archetype == "sedan":
		_setup_ovcs_sedan(car_model, wheel_visuals_root, rays, wheel_radius, paint_color, result)
	elif archetype == "classic_muscle":
		_setup_body_car(car_model, archetype, result)
	else:
		_setup_vinish_vehicle(car_model, wheel_visuals_root, rays, wheel_radius, archetype, paint_color, result)

	_trim_vehicle_shadows(car_model)
	return result

static func _trim_vehicle_shadows(root: Node) -> void:
	var best_mi: MeshInstance3D = null
	var best_vol: float = -1.0
	var meshes: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			meshes.append(mi)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh != null:
				var sz: Vector3 = mi.mesh.get_aabb().size
				var vol: float = sz.x * sz.y * sz.z
				if vol > best_vol:
					best_vol = vol
					best_mi = mi
		for ch: Node in cur.get_children():
			stack.append(ch)
	if best_mi != null:
		best_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static func instantiate_lowpoly_lod(archetype: String) -> Node3D:
	var lp_path: String = VehicleCatalog.get_lowpoly_lod_path(archetype)
	var ps: PackedScene = _load_cached_scene(lp_path)
	if ps == null:
		return null
	var node: Node3D = ps.instantiate() as Node3D
	node.name = "LowPolyLOD"
	node.rotation = Vector3(0.0, PI, 0.0)
	node.visible = false
	for mi_n: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mi_n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

static func _find_first(root: Node, names: Array[String]) -> Node3D:
	for nm: String in names:
		var n: Node3D = root.find_child(nm, true, false) as Node3D
		if n != null:
			return n
	return null

static func _setup_vinish_vehicle(
	car_model: Node3D,
	wheel_visuals_root: Node3D,
	rays: Array[RayCast3D],
	wheel_radius: float,
	archetype: String,
	paint_color: Color,
	result: Dictionary
) -> void:
	# 1. Bind hinged doors & steering wheel across all Vinish naming conventions
	result["door_fl"] = _find_first(car_model, ["Door_FL", "Door_L", "Door_a"])
	result["door_fr"] = _find_first(car_model, ["Door_FR", "Door_R", "Door_b"])
	result["steer_wheel"] = _find_first(car_model, ["Steering_Wheel", "Cockpit_Steer", "Handlebar"])
	result["wheel_spin_axis"] = "x"
	# In Vinish GLBs (+Z forward, +X left), swinging FL door outward uses +Y rotation in GLB local space!
	result["door_swing_sign"] = 1.0

	# 2. Discover & bind 4 primary wheels (plus any extra axles on 6/8-wheel trucks)
	var fl_node: Node3D = _find_first(car_model, ["Wheel_FL", "Wheel_Front_L", "Wheel_1_Left", "Wheel_Front"])
	var fr_node: Node3D = _find_first(car_model, ["Wheel_FR", "Wheel_Front_R", "Wheel_1_Right"])
	var rl_node: Node3D = _find_first(car_model, ["Wheel_RL", "Wheel_Rear_L", "Wheel_2_Left", "Wheel_Rear"])
	var rr_node: Node3D = _find_first(car_model, ["Wheel_RR", "Wheel_Rear_R", "Wheel_2_Right"])
	var found_wheels: Array[Node3D] = [fl_node, fr_node, rl_node, rr_node]

	var bound_wheels: Array[Node3D] = []
	for i: int in range(mini(4, rays.size())):
		var src: Node3D = found_wheels[i]
		if src == null:
			continue
		# Extract wheel mesh(es) into a clean pivot under WheelVisuals positioned at the exact GLB wheel hub
		var pivot: Node3D = Node3D.new()
		pivot.name = "WheelPivot_%d" % i
		var hub_local: Vector3 = car_model.transform * src.position
		pivot.position = Vector3(hub_local.x, maxf(hub_local.y, wheel_radius * 0.85), hub_local.z)
		var spin_holder: Node3D = Node3D.new()
		spin_holder.name = "WheelMesh"
		spin_holder.rotation = Vector3(0.0, PI, 0.0)
		_clone_meshes_into(src, spin_holder)
		src.visible = false
		pivot.add_child(spin_holder)
		wheel_visuals_root.add_child(pivot)
		bound_wheels.append(pivot)

	result["model_wheels"] = bound_wheels

	# Extra axles for 6-wheel / 8-wheel heavy trucks (Fire Engine, Semi, Dump Truck)
	var extra_w: Array[Node3D] = []
	for extra_nm: String in ["Wheel_3_Left", "Wheel_3_Right", "Wheel_4_Left", "Wheel_4_Right"]:
		var ew: Node3D = car_model.find_child(extra_nm, true, false) as Node3D
		if ew != null:
			extra_w.append(ew)
	result["extra_wheels"] = extra_w

	# 3. Enhance PBR clearcoat on paint surfaces & locate emissive head/taillights
	var tail_mats: Array[StandardMaterial3D] = []
	var head_mats: Array[StandardMaterial3D] = []
	var apply_custom_paint: bool = (archetype in ["hatch", "luxury_saloon", "luxury_suv", "supercar", "grand_tourer", "hot_hatchback", "muscle", "retro_city"])
	for node: Node in car_model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		var vc: String = VehicleCatalog.get_vehicle_class(archetype)
		mi.visibility_range_end = 520.0 if (vc == "aircraft" or vc == "boat") else 220.0
		for s: int in range(mi.mesh.get_surface_count()):
			var m: Material = mi.mesh.surface_get_material(s)
			if not (m is StandardMaterial3D):
				continue
			var sm: StandardMaterial3D = m as StandardMaterial3D
			var mn: String = sm.resource_name.to_lower()
			if "paint" in mn or "body_color" in mn or "carpaint" in mn:
				var dup_p: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
				if apply_custom_paint:
					dup_p.albedo_color = paint_color
				dup_p.metallic = maxf(dup_p.metallic, 0.55)
				dup_p.roughness = clampf(dup_p.roughness, 0.16, 0.30)
				dup_p.clearcoat_enabled = true
				dup_p.clearcoat = 0.85
				dup_p.clearcoat_roughness = 0.08
				mi.set_surface_override_material(s, dup_p)
			elif "tail" in mn or "brake" in mn or "rear_light" in mn:
				var dup_t: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
				dup_t.emission_enabled = true
				dup_t.emission = Color(1.0, 0.10, 0.06)
				dup_t.emission_energy_multiplier = 0.5
				mi.set_surface_override_material(s, dup_t)
				tail_mats.append(dup_t)
			elif "headlight" in mn or "front_light" in mn:
				var dup_h: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
				dup_h.emission_enabled = true
				dup_h.emission = Color(1.0, 0.96, 0.84)
				dup_h.emission_energy_multiplier = 0.35
				mi.set_surface_override_material(s, dup_h)
				head_mats.append(dup_h)

	if (tail_mats.is_empty() or head_mats.is_empty()) and not (VehicleCatalog.get_vehicle_class(archetype) in ["boat", "aircraft", "motorcycle"]):
		var lamp_y: float = 0.72
		var fz: float = 2.25
		var rz: float = -2.25
		if archetype in ["fire_engine", "dump_truck", "show_semi", "box_truck", "school_bus"]:
			lamp_y = 0.95
			fz = 3.10
			rz = -3.10
		_attach_light_strips(car_model, Vector3(0.68, lamp_y, fz), Vector3(0.68, lamp_y, rz), result)
	else:
		result["taillight_mats"] = tail_mats
		result["headlight_mats"] = head_mats

	# 4. Flashing Emergency Roof Lightbar for Police, Ambulance, Fire Engine!
	if VehicleCatalog.is_emergency(archetype):
		var bar_y: float = 1.62 if archetype == "police" else (1.18 if archetype == "moto_police" else (2.15 if archetype == "air_police_heli" else (2.40 if VehicleCatalog.get_vehicle_class(archetype) == "swat" else (2.52 if archetype == "ambulance" else 2.98))))
		var bar_z: float = 0.10 if archetype == "police" else 1.20
		var red_m: StandardMaterial3D = _make_emissive(Color(0.95, 0.08, 0.08), Color(1.0, 0.08, 0.05), 3.6)
		var blue_m: StandardMaterial3D = _make_emissive(Color(0.08, 0.32, 0.98), Color(0.10, 0.42, 1.0), 3.6)
		_add_box_lamp(car_model, Vector3(-0.30, bar_y, bar_z), Vector3(0.42, 0.12, 0.22), red_m)
		_add_box_lamp(car_model, Vector3(0.30, bar_y, bar_z), Vector3(0.42, 0.12, 0.22), blue_m)
		result["police_red_mat"] = red_m
		result["police_blue_mat"] = blue_m

static func _clone_meshes_into(src: Node3D, dst: Node3D) -> void:
	if src is MeshInstance3D:
		var smi: MeshInstance3D = src as MeshInstance3D
		if smi.mesh != null:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = smi.mesh
			mi.visibility_range_end = 165.0
			for s: int in range(smi.mesh.get_surface_count()):
				var ov: Material = smi.get_surface_override_material(s)
				if ov != null:
					mi.set_surface_override_material(s, ov)
			dst.add_child(mi)
	for child: Node in src.get_children():
		if child is Node3D:
			var c3: Node3D = child as Node3D
			var sub: Node3D = Node3D.new()
			sub.transform = c3.transform
			dst.add_child(sub)
			_clone_meshes_into(c3, sub)

static func _setup_ovcs_sedan(
	car_model: Node3D,
	wheel_visuals_root: Node3D,
	rays: Array[RayCast3D],
	wheel_radius: float,
	paint_color: Color,
	result: Dictionary
) -> void:
	var src_w: MeshInstance3D = car_model.find_child("Wheel", true, false) as MeshInstance3D
	if src_w != null:
		src_w.visible = false
	var wheels: Array[Node3D] = []
	for i: int in range(mini(4, rays.size())):
		if src_w == null or src_w.mesh == null:
			continue
		var pivot: Node3D = Node3D.new()
		pivot.name = "WheelPivot_%d" % i
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "WheelMesh"
		mi.mesh = src_w.mesh
		if i == 1 or i == 3:
			mi.rotation.y = PI
		pivot.add_child(mi)
		pivot.position = Vector3(rays[i].position.x, wheel_radius, rays[i].position.z)
		wheel_visuals_root.add_child(pivot)
		wheels.append(pivot)
	result["model_wheels"] = wheels
	result["wheel_spin_axis"] = "x"
	result["steer_wheel"] = car_model.find_child("Cockpit_Steer", true, false) as Node3D

	var paint_mat: StandardMaterial3D = _make_mat(paint_color, 0.65, 0.22, true)
	var body_mi: MeshInstance3D = car_model.find_child("Body", true, false) as MeshInstance3D
	if body_mi != null and body_mi.mesh != null:
		for s: int in range(body_mi.mesh.get_surface_count()):
			var m: Material = body_mi.mesh.surface_get_material(s)
			var mn: String = m.resource_name.to_lower() if m != null else ""
			if "paint" in mn or "body" in mn or s == 0:
				body_mi.set_surface_override_material(s, paint_mat)
	_attach_light_strips(car_model, Vector3(0.72, 0.72, 2.28), Vector3(0.72, 0.68, -2.52), result)

static func _setup_body_car(car_model: Node3D, _archetype: String, result: Dictionary) -> void:
	for node: Node in car_model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var m: Material = mi.mesh.surface_get_material(s)
			if m is StandardMaterial3D:
				var dup: StandardMaterial3D = (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.roughness = clampf(dup.roughness, 0.18, 0.68)
				dup.clearcoat_enabled = true
				dup.clearcoat = 0.65
				dup.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(s, dup)
	_attach_light_strips(car_model, Vector3(0.68, 0.66, 2.38), Vector3(0.68, 0.66, -2.38), result)

static func _attach_light_strips(car_model: Node3D, front_pos: Vector3, rear_pos: Vector3, result: Dictionary) -> void:
	var tail_mat: StandardMaterial3D = _make_emissive(Color(0.75, 0.06, 0.05), Color(1.0, 0.10, 0.06), 0.4)
	var head_mat: StandardMaterial3D = _make_emissive(Color(0.96, 0.97, 1.0), Color(1.0, 0.95, 0.84), 0.25)
	for sx: float in [-1.0, 1.0]:
		_add_box_lamp(car_model, Vector3(front_pos.x * sx, front_pos.y, front_pos.z), Vector3(0.34, 0.14, 0.06), head_mat)
		_add_box_lamp(car_model, Vector3(rear_pos.x * sx, rear_pos.y, rear_pos.z), Vector3(0.38, 0.14, 0.06), tail_mat)
	result["taillight_mats"] = [tail_mat] as Array[StandardMaterial3D]
	result["headlight_mats"] = [head_mat] as Array[StandardMaterial3D]

static func _add_box_lamp(parent: Node3D, pos: Vector3, sz: Vector3, mat: StandardMaterial3D) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

static func _make_mat(col: Color, metal: float, rough: float, clearcoat: bool) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = metal
	mat.roughness = rough
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if clearcoat:
		mat.clearcoat_enabled = true
		mat.clearcoat = 0.85
		mat.clearcoat_roughness = 0.08
	return mat

static func _make_emissive(albedo: Color, emit: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = _make_mat(albedo, 0.15, 0.20, false)
	mat.emission_enabled = true
	mat.emission = emit
	mat.emission_energy_multiplier = energy
	return mat
