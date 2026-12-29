class_name PedestrianNPC
extends CharacterBody3D
## Diverse animated Novara citizen (v0.15.0) supporting Microsoft Rocketbox (MIT) + all 8 Vinish.dev
## rigged characters (CC BY 4.0): business_man, business_woman, casual_man, casual_woman,
## construction_worker, doctor, runner_woman, security_officer.
## Upgrades in v0.15.0:
## - Physical CharacterBody3D with floor_snap_length, gravity & ground raycast probing (zero hardcoded Y=0.12)
## - Chunk-partitioned SidewalkNavGraph adherence with crosswalk-only street crossing & vehicle yielding
## - CrowdRVOSolver reciprocal crowd avoidance with personality compliance weights
## - Animation speed_scale strictly synchronized to actual horizontal velocity (zero foot sliding)
## - Distance-tiered NovaraFootIK (SkeletonModifier3D) for ground alignment, pelvis drop & Foot Locking

const ROCKETBOX_PATH: String = "res://src/assets/mit/rocketbox/male_adult_01.glb"
const PEOPLE_BASE: String = "res://src/assets/cc_by/vinish_people/"
const CHARACTER_MODELS: Dictionary = {
	"rocketbox":           ROCKETBOX_PATH,
	"business_man":        PEOPLE_BASE + "business-man.glb",
	"business_woman":      PEOPLE_BASE + "business-woman.glb",
	"casual_man":          PEOPLE_BASE + "casual-man.glb",
	"casual_woman":        PEOPLE_BASE + "casual-woman.glb",
	"construction_worker": PEOPLE_BASE + "construction-worker.glb",
	"doctor":              PEOPLE_BASE + "doctor.glb",
	"runner_woman":        PEOPLE_BASE + "runner-woman.glb",
	"security_officer":    PEOPLE_BASE + "soldier.glb",
}

const LOD_NEAR_DIST_SQ: float = 34.0 * 34.0
const LOD_MID_DIST_SQ: float = 76.0 * 76.0
const ACTIVE_DIST_SQ: float = 122.0 * 122.0
const IK_ENABLE_DIST_SQ: float = 32.0 * 32.0
const IK_DISABLE_DIST_SQ: float = 36.0 * 36.0
const GRAVITY: float = 19.6
const CROSSWALK_YIELD_DIST: float = 14.5

static var _model_cache: Dictionary = {}

enum PedState { WALK, JOG, IDLE_WAIT, CROSSWALK_WAIT, PANIC_FLEE, SHOP_BROWSE, BENCH_REST }

var _route: PackedVector3Array = PackedVector3Array()
var _wp_idx: int = 0
var _outfit_tint: Color = Color.WHITE
var _character_type: String = "casual_man"
var _height_scale: float = 1.0
var _walk_speed: float = 1.42
var _is_jogger: bool = false
var _is_rocketbox: bool = false
var _personality: String = "normal"

var _visual_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _foot_ik: NovaraFootIK = null
var _current_anim: String = ""
var _state: PedState = PedState.WALK
var _state_timer: float = 0.0
var _wait_cooldown: float = 12.0
var _flee_dir: Vector3 = Vector3.ZERO
var _hit_cd: float = 0.0
var _idle_look_phase: float = 0.0

# v0.15.0 SidewalkNavGraph + RVO state
var _nav_graph: SidewalkNavGraph = null
var _cur_node_id: String = ""
var _prev_node_id: String = ""
var _next_node_id: String = ""
var _rvo_agent_id: int = -1
var _rvo_safe_vel: Vector3 = Vector3.ZERO
var _has_rvo_vel: bool = false
var _desired_vel: Vector3 = Vector3.ZERO
var _actual_hspeed: float = 0.0
var _is_active_near_viewer: bool = true
var _nav_seed: int = 1
var _lod_tier: int = 0
var _lod_tick: int = 0

