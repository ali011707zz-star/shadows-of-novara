class_name PedestrianManager
extends Node3D
## Spawns and tracks 8 realistic Rocketbox citizens patrolling Novara's sidewalks.

var _pedestrians: Array[PedestrianNPC] = []

const OUTFIT_TINTS: Array[Color] = [
	Color(0.75, 0.85, 1.0),  # Cool Blue Jacket
	Color(0.95, 0.72, 0.65), # Terracotta Coat
	Color(0.76, 0.92, 0.76), # Olive Casual
	Color(0.86, 0.84, 0.74), # Warm Sand Linen
	Color(0.66, 0.68, 0.78), # Slate Charcoal
	Color(0.96, 0.86, 0.68), # Golden Ochre
]

func setup() -> void:
	_pedestrians.clear()
	# Clean sidewalk patrol loops (100% on y=0.12 concrete sidewalks, never inside buildings or starter lane).
	var loop_oldtown_se: PackedVector3Array = PackedVector3Array([
		Vector3(9.5, 0.12, 9.5),
		Vector3(29.0, 0.12, 9.5),
		Vector3(29.0, 0.12, 31.0),
		Vector3(9.5, 0.12, 31.0),
	])
	var loop_oldtown_sw: PackedVector3Array = PackedVector3Array([
		Vector3(-9.5, 0.12, 23.0),
		Vector3(-9.5, 0.12, 36.0),
		Vector3(-32.0, 0.12, 36.0),
		Vector3(-32.0, 0.12, 23.0),
	])
	var loop_oldtown_nw: PackedVector3Array = PackedVector3Array([
		Vector3(-9.5, 0.12, -9.5),
		Vector3(-29.0, 0.12, -9.5),
		Vector3(-29.0, 0.12, -26.0),
		Vector3(-9.5, 0.12, -26.0),
	])
	var loop_oldtown_ne: PackedVector3Array = PackedVector3Array([
		Vector3(9.5, 0.12, -9.5),
		Vector3(31.0, 0.12, -9.5),
		Vector3(31.0, 0.12, -16.0),
		Vector3(9.5, 0.12, -16.0),
	])
	var loop_downtown: PackedVector3Array = PackedVector3Array([
		Vector3(-12.0, 0.12, -84.0),
		Vector3(12.0, 0.12, -84.0),
		Vector3(12.0, 0.12, -112.0),
		Vector3(-12.0, 0.12, -112.0),
	])
	var loop_park: PackedVector3Array = PackedVector3Array([
		Vector3(88.0, 0.12, -35.0),
		Vector3(132.0, 0.12, -35.0),
		Vector3(132.0, 0.12, -18.0),
		Vector3(88.0, 0.12, -18.0),
	])

	var specs: Array = [
		[loop_oldtown_se, 0, OUTFIT_TINTS[0]],
		[loop_oldtown_se, 2, OUTFIT_TINTS[1]],
		[loop_oldtown_sw, 0, OUTFIT_TINTS[2]],
		[loop_oldtown_nw, 0, OUTFIT_TINTS[3]],
		[loop_oldtown_ne, 1, OUTFIT_TINTS[4]],
		[loop_downtown, 0, OUTFIT_TINTS[5]],
		[loop_park, 0, OUTFIT_TINTS[0]],
		[loop_park, 2, OUTFIT_TINTS[2]],
	]
	for idx: int in range(specs.size()):
		var sp: Array = specs[idx] as Array
		var rt: PackedVector3Array = sp[0] as PackedVector3Array
		var wp: int = int(sp[1])
		var npc: PedestrianNPC = PedestrianNPC.new()
		npc.name = "Citizen_%d" % idx
		npc.configure(rt, wp, sp[2] as Color)
		npc.position = rt[wp % rt.size()]
		add_child(npc)
		_pedestrians.append(npc)

func get_pedestrians() -> Array[PedestrianNPC]:
	return _pedestrians

func get_pedestrian_positions() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for p: PedestrianNPC in _pedestrians:
		if is_instance_valid(p):
			out.append(p.global_position)
	return out
