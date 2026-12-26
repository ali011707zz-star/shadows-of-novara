class_name CityAudio
extends Node
## Lightweight procedural audio synthesizer (adapted from alexbieber/GTA-mini, MIT).
## Produces footsteps, dynamic RPM-scaled engine loop, and car door thud with zero asset bloat.

const RATE: int = 22050

var _steps: AudioStreamPlayer = null
var _engine: AudioStreamPlayer = null
var _door: AudioStreamPlayer = null
var _step_cd: float = 0.0
var _step_side: int = 0
var _foot_a: AudioStreamWAV = null
var _foot_b: AudioStreamWAV = null


func _ready() -> void:
	_foot_a = _make_footstep(0)
	_foot_b = _make_footstep(1)
	_steps = _create_player(_foot_a, -9.0)
	_engine = _create_player(_make_engine_loop(), -16.0)
	_door = _create_player(_make_door_thud(), -6.0)

	EventBus.player_entered_vehicle.connect(_on_door_event)
	EventBus.player_exited_vehicle.connect(_on_door_event)


func _physics_process(delta: float) -> void:
	_step_cd = maxf(_step_cd - delta, 0.0)
	_tick_footsteps()
	_tick_engine()


func _tick_footsteps() -> void:
	var player: CharacterBody3D = GameManager.active_player
	if player == null or GameManager.is_driving() or not player.is_on_floor():
		return
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if speed < 0.8 or _step_cd > 0.0:
		return
	var sprinting: bool = player.has_method("is_sprinting") and bool(player.call("is_sprinting"))
	_step_side = 1 - _step_side
	_steps.stream = _foot_b if _step_side == 1 else _foot_a
	_steps.pitch_scale = 1.12 if sprinting else 0.94
	_steps.play()
	_step_cd = 0.30 if sprinting else 0.48


func _tick_engine() -> void:
	var vehicle: RigidBody3D = GameManager.active_vehicle
	if vehicle == null or not GameManager.is_driving():
		if _engine.playing:
			_engine.stop()
		return
	var speed_kmh: float = vehicle.linear_velocity.length() * 3.6
	var ratio: float = clampf(speed_kmh / 115.0, 0.0, 1.0)
	_engine.pitch_scale = lerpf(0.75, 2.05, ratio)
	_engine.volume_db = lerpf(-17.0, -6.5, ratio)
	if not _engine.playing:
		_engine.play()


func _on_door_event(_vehicle: Node3D) -> void:
	if _door != null:
		_door.play()


func _create_player(stream: AudioStreamWAV, volume_db: float) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.bus = "Master"
	add_child(p)
	return p


static func _make_footstep(side: int) -> AudioStreamWAV:
	var count: int = int(RATE * 0.09)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var tone: float = 84.0 if side == 0 else 72.0
	for i: int in range(count):
		var t: float = float(i) / float(RATE)
		var env: float = exp(-t * 36.0)
		var thump: float = sin(t * TAU * tone) * exp(-t * 54.0)
		var grit: float = sin(float(i) * (17.0 + float(side) * 3.0)) * sin(float(i) * 0.41)
		samples[i] = clampf((thump * 0.55 + grit * 0.45) * env, -1.0, 1.0)
	return _to_wav(samples, false)


static func _make_engine_loop() -> AudioStreamWAV:
	var period: int = 441
	var cycles: int = 8
	var total: int = period * cycles
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(total)
	for i: int in range(total):
		var phase: float = float(i % period) / float(period)
		var rumble: float = sin(phase * TAU) * 0.42 + sin(phase * TAU * 2.0) * 0.28 + sin(phase * TAU * 3.0) * 0.14
		var pulse: float = 0.8 + 0.2 * sin(float(i) / float(total) * TAU * 2.0)
		samples[i] = clampf(rumble * pulse * 0.6, -1.0, 1.0)
	return _to_wav(samples, true)


static func _make_door_thud() -> AudioStreamWAV:
	var count: int = int(RATE * 0.14)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(RATE)
		var body: float = sin(t * TAU * lerpf(130.0, 52.0, clampf(t * 7.0, 0.0, 1.0)))
		samples[i] = clampf(body * exp(-t * 24.0) * 0.85, -1.0, 1.0)
	return _to_wav(samples, false)


static func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data: PackedByteArray = PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var v: int = clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		data.encode_s16(i * 2, v)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav
