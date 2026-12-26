class_name CityAudio
extends Node
## Real OpenGameArt audio manager for Novara:
## - Randomized boot-on-concrete footsteps (CC-BY 3.0, congusbongus)
## - 6-band crossfading RPM car engine loops (CC0-1.0, domasx2)
## - Car starter crank SFX (CC0-1.0, looneybits)
## - Dynamic tire squeal loop on drift/slip (CC-BY 3.0, qubodup)
## - Warm low-passed car door thud (procedural WAV, zero aliasing)

const FOOT_PATHS: Array[String] = [
	"res://src/assets/oga_audio/footsteps/boot_0.ogg",
	"res://src/assets/oga_audio/footsteps/boot_1.ogg",
	"res://src/assets/oga_audio/footsteps/boot_2.ogg",
	"res://src/assets/oga_audio/footsteps/boot_3.ogg",
	"res://src/assets/oga_audio/footsteps/boot_4.ogg",
	"res://src/assets/oga_audio/footsteps/boot_5.ogg",
]
const ENGINE_PATHS: Array[String] = [
	"res://src/assets/oga_audio/engine/loop_0.wav",
	"res://src/assets/oga_audio/engine/loop_1.wav",
	"res://src/assets/oga_audio/engine/loop_2.wav",
	"res://src/assets/oga_audio/engine/loop_3.wav",
	"res://src/assets/oga_audio/engine/loop_4.wav",
	"res://src/assets/oga_audio/engine/loop_5.wav",
]
const ENGINE_START_PATH: String = "res://src/assets/oga_audio/engine/engine_start.wav"
const TIRE_SQUEAL_PATH: String = "res://src/assets/oga_audio/engine/tire_squeal.wav"
const RATE: int = 22050

var _foot_streams: Array[AudioStream] = []
var _steps_player: AudioStreamPlayer = null
var _engine_players: Array[AudioStreamPlayer] = []
var _starter_player: AudioStreamPlayer = null
var _squeal_player: AudioStreamPlayer = null
var _door_player: AudioStreamPlayer = null

var _step_cd: float = 0.0
var _last_foot_idx: int = -1
var _rpm_norm: float = 0.12
var _slip_ratio: float = 0.0
var _engine_active: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var steps_bus: StringName = _ensure_footstep_bus()
	for path: String in FOOT_PATHS:
		var stream: AudioStream = load(path) as AudioStream
		if stream != null:
			_foot_streams.append(stream)
	_steps_player = _make_player(null, -16.5)
	_steps_player.bus = steps_bus

	for path: String in ENGINE_PATHS:
		var wav: AudioStreamWAV = load(path) as AudioStreamWAV
		if wav != null:
			wav = wav.duplicate() as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			var frames: int = wav.data.size() / (2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1)
			if wav.stereo:
				frames /= 2
			wav.loop_begin = 0
			wav.loop_end = maxi(frames, 1)
			var ep: AudioStreamPlayer = _make_player(wav, -60.0)
			_engine_players.append(ep)

	var start_wav: AudioStream = load(ENGINE_START_PATH) as AudioStream
	_starter_player = _make_player(start_wav, -11.5)
	_starter_player.pitch_scale = 0.90

	var squeal_wav: AudioStreamWAV = load(TIRE_SQUEAL_PATH) as AudioStreamWAV
	if squeal_wav != null:
		squeal_wav = squeal_wav.duplicate() as AudioStreamWAV
		squeal_wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var sframes: int = squeal_wav.data.size() / (2 if squeal_wav.format == AudioStreamWAV.FORMAT_16_BITS else 1)
		if squeal_wav.stereo:
			sframes /= 2
		squeal_wav.loop_begin = 0
		squeal_wav.loop_end = maxi(sframes, 1)
	_squeal_player = _make_player(squeal_wav, -60.0)

	_door_player = _make_player(_make_door_thud(), -6.5)

	EventBus.vehicle_drivetrain_updated.connect(_on_drivetrain_updated)
	EventBus.vehicle_door_sfx.connect(_on_door_sfx)
	EventBus.vehicle_engine_start_sfx.connect(_on_engine_start_sfx)
	EventBus.player_exited_vehicle.connect(_on_exited_vehicle)


func _ensure_footstep_bus() -> StringName:
	var bus_name: StringName = &"Footsteps"
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, &"Master")
		var lp: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 920.0
		lp.resonance = 0.35
		AudioServer.add_bus_effect(idx, lp)
	return bus_name


func _physics_process(delta: float) -> void:
	_step_cd = maxf(_step_cd - delta, 0.0)
	_tick_footsteps()
	_tick_engine(delta)


func _tick_footsteps() -> void:
	var player: CharacterBody3D = GameManager.active_player
	if player == null or GameManager.is_driving() or not player.is_on_floor() or _foot_streams.is_empty():
		return
	if player.has_method("is_transitioning_vehicle") and bool(player.call("is_transitioning_vehicle")):
		return
	var hspeed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if hspeed < 0.70 or _step_cd > 0.0:
		return
	var idx: int = _rng.randi_range(0, _foot_streams.size() - 1)
	if _foot_streams.size() > 1 and idx == _last_foot_idx:
		idx = (idx + 1) % _foot_streams.size()
	_last_foot_idx = idx
	var sprinting: bool = hspeed > 4.8
	var jogging: bool = hspeed > 3.4
	_steps_player.stream = _foot_streams[idx]
	_steps_player.volume_db = -12.0 if sprinting else (-14.5 if jogging else -17.5)
	_steps_player.pitch_scale = _rng.randf_range(0.86, 0.98) if sprinting else _rng.randf_range(0.76, 0.88)
	_steps_player.play()
	# Matched directly to UAL1 half-cycle step timings.
	_step_cd = 0.31 if sprinting else (0.41 if jogging else 0.56)


func _tick_engine(delta: float) -> void:
	var driving: bool = GameManager.is_driving() and GameManager.active_vehicle != null
	if not driving:
		if _engine_active:
			_engine_active = false
			for ep: AudioStreamPlayer in _engine_players:
				ep.stop()
			if _squeal_player != null:
				_squeal_player.stop()
		return

	if not _engine_active:
		_engine_active = true
		for ep: AudioStreamPlayer in _engine_players:
			if not ep.playing:
				ep.play()
		if _squeal_player != null and _squeal_player.stream != null and not _squeal_player.playing:
			_squeal_player.play()

	var count: int = _engine_players.size()
	if count > 0:
		var pos: float = clampf(_rpm_norm, 0.0, 1.0) * float(count - 1)
		for i: int in range(count):
			var dist: float = absf(pos - float(i))
			var weight: float = clampf(1.0 - dist * 0.92, 0.0, 1.0)
			var target_db: float = lerpf(-60.0, -10.5, sqrt(weight))
			var ep: AudioStreamPlayer = _engine_players[i]
			ep.volume_db = lerpf(ep.volume_db, target_db, minf(12.0 * delta, 1.0))
			ep.pitch_scale = lerpf(0.88, 1.24, clampf(_rpm_norm, 0.0, 1.0))

	if _squeal_player != null:
		var sq_target: float = -60.0 if _slip_ratio < 0.16 else lerpf(-28.0, -9.0, clampf((_slip_ratio - 0.16) / 0.72, 0.0, 1.0))
		_squeal_player.volume_db = lerpf(_squeal_player.volume_db, sq_target, minf(10.0 * delta, 1.0))
		_squeal_player.pitch_scale = lerpf(0.92, 1.15, clampf(_slip_ratio, 0.0, 1.0))


func _on_drivetrain_updated(rpm_norm: float, _gear: int, slip_ratio: float) -> void:
	_rpm_norm = rpm_norm
	_slip_ratio = slip_ratio


func _on_door_sfx() -> void:
	if _door_player != null:
		_door_player.play()


func _on_engine_start_sfx() -> void:
	if _starter_player != null and _starter_player.stream != null:
		_starter_player.play()


func _on_exited_vehicle(_vehicle: Node3D) -> void:
	_rpm_norm = 0.0
	_slip_ratio = 0.0


func _make_player(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.bus = "Master"
	add_child(p)
	return p


static func _make_door_thud() -> AudioStreamWAV:
	# Clean low-passed body thump (no aliased high-frequency sine!).
	var count: int = int(RATE * 0.18)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var lp: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	for i: int in range(count):
		var t: float = float(i) / float(RATE)
		var env: float = exp(-t * 26.0)
		var body: float = sin(t * TAU * lerpf(108.0, 44.0, clampf(t * 9.0, 0.0, 1.0))) * env
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.14)
		var latch: float = lp * exp(-t * 48.0) * 0.32
		samples[i] = clampf((body * 0.8 + latch) * 0.9, -1.0, 1.0)
	var data: PackedByteArray = PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		data.encode_s16(i * 2, clampi(int(round(samples[i] * 32767.0)), -32768, 32767))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
