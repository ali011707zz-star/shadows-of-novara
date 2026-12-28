class_name PedestrianNPC
extends Node3D
## Diverse animated Novara citizen supporting Microsoft Rocketbox (MIT) + all 8 Vinish.dev rigged
## characters (CC BY 4.0): business_man, business_woman, casual_man, casual_woman,
## construction_worker, doctor, runner_woman, security_officer.
## Behaviors: Idle/Wait, Walk, Jog, Panic Flee, simple vehicle/obstacle avoidance, and distance throttling.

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

const ACTIVE_DIST_SQ: float = 84.0 * 84.0
static var _model_cache: Dictionary = {}

enum PedState { WALK, JOG, IDLE_WAIT, PANIC_FLEE }

var _route: PackedVector3Array = PackedVector3Array()
var _wp_idx: int = 0
var _outfit_tint: Color = Color.WHITE
var _character_type: String = "casual_man"
var _height_scale: float = 1.0
var _walk_speed: float = 1.42
var _is_jogger: bool = false
var _is_rocketbox: bool = false

var _visual_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _state: PedState = PedState.WALK
var _state_timer: float = 0.0
var _wait_cooldown: float = 12.0
var _flee_dir: Vector3 = Vector3.ZERO
var _hit_cd: float = 0.0
var _idle_look_phase: float = 0.0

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
	is_jogger: bool = false
) -> void:
	_route = route
	_wp_idx = start_wp % maxi(route.size(), 1)
	_outfit_tint = outfit_tint
	_character_type = character_type if CHARACTER_MODELS.has(character_type) else "casual_man"
	_height_scale = clampf(height_scale, 0.92, 1.08)
	_walk_speed = clampf(walk_speed, 1.15, 2.95)
	_is_jogger = is_jogger or (_character_type == "runner_woman")
	_state = PedState.JOG if _is_jogger else PedState.WALK
	_wait_cooldown = 8.0 + float((start_wp * 3 + _character_type.length()) % 11)

func get_character_type() -> String:
	return _character_type

func _ready() -> void:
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

	_play_locomotion_anim(0.0)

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
			mi.visibility_range_end = 98.0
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

func _physics_process(delta: float) -> void:
	if _route.size() < 2 or _visual_root == null:
		return
	if _hit_cd > 0.0:
		_hit_cd = maxf(_hit_cd - delta, 0.0)

	# Distance throttle: freeze animation & logic cleanly for distant citizens -> high Android FPS!
	var viewer: Node3D = GameManager.active_vehicle if GameManager.is_driving() else GameManager.active_player
	var avoid_vec: Vector3 = Vector3.ZERO
	if viewer != null and is_instance_valid(viewer):
		var dsq: float = global_position.distance_squared_to(viewer.global_position)
		if dsq > ACTIVE_DIST_SQ:
			if _anim_player != null and _anim_player.is_playing():
				_anim_player.pause()
			return
		elif _anim_player != null and not _anim_player.is_playing():
			_anim_player.play()

		# Simple vehicle / player avoidance & realistic panic flee reaction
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
		elif dsq < 2.2 * 2.2:
			var sidestep: Vector3 = global_position - viewer.global_position
			sidestep.y = 0.0
			if sidestep.length_squared() > 0.01:
				avoid_vec = sidestep.normalized() * 0.65

	var move_dir: Vector3 = Vector3.ZERO
	var spd: float = _walk_speed

	match _state:
		PedState.PANIC_FLEE:
			_state_timer = maxf(_state_timer - delta, 0.0)
			move_dir = _flee_dir
			spd = 4.05
			_play_clip("sprint" if _is_rocketbox else "Run", 0.14, 1.15)
			if _state_timer <= 0.0:
				_state = PedState.JOG if _is_jogger else PedState.WALK
		PedState.IDLE_WAIT:
			_state_timer = maxf(_state_timer - delta, 0.0)
			_idle_look_phase += delta
			_visual_root.rotation.y += sin(_idle_look_phase * 0.9) * 0.12 * delta
			_play_clip("idle" if _is_rocketbox else "Idle", 0.22, 1.0)
			if _state_timer <= 0.0:
				_state = PedState.WALK
				_wait_cooldown = 12.0 + float((_wp_idx * 5) % 9)
		PedState.WALK, PedState.JOG:
			if not _is_jogger:
				_wait_cooldown -= delta
				if _wait_cooldown <= 0.0:
					_state = PedState.IDLE_WAIT
					_state_timer = 3.0 + float((_wp_idx * 2) % 3)
					return
			var target: Vector3 = _route[_wp_idx]
			var to_wp: Vector3 = Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
			if to_wp.length() < 1.25:
				_wp_idx = (_wp_idx + 1) % _route.size()
				target = _route[_wp_idx]
				to_wp = Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
			if to_wp.length_squared() > 0.001:
				move_dir = (to_wp.normalized() + avoid_vec).normalized()
			spd = 2.65 if _state == PedState.JOG else _walk_speed
			_play_locomotion_anim(0.16)

	if move_dir.length_squared() > 0.001:
		global_position += move_dir * spd * delta
		global_position.y = 0.12
		var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, minf(8.5 * delta, 1.0))

func _play_locomotion_anim(blend: float) -> void:
	if _state == PedState.JOG:
		_play_clip("sprint" if _is_rocketbox else "Run", blend, 0.88)
	else:
		_play_clip("ual_walk" if _is_rocketbox else "Walk", blend, clampf(_walk_speed / 1.42, 0.85, 1.20))

func _play_clip(clip: String, blend: float, rate: float) -> void:
	if _anim_player == null:
		return
	var target_clip: String = clip
	if not _anim_player.has_animation(target_clip):
		# Case-insensitive fallback across GLB animation naming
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