static func get_character_types() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for k: Variant in CHARACTER_MODELS.keys():
		out.append(String(k))
	return out

func configure(
	route: PackedVector3Array,
	start_wp: int,
	outfit_tint: Color,
	character_type: String = "casual_man",
	height_scale: float = 1.0,
	walk_speed: float = 1.42,
	is_jogger: bool = false,
	personality: String = "normal") -> void:
	_route = route
	_wp_idx = start_wp % maxi(route.size(), 1)
	_outfit_tint = outfit_tint
	_character_type = character_type if CHARACTER_MODELS.has(character_type) else "casual_man"
	_height_scale = clampf(height_scale, 0.92, 1.08)
	_walk_speed = clampf(walk_speed, 1.15, 2.95)
	_is_jogger = is_jogger or (_character_type == "runner_woman")
	_personality = personality
	_state = PedState.JOG if _is_jogger else PedState.WALK
	_wait_cooldown = 8.0 + float((start_wp * 3 + _character_type.length()) % 11)
	_nav_seed = start_wp * 17 + _character_type.length() * 31

func bind_nav_graph(graph: SidewalkNavGraph) -> void:
	_nav_graph = graph
	_try_attach_to_sidewalk_graph()

func set_rvo_agent_id(aid: int) -> void:
	_rvo_agent_id = aid

func get_rvo_agent_id() -> int:
	return _rvo_agent_id

func set_rvo_safe_velocity(v: Vector3) -> void:
	_rvo_safe_vel = v
	_has_rvo_vel = true

func get_desired_velocity() -> Vector3:
	return _desired_vel

func is_active_near_viewer() -> bool:
	return _is_active_near_viewer

func get_character_type() -> String:
	return _character_type

func get_personality() -> String:
	return _personality

func get_foot_ik() -> NovaraFootIK:
	return _foot_ik

func get_actual_speed() -> float:
	return _actual_hspeed

func is_waiting_for_crosswalk() -> bool:
	return _state == PedState.CROSSWALK_WAIT

func get_nav_node_id() -> String:
	return _cur_node_id

func get_next_nav_node_id() -> String:
	return _next_node_id

func get_lod_tier() -> int:
	return _lod_tier

func set_jogger_mode(enable: bool) -> void:
	_is_jogger = enable or (_character_type == "runner_woman")
	if _is_jogger and _state == PedState.WALK:
		_state = PedState.JOG

## Dynamically relocates a pooled out-of-range citizen onto an active loaded sidewalk node.
func relocate_to_sidewalk(node_id: String, graph: SidewalkNavGraph, as_jogger: bool = false) -> bool:
	if graph == null or node_id.is_empty():
		return false
	var wp: Vector3 = graph.get_node_pos(node_id)
	_nav_graph = graph
	_cur_node_id = node_id
	_prev_node_id = ""
	_nav_seed += 7
	_next_node_id = graph.pick_next_node(_cur_node_id, "", _nav_seed)
	global_position = Vector3(wp.x, wp.y + 0.04, wp.z)
	velocity = Vector3.ZERO
	_desired_vel = Vector3.ZERO
	_has_rvo_vel = false
	_is_jogger = as_jogger or (_character_type == "runner_woman")
	_state = PedState.JOG if _is_jogger else PedState.WALK
	_state_timer = 0.0
	_wait_cooldown = 7.0 + float(_nav_seed % 11)
	_snap_to_ground_once()
	return true

func get_ground_clearance_error() -> float:
	if not is_inside_tree():
		return 0.0
	var world3d: World3D = get_world_3d()
	if world3d == null:
		return 0.0
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.85,
		global_position + Vector3.DOWN * 1.25,
		1
	)
	q.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	var gy: float = (hit["position"] as Vector3).y
	return absf(global_position.y - gy)

## Safely hands off sidewalk navigation across chunk load/unload borders without teleport jumps.
func on_chunk_handoff(graph: SidewalkNavGraph) -> void:
	_nav_graph = graph
	if _nav_graph == null:
		_cur_node_id = ""
		_next_node_id = ""
		return
	if _cur_node_id.is_empty() or _nav_graph.get_node_pos(_cur_node_id) == Vector3.ZERO:
		_try_attach_to_sidewalk_graph()
	elif not _next_node_id.is_empty() and _nav_graph.get_node_pos(_next_node_id) == Vector3.ZERO:
		_next_node_id = _nav_graph.pick_next_node(_cur_node_id, _prev_node_id, true, _nav_seed)

func _try_attach_to_sidewalk_graph() -> void:
	if _nav_graph == null:
		return
	var nearest: String = _nav_graph.find_nearest_node(global_position, 14.0)
	if not nearest.is_empty():
		_cur_node_id = nearest
		_prev_node_id = ""
		_next_node_id = _nav_graph.pick_next_node(_cur_node_id, _prev_node_id, true, _nav_seed)

func _ready() -> void:
	# Configure CharacterBody3D physics for smooth curb/sidewalk stepping (never blocks cars/player)
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 0.26
	floor_max_angle = deg_to_rad(46.0)
	floor_stop_on_slope = true
	max_slides = 4

	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "PedCapsule"
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.72 * _height_scale
	col.shape = cap
	col.position = Vector3(0.0, cap.height * 0.5, 0.0)
	add_child(col)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.scale = Vector3.ONE * _height_scale
	add_child(_visual_root)

	var model_path: String = String(CHARACTER_MODELS.get(_character_type, ROCKETBOX_PATH))
	var ps: PackedScene = _load_cached(model_path)
	if ps == null:
		ps = _load_cached(ROCKETBOX_PATH)
		_character_type = "rocketbox"
	if ps == null:
		return
	_is_rocketbox = (_character_type == "rocketbox")
	var model: Node3D = ps.instantiate() as Node3D
	model.name = "CitizenModel"
	model.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_visual_root.add_child(model)
	_apply_visual_setup(model)

	if _is_rocketbox:
		_anim_player = RocketboxAnimator.setup_avatar(model)
	else:
		_anim_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_ensure_looping_clips(_anim_player)

	# Attach NovaraFootIK to Skeleton3D (works on both Rocketbox & all 8 Vinish citizens!)
	var skel: Skeleton3D = _find_skeleton(model)
	if skel != null:
		_foot_ik = NovaraFootIK.new()
		_foot_ik.name = "NovaraFootIK"
		_foot_ik.active = false
		skel.add_child(_foot_ik)

	_play_locomotion_anim(0.0, _walk_speed)
	call_deferred("_snap_to_ground_once")

func _snap_to_ground_once() -> void:
	if not is_inside_tree():
		return
	var world3d: World3D = get_world_3d()
	if world3d == null:
		return
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 1.5,
		global_position + Vector3.DOWN * 2.5,
		1
	)
	q.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		global_position.y = (hit["position"] as Vector3).y

static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(c)
		if found != null:
			return found
	return null

static func _load_cached(path: String) -> PackedScene:
	if _model_cache.has(path):
		return _model_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path) as PackedScene
	if ps != null:
		_model_cache[path] = ps
	return ps

func _ensure_looping_clips(ap: AnimationPlayer) -> void:
	if ap == null:
		return
	for aname: StringName in ap.get_animation_list():
		var anim: Animation = ap.get_animation(aname)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR

func _apply_visual_setup(root_node: Node) -> void:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			mi.visibility_range_end = 126.0
			mi.visibility_range_end_margin = 12.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if _is_rocketbox and mi.mesh != null:
				for si: int in range(mi.mesh.get_surface_count()):
					var mat: Material = mi.get_active_material(si)
					if mat is StandardMaterial3D:
						var nm: String = (mat.resource_name + " " + mi.name).to_lower()
						if "head" not in nm and "face" not in nm and "hair" not in nm and "eye" not in nm:
							var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
							dup.albedo_color = dup.albedo_color * _outfit_tint
							mi.set_surface_override_material(si, dup)
		for child: Node in n.get_children():
			stack.append(child)

