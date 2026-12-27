class_name HatchVisuals
extends RefCounted
## Configures vehicle 3D visuals for all 5 archetypes (hatch, sedan, police, muscle, taxi):
## - Swaps model GLB cleanly when non-hatch archetype is requested
## - Sets up real hinged doors (hatch), detached spinning/steering wheels (hatch & sedan)
## - Applies clearcoat paint variants, brake/headlights, and flashing police roof beacons.


static func setup(
	car_model: Node3D,
	wheel_visuals_root: Node3D,
	rays: Array[RayCast3D],
	wheel_radius: float,
	archetype: String = "hatch",
	paint_color: Color = Color(0.11, 0.17, 0.25)) -> Dictionary:
	var result: Dictionary = {
		"car_model": car_model,
		"door_fl": null,
		"door_fr": null,
		"steer_wheel": null,
		"model_wheels": [] as Array[Node3D],
		"taillight_mats": [] as Array[StandardMaterial3D],
		"headlight_mats": [] as Array[StandardMaterial3D],
		"police_red_mat": null,
		"police_blue_mat": null,
		"wheel_spin_axis": "z",
	}
	if car_model == null:
		return result

	if archetype != "hatch":
		var parent: Node = car_model.get_parent()
		var model_path: String = String(VehicleCatalog.MODEL_PATHS.get(archetype, ""))
		var ps: PackedScene = load(model_path) as PackedScene
		if ps != null and parent != null:
			var swapped: Node3D = ps.instantiate() as Node3D
			swapped.name = "CarModel"
			# All 4 CC-BY models (sedan, police, muscle, taxi) face +Z in raw GLB -> rotate 180 deg to -Z forward!
			swapped.rotation = Vector3(0.0, PI, 0.0)
			car_model.name = "OldCarModel"
			car_model.queue_free()
			parent.add_child(swapped)
			car_model = swapped
			result["car_model"] = car_model

	for c: Node in wheel_visuals_root.get_children():
		c.queue_free()

	if archetype == "hatch":
		_setup_hatch(car_model, wheel_visuals_root, rays, wheel_radius, paint_color, result)
	elif archetype == "sedan":
		_setup_sedan(car_model, wheel_visuals_root, rays, wheel_radius, paint_color, result)
	else:
		_setup_body_car(car_model, archetype, result)
	return result


static func _setup_hatch(
	car_model: Node3D,
	wheel_visuals_root: Node3D,
	rays: Array[RayCast3D],
	wheel_radius: float,
	paint_color: Color,
	result: Dictionary) -> void:
	var hinges: Dictionary = {
		"Door_FL": Vector3(0.773, 0.816, -0.89),
		"Door_FR": Vector3(0.773, 0.816, 0.89),
		"Door_RL": Vector3(-0.307, 0.853, -0.913),
		"Door_RR": Vector3(-0.307, 0.853, 0.913),
	}
	for dname: String in hinges.keys():
		var dn: Node3D = car_model.find_child(dname, true, false) as Node3D
		if dn != null:
			dn.position = hinges[dname] as Vector3

	result["door_fl"] = car_model.find_child("Door_FL", true, false) as Node3D
	result["door_fr"] = car_model.find_child("Door_FR", true, false) as Node3D
	result["steer_wheel"] = car_model.find_child("Steering_Wheel_Mesh", true, false) as Node3D

	var wheel_l: MeshInstance3D = car_model.find_child("Wheel_L_Mesh", true, false) as MeshInstance3D
	var wheel_r: MeshInstance3D = car_model.find_child("Wheel_R_Mesh", true, false) as MeshInstance3D
	if wheel_l != null:
		wheel_l.visible = false
	if wheel_r != null:
		wheel_r.visible = false

	var wheels: Array[Node3D] = []
	for i: int in range(mini(4, rays.size())):
		var src_w: MeshInstance3D = wheel_l if (i == 0 or i == 2) else wheel_r
		if src_w == null or src_w.mesh == null:
			continue
		var pivot: Node3D = Node3D.new()
		pivot.name = "WheelPivot_%d" % i
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "WheelMesh"
		mi.mesh = src_w.mesh
		mi.rotation.y = PI * 0.5
		pivot.add_child(mi)
		pivot.position = Vector3(rays[i].position.x, wheel_radius, rays[i].position.z)
		wheel_visuals_root.add_child(pivot)
		wheels.append(pivot)
	result["model_wheels"] = wheels
	result["wheel_spin_axis"] = "z"

	var paint_mat: StandardMaterial3D = _make_mat(paint_color, 0.72, 0.20, true)
	var glass_mat: StandardMaterial3D = _make_mat(Color(0.08, 0.12, 0.16, 0.28), 0.32, 0.06, false)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var trim_mat: StandardMaterial3D = _make_mat(Color(0.14, 0.15, 0.17), 0.0, 0.78, false)
	var seat_mat: StandardMaterial3D = _make_mat(Color(0.18, 0.19, 0.21), 0.0, 0.88, false)
	var tail_mat: StandardMaterial3D = _make_emissive(Color(0.75, 0.06, 0.05), Color(1.0, 0.10, 0.06), 0.5)
	var head_mat: StandardMaterial3D = _make_emissive(Color(0.95, 0.96, 0.98), Color(1.0, 0.95, 0.82), 0.3)
	result["taillight_mats"] = [tail_mat] as Array[StandardMaterial3D]
	result["headlight_mats"] = [head_mat] as Array[StandardMaterial3D]

	for node: Node in car_model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var m: Material = mi.mesh.surface_get_material(s)
			if m == null:
				continue
			var mn: String = m.resource_name.to_lower()
			if mn == "carpaint":
				mi.set_surface_override_material(s, paint_mat)
			elif mn == "glass":
				mi.set_surface_override_material(s, glass_mat)
			elif mn == "cream" or mn == "biege" or mn == "beige":
				mi.set_surface_override_material(s, trim_mat)
			elif "seatstone" in mn:
				mi.set_surface_override_material(s, seat_mat)
			elif "taillightred" in mn or "lightreflectorred" in mn:
				mi.set_surface_override_material(s, tail_mat)
			elif mn == "lightreflector":
				mi.set_surface_override_material(s, head_mat)


static func _setup_sedan(
	car_model: Node3D,
	wheel_visuals_root: Node3D,
	rays: Array[RayCast3D],
	wheel_radius: float,
	paint_color: Color,
	result: Dictionary) -> void:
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


static func _setup_body_car(car_model: Node3D, archetype: String, result: Dictionary) -> void:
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
	var rear_z: float = -2.38
	var front_z: float = 2.38
	var lamp_y: float = 0.74 if archetype != "muscle" else 0.66
	# Coordinates in car_model local space (which is rotated 180 deg around Y, so +Z is front, -Z is rear).
	_attach_light_strips(car_model, Vector3(0.68, lamp_y, front_z), Vector3(0.68, lamp_y, rear_z), result)
	if archetype == "police":
		var red_m: StandardMaterial3D = _make_emissive(Color(0.95, 0.08, 0.08), Color(1.0, 0.08, 0.05), 3.6)
		var blue_m: StandardMaterial3D = _make_emissive(Color(0.08, 0.32, 0.98), Color(0.10, 0.42, 1.0), 3.6)
		_add_box_lamp(car_model, Vector3(-0.28, 1.66, -0.22), Vector3(0.42, 0.12, 0.20), red_m)
		_add_box_lamp(car_model, Vector3(0.28, 1.66, -0.22), Vector3(0.42, 0.12, 0.20), blue_m)
		result["police_red_mat"] = red_m
		result["police_blue_mat"] = blue_m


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
