class_name HatchVisuals
extends RefCounted
## Configures novara_hatch.glb door hinges, detached wheel pivots, and clearcoat PBR materials.


static func setup(car_model: Node3D, wheel_visuals_root: Node3D, rays: Array[RayCast3D], wheel_radius: float) -> Dictionary:
	var result: Dictionary = {
		"door_fl": null,
		"door_fr": null,
		"steer_wheel": null,
		"model_wheels": [] as Array[Node3D],
		"taillight_mats": [] as Array[StandardMaterial3D],
		"headlight_mats": [] as Array[StandardMaterial3D],
	}
	if car_model == null:
		return result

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

	var paint_mat: StandardMaterial3D = _make_mat(Color(0.11, 0.17, 0.25), 0.72, 0.20, true)
	var glass_mat: StandardMaterial3D = _make_mat(Color(0.08, 0.12, 0.16, 0.28), 0.32, 0.06, false)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var trim_mat: StandardMaterial3D = _make_mat(Color(0.14, 0.15, 0.17), 0.0, 0.78, false)
	var seat_mat: StandardMaterial3D = _make_mat(Color(0.18, 0.19, 0.21), 0.0, 0.88, false)
	var tail_mat: StandardMaterial3D = _make_mat(Color(0.75, 0.06, 0.05), 0.0, 0.25, false)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.10, 0.06)
	tail_mat.emission_energy_multiplier = 0.5
	var head_mat: StandardMaterial3D = _make_mat(Color(0.95, 0.96, 0.98), 0.4, 0.15, false)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.95, 0.82)
	head_mat.emission_energy_multiplier = 0.3

	var tail_arr: Array[StandardMaterial3D] = [tail_mat]
	var head_arr: Array[StandardMaterial3D] = [head_mat]
	result["taillight_mats"] = tail_arr
	result["headlight_mats"] = head_arr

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
	return result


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