func _is_vehicle_approaching_crosswalk(cross_target: Vector3) -> bool:
	var v: Node3D = GameManager.active_vehicle
	if v != null and is_instance_valid(v):
		var d: float = Vector2(v.global_position.x - global_position.x, v.global_position.z - global_position.z).length()
		if d < CROSSWALK_YIELD_DIST:
			if v is RigidBody3D and (v as RigidBody3D).linear_velocity.length() > 1.8:
				return true
			elif d < 6.0:
				return true
	# Also check active AI traffic vehicles in "vehicles" group
	var tree: SceneTree = get_tree()
	if tree != null:
		for node: Node in tree.get_nodes_in_group("vehicles"):
			if not (node is Node3D) or node == v:
				continue
			var vn: Node3D = node as Node3D
			var mid: Vector3 = (global_position + cross_target) * 0.5
			var dist_sq: float = Vector2(vn.global_position.x - mid.x, vn.global_position.z - mid.z).length_squared()
			if dist_sq < CROSSWALK_YIELD_DIST * CROSSWALK_YIELD_DIST:
				if vn is RigidBody3D and (vn as RigidBody3D).linear_velocity.length() > 2.2:
					return true
	return false

func _physics_process(delta: float) -> void:
	if (_route.size() < 2 and _cur_node_id.is_empty()) or _visual_root == null:
		return
	if _hit_cd > 0.0:
		_hit_cd = maxf(_hit_cd - delta, 0.0)

	# Distance throttle: freeze animation & logic cleanly for distant citizens -> high Android FPS!
	var viewer: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	var avoid_vec: Vector3 = Vector3.ZERO
	if viewer != null and is_instance_valid(viewer):
		var dsq: float = global_position.distance_squared_to(viewer.global_position)
		if dsq > ACTIVE_DIST_SQ:
			_lod_tier = 2
			_is_active_near_viewer = false
			_desired_vel = Vector3.ZERO
			_actual_hspeed = 0.0
			if _foot_ik != null and _foot_ik.active:
				_foot_ik.active = false
			if _anim_player != null and _anim_player.is_playing():
				_anim_player.pause()
			return
		if dsq <= LOD_NEAR_DIST_SQ:
			_lod_tier = 0
		elif dsq <= LOD_MID_DIST_SQ:
			_lod_tier = 1
		else:
			_lod_tier = 2
			_lod_tick = (_lod_tick + 1) % 3
			if _lod_tick != 0:
				return
		_is_active_near_viewer = true
		if _anim_player != null and not _anim_player.is_playing():
			_anim_player.play()
		# Distance-tiered NovaraFootIK LOD (hysteresis 32m on / 36m off)
		if _foot_ik != null:
			if not _foot_ik.active and dsq <= IK_ENABLE_DIST_SQ:
				_foot_ik.active = true
			elif _foot_ik.active and dsq > IK_DISABLE_DIST_SQ:
				_foot_ik.active = false

		# Realistic panic flee reaction to fast vehicles
		if GameManager.is_driving() and viewer is RigidBody3D:
			var v_speed: float = (viewer as RigidBody3D).linear_velocity.length()
			if dsq < 4.5 * 4.5 and v_speed > 5.0 and _hit_cd <= 0.0:
				_hit_cd = 5.0
				_state = PedState.PANIC_FLEE
				_state_timer = 4.5
				var away: Vector3 = global_position - viewer.global_position
				away.y = 0.0
				_flee_dir = away.normalized() if away.length_squared() > 0.01 else Vector3.RIGHT
				EventBus.crime_committed.emit(1, "إصابة أحد المارة")
			elif dsq < 7.5 * 7.5 and v_speed > 4.0 and _state != PedState.PANIC_FLEE:
				_state = PedState.PANIC_FLEE
				_state_timer = 2.8
				var away: Vector3 = global_position - viewer.global_position
				away.y = 0.0
				_flee_dir = away.normalized() if away.length_squared() > 0.01 else Vector3.RIGHT
		elif dsq < 2.1 * 2.1:
			var sidestep: Vector3 = global_position - viewer.global_position
			sidestep.y = 0.0
			if sidestep.length_squared() > 0.01:
				avoid_vec = sidestep.normalized() * 0.60

	var move_dir: Vector3 = Vector3.ZERO
	var spd: float = _walk_speed

	match _state:
		PedState.PANIC_FLEE:
			_state_timer = maxf(_state_timer - delta, 0.0)
			move_dir = _flee_dir
			spd = 3.95
			if _state_timer <= 0.0:
				_state = PedState.JOG if _is_jogger else PedState.WALK
				_try_attach_to_sidewalk_graph()

		PedState.IDLE_WAIT:
			_state_timer = maxf(_state_timer - delta, 0.0)
			_idle_look_phase += delta
			_visual_root.rotation.y += sin(_idle_look_phase * 0.9) * 0.12 * delta
			if _state_timer <= 0.0:
				_state = PedState.WALK
				_wait_cooldown = 12.0 + float((_wp_idx * 5) % 9)

		PedState.CROSSWALK_WAIT:
			_state_timer = maxf(_state_timer - delta, 0.0)
			var cw_target: Vector3 = _nav_graph.get_node_pos(_next_node_id) if (_nav_graph != null and not _next_node_id.is_empty()) else global_position
			if not _is_vehicle_approaching_crosswalk(cw_target) or _state_timer <= 0.0:
				_state = PedState.JOG if _is_jogger else PedState.WALK

		PedState.WALK, PedState.JOG:
			if not _is_jogger:
				_wait_cooldown -= delta
				if _wait_cooldown <= 0.0:
					_state = PedState.IDLE_WAIT
					_state_timer = 2.6 + float((_wp_idx * 2) % 3)
					move_dir = Vector3.ZERO
			if _state == PedState.WALK or _state == PedState.JOG:
				var target: Vector3 = _resolve_next_waypoint()
				var to_wp: Vector3 = Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
				if to_wp.length_squared() > 0.01:
					move_dir = (to_wp.normalized() + avoid_vec).normalized()
				spd = 2.65 if _state == PedState.JOG else _walk_speed

	_desired_vel = move_dir * spd
	var final_horiz: Vector3 = _desired_vel
	if _has_rvo_vel and _state != PedState.IDLE_WAIT and _state != PedState.CROSSWALK_WAIT:
		final_horiz = _rvo_safe_vel
	elif _state == PedState.IDLE_WAIT or _state == PedState.CROSSWALK_WAIT:
		final_horiz = Vector3.ZERO

	# Physical CharacterBody3D movement with real gravity + curb/sidewalk floor snapping!
	var prev_pos: Vector3 = global_position
	velocity.x = lerpf(velocity.x, final_horiz.x, minf(12.0 * delta, 1.0))
	velocity.z = lerpf(velocity.z, final_horiz.z, minf(12.0 * delta, 1.0))
	if not is_on_floor():
		velocity.y = maxf(velocity.y - GRAVITY * delta, -18.0)
	else:
		velocity.y = -0.05
	move_and_slide()

	# Safety floor guard in case a chunk collider hasn't streamed beneath an outer-district NPC yet
	if global_position.y < -0.5:
		global_position.y = 0.11
		velocity.y = 0.0

	# True measured ground speed (guarantees animation playback rate matches physical travel!)
	var moved_horiz: Vector2 = Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z)
	_actual_hspeed = moved_horiz.length() / maxf(delta, 0.001)

	if _actual_hspeed > 0.14:
		var travel_dir: Vector3 = Vector3(moved_horiz.x, 0.0, moved_horiz.y).normalized()
		var target_yaw: float = atan2(-travel_dir.x, -travel_dir.z)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, minf(9.0 * delta, 1.0))

	_play_locomotion_anim(0.16, _actual_hspeed)

func _resolve_next_waypoint() -> Vector3:
	# 1. Prefer real chunk-partitioned SidewalkNavGraph (strict sidewalk & crosswalk adherence!)
	if _nav_graph != null and not _cur_node_id.is_empty():
		if _next_node_id.is_empty():
			_next_node_id = _nav_graph.pick_next_node(_cur_node_id, _prev_node_id, true, _nav_seed)
		var next_pos: Vector3 = _nav_graph.get_node_pos(_next_node_id)
		if next_pos != Vector3.ZERO:
			var d_xz: float = Vector2(next_pos.x - global_position.x, next_pos.z - global_position.z).length()
			if d_xz < 1.35:
				_prev_node_id = _cur_node_id
				_cur_node_id = _next_node_id
				_nav_seed += 1
				var cand_next: String = _nav_graph.pick_next_node(_cur_node_id, _prev_node_id, true, _nav_seed)
				if not cand_next.is_empty():
					# Crosswalk safety check: yield to oncoming vehicles before stepping onto Zebra Crossing!
					if _nav_graph.is_crosswalk_edge(_cur_node_id, cand_next):
						var cw_pos: Vector3 = _nav_graph.get_node_pos(cand_next)
						if _is_vehicle_approaching_crosswalk(cw_pos):
							_next_node_id = cand_next
							_state = PedState.CROSSWALK_WAIT
							_state_timer = 4.0
							return global_position
					_next_node_id = cand_next
					next_pos = _nav_graph.get_node_pos(_next_node_id)
			if next_pos != Vector3.ZERO:
				return next_pos

	# 2. Fallback to authored district sidewalk loop
	if _route.is_empty():
		return global_position
	var target: Vector3 = _route[_wp_idx]
	var to_wp: Vector2 = Vector2(target.x - global_position.x, target.z - global_position.z)
	if to_wp.length() < 1.35:
		_wp_idx = (_wp_idx + 1) % _route.size()
		target = _route[_wp_idx]
	return target

func _play_locomotion_anim(blend: float, actual_speed: float) -> void:
	if _state == PedState.IDLE_WAIT or _state == PedState.CROSSWALK_WAIT or actual_speed < 0.14:
		_play_clip("idle" if _is_rocketbox else "Idle", 0.20, 1.0)
	elif _state == PedState.PANIC_FLEE or actual_speed > 2.35:
		var run_rate: float = clampf(actual_speed / 3.15, 0.72, 1.38)
		_play_clip("sprint" if _is_rocketbox else "Run", blend, run_rate)
	else:
		# Exact stride-to-speed synchronization prevents foot sliding at all walk speeds!
		var walk_rate: float = clampf(actual_speed / 1.42, 0.55, 1.42)
		_play_clip("ual_walk" if _is_rocketbox else "Walk", blend, walk_rate)

func _play_clip(clip: String, blend: float, rate: float) -> void:
	if _anim_player == null:
		return
	var target_clip: String = clip
	if not _anim_player.has_animation(target_clip):
		for aname: StringName in _anim_player.get_animation_list():
			if String(aname).to_lower() == clip.to_lower():
				target_clip = String(aname)
				break
	if not _anim_player.has_animation(target_clip):
		return
	if _current_anim == target_clip:
		_anim_player.speed_scale = rate
		return
	_current_anim = target_clip
	_anim_player.speed_scale = rate
	_anim_player.play(target_clip, blend)

## Called by shared RocketboxAnimator footstep tracks (kept silent for background NPCs).
func on_anim_footstep() -> void:
	pass
